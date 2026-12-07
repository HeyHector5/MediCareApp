import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/models/models.dart';

/// Icon of each modality (branding.md, section 7).
///
/// branding.md has no icon for "Presencial": calendar_month_rounded is the
/// closest one in the table until a rule is added.
IconData modalityIcon(AppointmentModality modality) => switch (modality) {
      AppointmentModality.videoCall => Icons.videocam_rounded,
      AppointmentModality.inPerson => Icons.calendar_month_rounded,
    };

/// One line of appointment data: a 20 px icon and its text.
class AppointmentInfoRow extends StatelessWidget {
  const AppointmentInfoRow({super.key, required this.icon, required this.text});

  static const double _iconSize = 20;

  /// Left offset of the text, to align extra lines under it.
  static const double textIndent = _iconSize + AppSpacing.sm;

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: _iconSize, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ],
    );
  }
}
