import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

/// One appointment in the patient detail (doctor view): date and time with
/// the [StatusChip] on the right, then the modality and the reason. The whole
/// card is tappable.
class PatientAppointmentCard extends StatelessWidget {
  const PatientAppointmentCard({super.key, required this.appointment, this.onTap});

  final Appointment appointment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);
    final reason = appointment.reason.trim();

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
          const SizedBox(height: AppSpacing.xs),
          Text(appointment.modality.label, style: secondary),
          const SizedBox(height: AppSpacing.xs),
          Text(
            reason.isEmpty ? 'Sin motivo indicado' : reason,
            style: reason.isEmpty ? secondary : textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
