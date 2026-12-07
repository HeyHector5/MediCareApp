import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/doctor_agenda/providers/doctor_agenda_providers.dart';
import 'package:medicare/features/doctor_agenda/utils/agenda_formatters.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

/// Detalle de una cita, vista del médico: datos del paciente, motivo y acciones.
/// Ruta: AppRoutes.doctorAppointmentDetail, argumento: appointmentId.
class DoctorAppointmentDetailScreen extends ConsumerWidget {
  const DoctorAppointmentDetailScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appointment = ref.watch(doctorAppointmentProvider(appointmentId));

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de la cita')),
      body: appointment.when(
        loading: () => const LoadingView(),
        error: (_, _) => ErrorState(
          onRetry: () =>
              ref.invalidate(doctorAppointmentProvider(appointmentId)),
        ),
        data: (appointment) {
          if (appointment == null) {
            return const EmptyState(
              icon: Icons.error_outline_rounded,
              title: 'No encontramos esta cita',
              message: 'Puede que se haya borrado. Vuelve a tu agenda.',
            );
          }
          return _DetailBody(appointment: appointment);
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final patient = ref.watch(agendaPatientProvider(appointment.patientId));
    final phone = patient.value?.phone ?? '';

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                appointment.patientName,
                style: textTheme.headlineSmall,
              ),
            ),
            StatusChip(
              status: appointment.status,
              startAt: appointment.startAt,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _InfoRow(
          icon: Icons.calendar_month_rounded,
          text: formatAgendaLongDate(appointment.startAt),
        ),
        _InfoRow(
          icon: Icons.schedule_rounded,
          text:
              '${formatAgendaTime(appointment.startAt)} – '
              '${formatAgendaTime(appointment.endAt)}',
        ),
        _InfoRow(
          icon: appointment.isVideoCall
              ? Icons.videocam_rounded
              : Icons.medical_services_rounded,
          text: '${appointment.modality.label} · ${appointment.specialtyName}',
        ),
        if (phone.isNotEmpty) _InfoRow(icon: Icons.phone_rounded, text: phone),
        const SizedBox(height: AppSpacing.lg),
        Text('Motivo de la consulta', style: textTheme.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        Text(
          appointment.reason.isEmpty
              ? 'El paciente no escribió un motivo.'
              : appointment.reason,
          style: textTheme.bodyLarge,
        ),
        if (appointment.isCancelled) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            appointment.cancelledBy == UserRole.doctor
                ? 'Cancelaste esta cita.'
                : 'El paciente canceló esta cita.',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.error),
          ),
        ],
        if (appointment.consultation != null) ...[
          const SizedBox(height: AppSpacing.lg),
          _ConsultationSummary(consultation: appointment.consultation!),
        ],
        if (appointment.isScheduled) ...[
          const SizedBox(height: AppSpacing.xl),
          ..._actions(context),
        ],
      ],
    );
  }

  /// Un solo botón primario por pantalla (branding.md): si es videollamada,
  /// el primario es "Iniciar videollamada"; si es presencial, "Registrar consulta".
  List<Widget> _actions(BuildContext context) {
    final recordButton = AppButton(
      label: 'Registrar consulta',
      icon: Icons.edit_note_rounded,
      variant: appointment.isVideoCall
          ? AppButtonVariant.secondary
          : AppButtonVariant.primary,
      onPressed: () => Navigator.pushNamed(
        context,
        AppRoutes.recordConsultation,
        arguments: appointment.id,
      ),
    );

    return [
      if (appointment.isVideoCall) ...[
        AppButton(
          label: 'Iniciar videollamada',
          icon: Icons.videocam_rounded,
          onPressed: () => Navigator.pushNamed(
            context,
            AppRoutes.videoCall,
            arguments: appointment.id,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      recordButton,
      // PENDIENTE (CARLA): botones "Reprogramar" y "Cancelar cita".
      // Van aquí cuando existan rescheduleAppointment(appointmentId, newStartAt)
      // y cancelAppointment(appointmentId, UserRole.doctor). No escribir
      // nuestra propia lógica de horarios (MediCare-Responsabilities.txt).
    ];
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// Lo que el médico registró al terminar la cita.
class _ConsultationSummary extends StatelessWidget {
  const _ConsultationSummary({required this.consultation});

  final Consultation consultation;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Consulta registrada', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Text('Diagnóstico', style: textTheme.labelLarge),
          Text(consultation.diagnosis, style: textTheme.bodyMedium),
          if (consultation.notes.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('Notas', style: textTheme.labelLarge),
            Text(consultation.notes, style: textTheme.bodyMedium),
          ],
          if (consultation.recommendations.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('Recomendaciones', style: textTheme.labelLarge),
            for (final item in consultation.recommendations)
              Text('• $item', style: textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}
