import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/models/models.dart';

import '../utils/chat_formatters.dart';

// Bubbles leave room on the opposite side so it's clear who wrote them.
const _maxWidthFactor = 0.75;

/// A chat message: mine on the right (primary), the other person's on the
/// left (surface with border). The time goes underneath.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.showRead = false,
  });

  final Message message;
  final bool isMine;

  /// Adds "Leído" after the time (only under my last message).
  final bool showRead;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final maxWidth = MediaQuery.sizeOf(context).width * _maxWidthFactor;
    final sentAt = message.sentAt;

    // sentAt is null while the server sets the time (or while offline).
    final status = [
      sentAt == null ? 'Enviando…' : formatChatTime(sentAt),
      if (showRead && sentAt != null) 'Leído',
    ].join(' · ');

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isMine ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: isMine ? null : Border.all(color: AppColors.border),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Text(
                  message.text,
                  style: isMine
                      ? textTheme.bodyLarge?.copyWith(color: Colors.white)
                      : textTheme.bodyLarge,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(status, style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// "Hoy", "Ayer" or the date between messages of different days.
class DaySeparator extends StatelessWidget {
  const DaySeparator({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Center(
        child: Text(label, style: Theme.of(context).textTheme.bodySmall),
      ),
    );
  }
}
