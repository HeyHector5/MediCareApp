import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

import '../utils/chat_formatters.dart';

/// One row of the "Mensajes" list. The whole card is tappable.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.uid,
    required this.onTap,
  });

  final Conversation conversation;

  /// Signed-in user, to pick the other person's name and the unread count.
  final String uid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final otherName = conversation.otherNameFor(uid);
    final unread = conversation.unreadFor(uid);
    final sentAt = conversation.lastMessageAt;
    final preview = conversation.lastSenderId == uid
        ? 'Tú: ${conversation.lastMessage}'
        : conversation.lastMessage;

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          AppAvatar(name: otherName),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        otherName,
                        style: textTheme.titleMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (sentAt != null) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        formatConversationTime(sentAt, DateTime.now()),
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        preview,
                        style: textTheme.bodyMedium?.copyWith(
                          color: unread > 0 ? AppColors.textPrimary : AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (unread > 0) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Semantics(
                        label: unread == 1 ? '1 mensaje sin leer' : '$unread mensajes sin leer',
                        child: ExcludeSemantics(
                          child: Badge.count(
                            count: unread,
                            backgroundColor: AppColors.primary,
                            textColor: Colors.white,
                            textStyle: textTheme.labelSmall,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
