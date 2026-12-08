import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/doctor_agenda/utils/agenda_formatters.dart';
import 'package:medicare/models/models.dart';

/// Tarjeta de una cita en la agenda del médico (branding.md, "Tarjeta de cita"):
/// hora (titleMedium) con el StatusChip a la derecha; debajo paciente y modalidad.
class AgendaAppointmentTile extends StatelessWidget {
  const AgendaAppointmentTile({
    super.key,
    required this.appointment,
    required this.onTap,
  });

  final Appointment appointment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(
      color: AppColors.textSecondary,
    );

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${formatAgendaTime(appointment.startAt)} – '
                  '${formatAgendaTime(appointment.endAt)}',
                  style: textTheme.titleMedium,
                ),
              ),
              StatusChip(
                status: appointment.status,
                startAt: appointment.startAt,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(appointment.patientName, style: textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Icon(
                appointment.isVideoCall
                    ? Icons.videocam_rounded
                    : Icons.medical_services_rounded,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(appointment.modality.label, style: secondary),
            ],
          ),
        ],
      ),
    );
  }
}
