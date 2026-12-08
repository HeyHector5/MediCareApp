import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

const chatSendTimeout = Duration(seconds: 10);

const _messagesLimit = 50;

bool isPermissionDenied(Object error) =>
    error is FirebaseException && error.code == 'permission-denied';

Duration? _retryUnlessDenied(int retryCount, Object error) =>
    isPermissionDenied(error) ? null : ProviderContainer.defaultRetry(retryCount, error);

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(firestoreProvider));
});

/// Conversations of the signed-in user, most recent first
final conversationsProvider = StreamProvider<List<Conversation>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return Stream.value(const []);
  return ref
      .watch(firestoreProvider)
      .collection(Collections.conversations)
      .where('participants', arrayContains: uid)
      .orderBy('lastMessageAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Conversation.fromFirestore).toList());
});

/// Unread messages of the signed-in user across all their conversations,
/// for the badge on the "Mensajes" tab. 0 while loading or on error.
final unreadMessagesCountProvider = Provider<int>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) return 0;
  final conversations = ref.watch(conversationsProvider).value ?? const [];
  return conversations.fold(0, (total, c) => total + c.unreadFor(uid));
});

/// One conversation in real time
final conversationProvider =
    StreamProvider.autoDispose.family<Conversation?, String>((ref, conversationId) {
  return ref
      .watch(firestoreProvider)
      .collection(Collections.conversations)
      .doc(conversationId)
      .snapshots()
      .map((doc) => doc.exists ? Conversation.fromFirestore(doc) : null);
}, retry: _retryUnlessDenied);

/// Last 50 messages of a conversation, oldest first
final messagesProvider =
    StreamProvider.autoDispose.family<List<Message>, String>((ref, conversationId) {
  return ref
      .watch(firestoreProvider)
      .collection(Collections.conversations)
      .doc(conversationId)
      .collection(Collections.messages)
      .orderBy('sentAt')
      .limitToLast(_messagesLimit)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Message.fromFirestore).toList());
}, retry: _retryUnlessDenied);

/// Doctor shown in the chat header (for the specialty)
final chatDoctorProvider =
    FutureProvider.autoDispose.family<Doctor?, String>((ref, doctorId) async {
  final doc =
      await ref.watch(firestoreProvider).collection(Collections.doctors).doc(doctorId).get();
  return doc.exists ? Doctor.fromFirestore(doc) : null;
});

class ChatRepository {
  ChatRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _conversationRef(String conversationId) =>
      _firestore.collection(Collections.conversations).doc(conversationId);

  /// ID of the conversation between this patient and doctor.
  ///
  /// It does NOT create the document: the first message creates it
  /// (see [sendMessage]). The names are accepted so callers pass everything
  /// the chat needs in one place.
  String openConversation({
    required String patientId,
    required String patientName,
    required String doctorId,
    required String doctorName,
  }) {
    return Conversation.buildId(patientId: patientId, doctorId: doctorId);
  }

  /// Creates the message and updates the conversation in one batch. The first
  /// message also creates the conversation (merge).
  ///
  /// Throws [TimeoutException] after [chatSendTimeout] without connection; the
  /// message stays queued and is sent on reconnect.
  Future<void> sendMessage(Conversation conversation, String senderId, String text) {
    final conversationRef = _conversationRef(conversation.id);
    final messageRef = conversationRef.collection(Collections.messages).doc();
    final recipientId =
        senderId == conversation.patientId ? conversation.doctorId : conversation.patientId;

    final batch = _firestore.batch()
      ..set(
        messageRef,
        Message(id: messageRef.id, senderId: senderId, text: text).toMap(),
      )
      ..set(
        conversationRef,
        {
          'participants': conversation.participants,
          'patientId': conversation.patientId,
          'doctorId': conversation.doctorId,
          'patientName': conversation.patientName,
          'doctorName': conversation.doctorName,
          'lastMessage': text,
          'lastMessageAt': FieldValue.serverTimestamp(),
          'lastSenderId': senderId,
          'unreadCount': {recipientId: FieldValue.increment(1)},
        },
        SetOptions(merge: true),
      );

    return batch.commit().timeout(chatSendTimeout);
  }

  /// Sets unreadCount.{uid} to 0. Only writes when it is greater than 0.
  Future<void> markAsRead(String conversationId, String uid) async {
    final ref = _conversationRef(conversationId);

    // The chat screen is already listening to this document, so the cached
    // copy is current and reading it costs nothing.
    DocumentSnapshot<Map<String, dynamic>> snapshot;
    try {
      snapshot = await ref.get(const GetOptions(source: Source.cache));
    } on FirebaseException {
      snapshot = await ref.get();
    }
    if (!snapshot.exists) return;
    if (Conversation.fromFirestore(snapshot).unreadFor(uid) == 0) return;

    await ref.update({
      FieldPath(['unreadCount', uid]): 0,
    });
  }
}
