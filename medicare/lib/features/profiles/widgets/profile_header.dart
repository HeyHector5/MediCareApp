import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';

// Profile avatar size from branding.md section 7; AppAvatar has no named size for it.
const double _avatarSize = 96;

/// Read-only top of a profile screen: avatar, name and one line per detail
/// (email, specialty...).
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.name,
    this.details = const [],
  });

  final String name;
  final List<String> details;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final detailStyle = textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);

    return Row(
      children: [
        AppAvatar(name: name, size: _avatarSize),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: textTheme.titleMedium),
              for (final detail in details) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(detail, style: detailStyle),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
