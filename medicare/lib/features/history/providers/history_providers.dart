import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

/// Max appointments the history reads. Filters only apply to these.
const historyLimit = 50;

bool _isPermissionDenied(Object error) =>
    error is FirebaseException && error.code == 'permission-denied';

// A denied read won't succeed by retrying (missing document or not yours).
Duration? _retryUnlessDenied(int retryCount, Object error) =>
    _isPermissionDenied(error) ? null : ProviderContainer.defaultRetry(retryCount, error);

/// Completed and cancelled appointments of the signed-in patient, newest first.
///
/// Always filters by patientId: without it the security rules reject the query.
/// Uses the (patientId, status, startAt desc) index.
final patientHistoryProvider = StreamProvider.autoDispose<List<Appointment>>((ref) {
  final firestore = ref.watch(firestoreProvider);
  // Waits for Auth to restore the session instead of showing an empty history.
  return Stream.fromFuture(ref.watch(authStateProvider.future)).asyncExpand((user) {
    if (user == null) return Stream.value(const <Appointment>[]);
    return firestore
        .collection(Collections.appointments)
        .where('patientId', isEqualTo: user.uid)
        .where('status', whereIn: [
          AppointmentStatus.completed.value,
          AppointmentStatus.cancelled.value,
        ])
        .orderBy('startAt', descending: true)
        .limit(historyLimit)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(Appointment.fromFirestore).toList());
  });
}, retry: _retryUnlessDenied);

/// One appointment in real time, or null if the document doesn't exist.
///
/// The rules deny reading an appointment that doesn't exist or isn't yours,
/// so check [isHistoryAccessDenied] on the error to show "not found".
final historyAppointmentProvider =
    StreamProvider.autoDispose.family<Appointment?, String>((ref, appointmentId) {
  return ref
      .watch(firestoreProvider)
      .collection(Collections.appointments)
      .doc(appointmentId)
      .snapshots()
      .map((doc) => doc.exists ? Appointment.fromFirestore(doc) : null);
}, retry: _retryUnlessDenied);

/// True when Firestore rejected the read because of the security rules.
bool isHistoryAccessDenied(Object error) => _isPermissionDenied(error);
