import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

import 'medics_providers.dart';

/// Max wait for a write without connection, the same as the profiles.
const availabilitySaveTimeout = Duration(seconds: 10);

/// Every appointment of the signed-in doctor, most recent first.
///
/// Filters only by doctorId (the rules require it) and sorts here instead of
/// using orderBy, so it works with the automatic single-field index.
final doctorAppointmentsProvider = StreamProvider<List<Appointment>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection(Collections.appointments)
      .where('doctorId', isEqualTo: uid)
      .snapshots()
      .map((snapshot) {
        final appointments = snapshot.docs.map(Appointment.fromFirestore).toList()
          ..sort((a, b) => b.startAt.compareTo(a.startAt));
        return appointments;
      });
});

/// One row of the doctor's "Pacientes" list.
class PatientSummary {
  const PatientSummary({
    required this.patientId,
    required this.patientName,
    required this.lastAppointmentAt,
    required this.completedCount,
  });

  final String patientId;

  /// Copied from the most recent appointment (no read of `users`).
  final String patientName;

  /// Start of the most recent appointment, whatever its status.
  final DateTime lastAppointmentAt;

  /// Appointments with status "completed".
  final int completedCount;
}

/// Groups [appointments] (most recent first) by patient, sorted by name.
List<PatientSummary> groupByPatient(List<Appointment> appointments) {
  final latest = <String, Appointment>{};
  final completed = <String, int>{};
  for (final appointment in appointments) {
    latest.putIfAbsent(appointment.patientId, () => appointment);
    if (appointment.isCompleted) {
      completed.update(appointment.patientId, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  final patients = [
    for (final appointment in latest.values)
      PatientSummary(
        patientId: appointment.patientId,
        patientName: appointment.patientName,
        lastAppointmentAt: appointment.startAt,
        completedCount: completed[appointment.patientId] ?? 0,
      ),
  ]..sort(
      (a, b) => normalizeForSearch(a.patientName).compareTo(normalizeForSearch(b.patientName)),
    );
  return patients;
}

/// The doctor's patients, derived from [doctorAppointmentsProvider].
final doctorPatientsProvider = Provider<AsyncValue<List<PatientSummary>>>((ref) {
  return ref.watch(doctorAppointmentsProvider).whenData(groupByPatient);
});

/// Appointments of the signed-in doctor with one patient, most recent first.
/// Derived from [doctorAppointmentsProvider]: no new query.
final patientAppointmentsProvider =
    Provider.family<AsyncValue<List<Appointment>>, String>((ref, patientId) {
  return ref.watch(doctorAppointmentsProvider).whenData(
        (appointments) => appointments.where((a) => a.patientId == patientId).toList(),
      );
});

final availabilityRepositoryProvider = Provider<AvailabilityRepository>((ref) {
  return AvailabilityRepository(ref.watch(firestoreProvider));
});

class AvailabilityRepository {
  AvailabilityRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Writes doctors/{doctorId}.availability. Booked appointments don't change.
  ///
  /// Throws [TimeoutException] after [availabilitySaveTimeout] without
  /// connection; the write stays queued and syncs on reconnect.
  Future<void> saveAvailability(String doctorId, Availability availability) {
    return _firestore
        .collection(Collections.doctors)
        .doc(doctorId)
        .update({'availability': availability.toMap()})
        .timeout(availabilitySaveTimeout);
  }
}
