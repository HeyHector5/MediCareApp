import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

const _notificationsLimit = 50;

// Firestore accepts at most 500 writes per batch.
const _maxBatchWrites = 500;

Duration? _retryUnlessDenied(int retryCount, Object error) =>
    error is FirebaseException && error.code == 'permission-denied'
        ? null
        : ProviderContainer.defaultRetry(retryCount, error);

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepository(ref.watch(firestoreProvider), ref.watch(firebaseAuthProvider));
});

/// Last 50 notifications of the signed-in user (patient or doctor), newest first.
final notificationsProvider = StreamProvider.autoDispose<List<AppNotification>>((ref) {
  final firestore = ref.watch(firestoreProvider);
  // Waits for Auth to restore the session instead of showing an empty list.
  return Stream.fromFuture(ref.watch(authStateProvider.future)).asyncExpand((user) {
    if (user == null) return Stream.value(const <AppNotification>[]);
    return firestore
        .collection(Collections.users)
        .doc(user.uid)
        .collection(Collections.notifications)
        .orderBy('createdAt', descending: true)
        .limit(_notificationsLimit)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(AppNotification.fromFirestore).toList());
  });
}, retry: _retryUnlessDenied);

/// Reads and writes `users/{uid}/notifications`.
///
/// ## Notify someone (for the whole team)
///
/// Use [create] with the uid of the person who must see the notification.
/// For example, CARLA, after a patient books, notifies the doctor:
///
/// ```dart
/// import 'package:medicare/features/notifications/providers/notification_providers.dart';
///
/// ref.read(notificationRepositoryProvider).create(
///   appointment.doctorId,
///   AppNotification(
///     id: '', // Ignored: Firestore generates the ID.
///     type: NotificationType.appointmentBooked,
///     title: 'Tienes una nueva cita',
///     body: '${appointment.patientName}, lun, 9 nov a las 10:30 a. m.',
///     appointmentId: appointment.id,
///   ),
/// );
/// ```
///
/// - `title` and `body` are visible text: Spanish, "tú", short, with accents.
/// - `read` starts as false and `createdAt` is the server time (see
///   `AppNotification.toMap`). Don't set them.
/// - `appointmentId` makes the notification open that appointment when tapped.
///   Leave it null when there is nothing to open (for example, `newMessage`).
/// - Types: `reminder`, `appointmentBooked`, `appointmentCancelled`, `newMessage`.
/// - The rules let any signed-in user create notifications for anyone, but
///   only the owner can read, update or delete them.
class NotificationRepository {
  NotificationRepository(this._firestore, this._auth);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> _collection(String userId) => _firestore
      .collection(Collections.users)
      .doc(userId)
      .collection(Collections.notifications);

  String get _currentUid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('No signed-in user.');
    return uid;
  }

  /// Writes a new notification in `users/{userId}/notifications`.
  ///
  /// Firestore applies the write locally at once and sends it when there is
  /// connection. The Future completes when the server confirms it, so callers
  /// don't need to await it (doing so offline waits until reconnecting).
  Future<void> create(String userId, AppNotification notification) async {
    await _collection(userId).doc().set(notification.toMap());
  }

  /// Marks one notification of the signed-in user as read.
  Future<void> markAsRead(String notificationId) async {
    await _collection(_currentUid).doc(notificationId).update({'read': true});
  }

  /// Marks every unread notification of the signed-in user as read, in a
  /// batch (several batches if there are more than 500).
  Future<void> markAllAsRead() async {
    final unread = await _collection(_currentUid).where('read', isEqualTo: false).get();
    final docs = unread.docs;
    for (var start = 0; start < docs.length; start += _maxBatchWrites) {
      final batch = _firestore.batch();
      for (final doc in docs.skip(start).take(_maxBatchWrites)) {
        batch.update(doc.reference, {'read': true});
      }
      await batch.commit();
    }
  }
}
