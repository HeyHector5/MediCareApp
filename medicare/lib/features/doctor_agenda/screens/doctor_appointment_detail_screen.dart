import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/appointments/providers/appointment_providers.dart';
import 'package:medicare/features/doctor_agenda/providers/doctor_agenda_providers.dart';
import 'package:medicare/features/doctor_agenda/utils/agenda_formatters.dart';
import 'package:medicare/features/doctor_agenda/widgets/doctor_cancel_appointment_dialog.dart';
import 'package:medicare/features/doctor_agenda/widgets/reschedule_appointment_sheet.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

/// Detalle de una cita, vista del médico: datos del paciente, motivo y acciones.
/// Ruta: AppRoutes.doctorAppointmentDetail, argumento: appointmentId.
///
/// La cita se lee en tiempo real (doctorAppointmentProvider): al reprogramar o
/// cancelar, la pantalla se actualiza sola.
class DoctorAppointmentDetailScreen extends ConsumerStatefulWidget {
  const DoctorAppointmentDetailScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  ConsumerState<DoctorAppointmentDetailScreen> createState() =>
      _DoctorAppointmentDetailScreenState();
}

// Las acciones viven aquí y no en _DetailBody: al cancelar, el stream quita
// los botones enseguida, y esta pantalla sigue montada para avisar y volver.
class _DoctorAppointmentDetailScreenState
    extends ConsumerState<DoctorAppointmentDetailScreen> {
  bool _cancelling = false;

  String get appointmentId => widget.appointmentId;

  Future<void> _reschedule(Appointment appointment) async {
    final newStartAt = await showRescheduleAppointmentSheet(
      context,
      appointment,
    );
    if (newStartAt == null || !mounted) return;
    showAppSnackBar(
      context,
      'Cita reprogramada para el ${formatShortDate(newStartAt)} '
      'a las ${formatTime(newStartAt)}.',
    );
  }

  Future<void> _cancel(Appointment appointment) async {
    if (_cancelling) return;
    final confirmed = await confirmDoctorCancelAppointment(
      context,
      appointment,
    );
    if (!confirmed || !mounted) return;

    setState(() => _cancelling = true);
    String message;
    var leave = true;
    try {
      await ref
          .read(appointmentRepositoryProvider)
          .cancelAppointment(appointment.id, UserRole.doctor);
      message = 'Cita cancelada. El horario quedó libre.';
    } on TimeoutException {
      // La cancelación queda en cola y se sincroniza al volver la conexión.
      message =
          'Cita cancelada. Se confirmará cuando vuelvas a tener conexión.';
    } catch (_) {
      message = 'No pudimos cancelar la cita. Revisa tu internet e inténtalo de nuevo.';
      leave = false;
    }
    if (!mounted) return;
    setState(() => _cancelling = false);
    showAppSnackBar(context, message);
    if (leave) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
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
          return _DetailBody(
            appointment: appointment,
            isCancelling: _cancelling,
            onReschedule: () => _reschedule(appointment),
            onCancel: () => _cancel(appointment),
          );
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({
    required this.appointment,
    required this.isCancelling,
    required this.onReschedule,
    required this.onCancel,
  });

  final Appointment appointment;
  final bool isCancelling;
  final VoidCallback onReschedule;
  final VoidCallback onCancel;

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
      const SizedBox(height: AppSpacing.sm),
      AppButton(
        label: 'Reprogramar',
        icon: Icons.event_repeat_rounded,
        variant: AppButtonVariant.secondary,
        onPressed: isCancelling ? null : onReschedule,
      ),
      const SizedBox(height: AppSpacing.sm),
      AppButton(
        label: 'Cancelar cita',
        variant: AppButtonVariant.destructive,
        isLoading: isCancelling,
        onPressed: onCancel,
      ),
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
