import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

import '../utils/notification_formatters.dart';

/// One notification. The whole card is tappable; unread ones show a dot.
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.notification,
    required this.showTimeOnly,
    required this.onTap,
  });

  final AppNotification notification;

  /// True for "Hoy": shows only the hour instead of date and hour.
  final bool showTimeOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final createdAt = notification.createdAt;

    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TypeIcon(type: notification.type),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(notification.title, style: textTheme.titleMedium)),
                    if (!notification.read) ...[
                      const SizedBox(width: AppSpacing.sm),
                      const _UnreadDot(),
                    ],
                  ],
                ),
                if (notification.body.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(notification.body, style: textTheme.bodyMedium),
                ],
                // createdAt is null for a moment while the server sets it.
                if (createdAt != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    showTimeOnly
                        ? formatTime(createdAt)
                        : '${formatShortDate(createdAt)} · ${formatTime(createdAt)}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeIcon extends StatelessWidget {
  const _TypeIcon({required this.type});

  final NotificationType type;

  @override
  Widget build(BuildContext context) {
    final (icon, color, background) = switch (type) {
      NotificationType.reminder =>
        (Icons.schedule_rounded, AppColors.primary, AppColors.primaryLight),
      NotificationType.appointmentBooked =>
        (Icons.calendar_month_rounded, AppColors.primary, AppColors.primaryLight),
      NotificationType.appointmentCancelled =>
        (Icons.event_busy_rounded, AppColors.error, AppColors.errorLight),
      NotificationType.newMessage =>
        (Icons.chat_bubble_rounded, AppColors.primary, AppColors.primaryLight),
    };

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Icon(icon, color: color),
    );
  }
}

class _UnreadDot extends StatelessWidget {
  const _UnreadDot();

  @override
  Widget build(BuildContext context) {
    // Top padding centers the dot on the first line of the title (24 high).
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Semantics(
        label: 'Sin leer',
        child: Container(
          width: AppSpacing.sm,
          height: AppSpacing.sm,
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
        ),
      ),
    );
  }
}
