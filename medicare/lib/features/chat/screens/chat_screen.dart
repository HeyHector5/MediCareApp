import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

import '../active_conversation.dart';
import '../providers/chat_providers.dart';
import '../utils/chat_formatters.dart';
import '../widgets/message_bubble.dart';

const _scrollDuration = Duration(milliseconds: 250);

/// Patient-doctor chat. Pushed on top of the bottom menu (no menu here).
///
/// Build it from the route with [ChatScreen.fromArguments].
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversationId, this.draft});

  /// Builds the screen from the [AppRoutes.chat] argument, which is either:
  /// - a conversationId (String), from the "Mensajes" list, or
  /// - a [Conversation] built by `openChatWith`, for a conversation that may
  ///   not exist yet. It carries the IDs and names needed to show the header
  ///   and to create the conversation with the first message.
  factory ChatScreen.fromArguments(Object? arguments) => switch (arguments) {
        Conversation draft => ChatScreen(conversationId: draft.id, draft: draft),
        String conversationId => ChatScreen(conversationId: conversationId),
        _ => const ChatScreen(conversationId: ''),
      };

  final String conversationId;

  /// Data for a conversation that hasn't been created yet.
  final Conversation? draft;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();

  String? _lastMessageId;
  bool _markingRead = false;

  /// activeConversationId before this chat opened, restored in [dispose].
  String? _previousActiveId;

  bool get _hasId => widget.conversationId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _previousActiveId = activeConversationId.value;
    if (!_hasId) return;
    // Pushes for this conversation are not announced while it is open.
    activeConversationId.value = widget.conversationId;

    // Mark as read when the chat opens and every time a new message arrives
    // (each one increments my unread count).
    ref.listenManual(conversationProvider(widget.conversationId), (_, next) {
      final conversation = next.value;
      final uid = ref.read(currentUidProvider);
      if (conversation != null && uid != null && conversation.unreadFor(uid) > 0) {
        _markAsRead(uid);
      }
    }, fireImmediately: true);

    // Scroll down to the newest message when one arrives.
    ref.listenManual(messagesProvider(widget.conversationId), (_, next) {
      final messages = next.value;
      if (messages == null || messages.isEmpty) return;
      final newestId = messages.last.id;
      if (newestId == _lastMessageId) return;
      _lastMessageId = newestId;
      _scrollToNewest();
    });
  }

  @override
  void dispose() {
    if (_hasId) activeConversationId.value = _previousActiveId;
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _markAsRead(String uid) async {
    if (_markingRead) return;
    _markingRead = true;
    try {
      await ref.read(chatRepositoryProvider).markAsRead(widget.conversationId, uid);
    } catch (_) {
      // Not critical: it is tried again when the next message arrives.
    } finally {
      _markingRead = false;
    }
  }

  void _scrollToNewest() {
    // The list is reversed, so offset 0 is the newest message.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients || _scrollController.offset == 0) return;
      _scrollController.animateTo(0, duration: _scrollDuration, curve: Curves.easeOut);
    });
  }

  Future<void> _send(Conversation conversation, String uid, {required bool isDraft}) async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    // Firestore shows the message right away from its local cache.
    _textController.clear();
    try {
      await ref.read(chatRepositoryProvider).sendMessage(conversation, uid, text);
    } on TimeoutException {
      if (mounted) {
        showAppSnackBar(context, 'Tu mensaje se enviará cuando vuelvas a tener conexión.');
      }
    } catch (_) {
      if (mounted) {
        if (_textController.text.isEmpty) _textController.text = text;
        showAppSnackBar(
          context,
          'No pudimos enviar tu mensaje. Revisa tu internet e inténtalo de nuevo.',
        );
      }
    } finally {
      // The first message created the conversation: start listening to it.
      if (isDraft && mounted) _retry();
    }
  }

  void _retry() {
    ref.invalidate(conversationProvider(widget.conversationId));
    ref.invalidate(messagesProvider(widget.conversationId));
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUidProvider);
    if (!_hasId || uid == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const SafeArea(
          child: ErrorState(
            title: 'No encontramos esta conversación',
            message: 'Vuelve a Mensajes e inténtalo de nuevo.',
          ),
        ),
      );
    }

    final conversationAsync = ref.watch(conversationProvider(widget.conversationId));
    final existing = conversationAsync.value;
    final draft = widget.draft;

    // Without messages the conversation doesn't exist yet: reading it either
    // returns nothing or is refused by the rules. With a draft, that means
    // "ready to write the first message".
    final notCreatedYet = (conversationAsync.hasValue && existing == null) ||
        (conversationAsync.hasError && isPermissionDenied(conversationAsync.error!));
    final isDraft = existing == null && draft != null && notCreatedYet;
    final conversation = existing ?? (isDraft ? draft : null);

    final Widget body;
    if (conversation != null) {
      body = Column(
        children: [
          Expanded(
            child: isDraft
                ? const _NoMessagesYet()
                : _buildMessages(conversation, uid),
          ),
          _buildComposer(conversation, uid, isDraft: isDraft),
        ],
      );
    } else if (conversationAsync.isLoading) {
      body = const LoadingView();
    } else if (conversationAsync.hasError) {
      body = ErrorState(onRetry: _retry);
    } else {
      body = const ErrorState(
        title: 'No encontramos esta conversación',
        message: 'Vuelve a Mensajes e inténtalo de nuevo.',
      );
    }

    final header = conversation ?? draft;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: header == null ? null : _ChatTitle(conversation: header, uid: uid),
      ),
      body: SafeArea(child: body),
    );
  }

  Widget _buildMessages(Conversation conversation, String uid) {
    final messagesAsync = ref.watch(messagesProvider(widget.conversationId));

    return messagesAsync.when(
      loading: () => const LoadingView(),
      error: (_, _) => ErrorState(onRetry: _retry),
      data: (messages) {
        if (messages.isEmpty) return const _NoMessagesYet();

        final items = _buildItems(messages, uid, conversation);
        return ListView.builder(
          controller: _scrollController,
          reverse: true,
          padding: const EdgeInsets.all(AppSpacing.md),
          itemCount: items.length,
          itemBuilder: (_, index) => items[index],
        );
      },
    );
  }

  /// Messages with day separators, newest first (the list is reversed).
  List<Widget> _buildItems(List<Message> messages, String uid, Conversation conversation) {
    final now = DateTime.now();
    final otherId = uid == conversation.patientId ? conversation.doctorId : conversation.patientId;
    final otherHasReadAll = conversation.unreadFor(otherId) == 0;
    final myLastIndex = messages.lastIndexWhere((m) => m.isMine(uid));

    final items = <Widget>[];
    DateTime? previousDate;
    for (var i = 0; i < messages.length; i++) {
      final message = messages[i];
      // A message still waiting for the server time belongs to today.
      final date = message.sentAt ?? now;
      if (previousDate == null || daysAgo(date, previousDate) != 0) {
        items.add(DaySeparator(label: formatChatDayLabel(date, now)));
      }
      previousDate = date;

      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: MessageBubble(
            key: ValueKey(message.id),
            message: message,
            isMine: message.isMine(uid),
            showRead: i == myLastIndex && otherHasReadAll,
          ),
        ),
      );
    }
    return items.reversed.toList();
  }

  Widget _buildComposer(Conversation conversation, String uid, {required bool isDraft}) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                label: 'Mensaje',
                hint: 'Escribe tu mensaje',
                controller: _textController,
                keyboardType: TextInputType.text,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _textController,
              builder: (_, value, _) => IconButton.filled(
                tooltip: 'Enviar mensaje',
                icon: const Icon(Icons.send_rounded),
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(kMinInteractiveDimension),
                ),
                onPressed: value.text.trim().isEmpty
                    ? null
                    : () => _send(conversation, uid, isDraft: isDraft),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// AppBar title: avatar, the other person's name and, for the patient, the
/// doctor's specialty.
class _ChatTitle extends ConsumerWidget {
  const _ChatTitle({required this.conversation, required this.uid});

  final Conversation conversation;
  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final otherName = conversation.otherNameFor(uid);
    final isPatient = uid == conversation.patientId;
    final specialty = isPatient && conversation.doctorId.isNotEmpty
        ? ref.watch(chatDoctorProvider(conversation.doctorId)).value?.specialtyName ?? ''
        : '';

    return Row(
      children: [
        AppAvatar(name: otherName),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                otherName,
                style: textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (specialty.isNotEmpty)
                Text(
                  specialty,
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NoMessagesYet extends StatelessWidget {
  const _NoMessagesYet();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.chat_bubble_rounded,
      title: 'Aún no hay mensajes',
      message: 'Escribe tu primer mensaje para empezar la conversación.',
    );
  }
}
