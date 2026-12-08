import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

/// Appointment card (branding.md, section 6): date and time with the
/// [StatusChip] on the right; below, the doctor's avatar, name, specialty and
/// modality. The whole card is tappable.
class AppointmentCard extends StatelessWidget {
  const AppointmentCard({super.key, required this.appointment, this.onTap});

  final Appointment appointment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  formatDateTime(appointment.startAt),
                  style: textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusChip(status: appointment.status, startAt: appointment.startAt),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              AppAvatar(name: appointment.doctorName),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appointment.doctorName, style: textTheme.bodyMedium),
                    Text(
                      '${appointment.specialtyName} · ${appointment.modality.label}',
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
