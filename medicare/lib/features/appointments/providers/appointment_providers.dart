import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

/// Max wait for a write without connection, the same as the profiles.
const appointmentWriteTimeout = Duration(seconds: 10);

/// Thrown by [AppointmentRepository.bookAppointment] and
/// [AppointmentRepository.rescheduleAppointment] when another patient already
/// took the slot. Show [message] in a snack bar and let the user pick another.
class SlotTakenException implements Exception {
  const SlotTakenException();

  /// Visible text for the user.
  static const message = 'Ese horario ya no está disponible. Elige otro horario.';

  @override
  String toString() => 'SlotTakenException: the slot is already booked';
}

bool _isPermissionDenied(Object error) =>
    error is FirebaseException && error.code == 'permission-denied';

/// Don't retry reads the rules reject (another user's or a missing appointment).
Duration? _retryUnlessDenied(int retryCount, Object error) =>
    _isPermissionDenied(error) ? null : ProviderContainer.defaultRetry(retryCount, error);

final appointmentRepositoryProvider = Provider<AppointmentRepository>((ref) {
  return AppointmentRepository(ref.watch(firestoreProvider));
});

/// Upcoming appointments of the signed-in patient (status "scheduled"),
/// soonest first, in real time. Empty if there is no session.
///
/// Always filters by patientId: the rules reject any query that could return
/// another user's appointments. Uses the index (patientId, status, startAt).
final upcomingAppointmentsProvider = StreamProvider<List<Appointment>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection(Collections.appointments)
      .where('patientId', isEqualTo: uid)
      .where('status', isEqualTo: AppointmentStatus.scheduled.value)
      .orderBy('startAt')
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Appointment.fromFirestore).toList());
});

/// One appointment by id, in real time. Emits null if it doesn't exist.
/// Fails with permission-denied (without retrying) if it isn't the user's.
final appointmentProvider =
    StreamProvider.autoDispose.family<Appointment?, String>((ref, appointmentId) {
  return ref
      .watch(firestoreProvider)
      .collection(Collections.appointments)
      .doc(appointmentId)
      .snapshots()
      .map((doc) => doc.exists ? Appointment.fromFirestore(doc) : null);
}, retry: _retryUnlessDenied);

/// Result of a transaction handler. Exceptions are thrown outside the handler
/// so they reach the caller unchanged on every platform.
enum _TransactionOutcome { done, slotTaken, notFound, notScheduled }

/// Books, cancels and reschedules appointments, keeping `bookedSlots` in sync
/// (docs/data-model.md). Does not create notifications.
///
/// Errors the screens should handle:
/// - [SlotTakenException]: the slot was taken (book and reschedule).
/// - [TimeoutException]: no connection after [appointmentWriteTimeout].
///   For book and reschedule nothing was saved (transactions need a
///   connection). For cancel the change is saved on the device and syncs on
///   reconnect, like the profiles.
/// - [StateError]: the appointment doesn't exist or is no longer scheduled.
/// - [FirebaseException]: any other error.
class AppointmentRepository {
  AppointmentRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection(Collections.appointments);

  DocumentReference<Map<String, dynamic>> _slotRef(String doctorId, DateTime startAt) {
    final local = startAt.toLocal();
    return _firestore.collection(Collections.bookedSlots).doc(
          BookedSlot.buildId(
            doctorId: doctorId,
            date: BookedSlot.formatDate(local),
            time: BookedSlot.formatTime(local),
          ),
        );
  }

  BookedSlot _slot(String doctorId, DateTime startAt, String appointmentId) {
    final local = startAt.toLocal();
    return BookedSlot(
      doctorId: doctorId,
      date: BookedSlot.formatDate(local),
      time: BookedSlot.formatTime(local),
      appointmentId: appointmentId,
    );
  }

  /// Books [startAt] (local time) with [doctor] for [patient] and returns the
  /// new appointmentId.
  ///
  /// In one transaction: reads `bookedSlots/{doctorId_date_time}`; if it
  /// exists throws [SlotTakenException]; otherwise creates the slot and the
  /// appointment with the same appointmentId. `specialtyName` and
  /// `durationMinutes` come from [doctor]. Video calls get
  /// `videoRoom = "medicare-<appointmentId>"`.
  Future<String> bookAppointment({
    required Doctor doctor,
    required AppUser patient,
    required DateTime startAt,
    required AppointmentModality modality,
    String reason = '',
  }) async {
    final appointmentRef = _appointments.doc();
    final appointmentId = appointmentRef.id;
    final slotRef = _slotRef(doctor.id, startAt);

    final appointment = Appointment(
      id: appointmentId,
      patientId: patient.id,
      patientName: patient.name,
      doctorId: doctor.id,
      doctorName: doctor.name,
      specialtyName: doctor.specialtyName,
      startAt: startAt,
      durationMinutes: doctor.availability.slotMinutes,
      modality: modality,
      reason: reason.trim(),
      videoRoom: modality == AppointmentModality.videoCall
          ? 'medicare-$appointmentId'
          : null,
    );

    final outcome = await _runTransaction((transaction) async {
      final slot = await transaction.get(slotRef);
      if (slot.exists) return _TransactionOutcome.slotTaken;

      transaction
        ..set(slotRef, _slot(doctor.id, startAt, appointmentId).toMap())
        ..set(appointmentRef, appointment.toMap());
      return _TransactionOutcome.done;
    });

    if (outcome == _TransactionOutcome.slotTaken) throw const SlotTakenException();
    return appointmentId;
  }

  /// Cancels the appointment: in one batch sets `status` "cancelled",
  /// `cancelledBy` and `updatedAt`, and deletes its slot so it is free again.
  ///
  /// Does nothing if it is already cancelled. Throws [StateError] if it
  /// doesn't exist or is completed.
  ///
  /// Without connection, throws [TimeoutException] after
  /// [appointmentWriteTimeout]; the change stays queued and syncs on reconnect.
  Future<void> cancelAppointment(String appointmentId, UserRole cancelledBy) {
    return _cancel(appointmentId, cancelledBy).timeout(appointmentWriteTimeout);
  }

  Future<void> _cancel(String appointmentId, UserRole cancelledBy) async {
    final appointmentRef = _appointments.doc(appointmentId);
    // Server read when online (falls back to the cache offline): a stale copy
    // could point to an old startAt and delete someone else's slot.
    final doc = await appointmentRef.get();
    if (!doc.exists) throw StateError('Appointment $appointmentId not found');

    final appointment = Appointment.fromFirestore(doc);
    if (appointment.isCancelled) return;
    if (!appointment.isScheduled) {
      throw StateError('Appointment $appointmentId is ${appointment.status.value}');
    }

    final batch = _firestore.batch()
      ..update(appointmentRef, {
        'status': AppointmentStatus.cancelled.value,
        'cancelledBy': cancelledBy.value,
        'updatedAt': FieldValue.serverTimestamp(),
      })
      ..delete(_slotRef(appointment.doctorId, appointment.startAt));
    await batch.commit();
  }

  /// Moves the appointment to [newStartAt] (local time).
  ///
  /// In one transaction: reads the appointment, checks the new slot is free
  /// (throws [SlotTakenException] if not), creates the new slot, deletes the
  /// old one and updates `startAt` and `updatedAt`. Does nothing if
  /// [newStartAt] is the current time. Throws [StateError] if the appointment
  /// doesn't exist or is not scheduled.
  Future<void> rescheduleAppointment(String appointmentId, DateTime newStartAt) async {
    final appointmentRef = _appointments.doc(appointmentId);

    final outcome = await _runTransaction((transaction) async {
      final doc = await transaction.get(appointmentRef);
      if (!doc.exists) return _TransactionOutcome.notFound;

      final appointment = Appointment.fromFirestore(doc);
      if (!appointment.isScheduled) return _TransactionOutcome.notScheduled;

      final oldSlotRef = _slotRef(appointment.doctorId, appointment.startAt);
      final newSlotRef = _slotRef(appointment.doctorId, newStartAt);
      if (newSlotRef.id == oldSlotRef.id) return _TransactionOutcome.done;

      final newSlot = await transaction.get(newSlotRef);
      if (newSlot.exists) return _TransactionOutcome.slotTaken;

      transaction
        ..set(newSlotRef, _slot(appointment.doctorId, newStartAt, appointmentId).toMap())
        ..delete(oldSlotRef)
        ..update(appointmentRef, {
          'startAt': Timestamp.fromDate(newStartAt),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      return _TransactionOutcome.done;
    });

    switch (outcome) {
      case _TransactionOutcome.done:
        return;
      case _TransactionOutcome.slotTaken:
        throw const SlotTakenException();
      case _TransactionOutcome.notFound:
        throw StateError('Appointment $appointmentId not found');
      case _TransactionOutcome.notScheduled:
        throw StateError('Appointment $appointmentId is not scheduled');
    }
  }

  /// Runs a transaction that the SDK aborts after [appointmentWriteTimeout],
  /// so nothing is committed later. A timeout or lost connection is rethrown
  /// as [TimeoutException], the same error the other writes use.
  Future<_TransactionOutcome> _runTransaction(
    Future<_TransactionOutcome> Function(Transaction transaction) handler,
  ) async {
    try {
      return await _firestore.runTransaction(
        handler,
        timeout: appointmentWriteTimeout,
      );
    } on FirebaseException catch (error) {
      if (error.code == 'deadline-exceeded' || error.code == 'unavailable') {
        throw TimeoutException(error.message, appointmentWriteTimeout);
      }
      rethrow;
    }
  }
}
