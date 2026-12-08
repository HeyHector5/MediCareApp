import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/chat/open_chat.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/appointment_providers.dart';
import '../widgets/appointment_info_row.dart';
import '../widgets/cancel_appointment_dialog.dart';

// Doctor card avatar (branding.md, section 7).
const double _avatarSize = 56;

/// "Detalle de la cita", patient view. Route: AppRoutes.appointmentDetail,
/// argument: appointmentId.
class AppointmentDetailScreen extends ConsumerStatefulWidget {
  const AppointmentDetailScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  ConsumerState<AppointmentDetailScreen> createState() => _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends ConsumerState<AppointmentDetailScreen> {
  bool _cancelling = false;

  @override
  Widget build(BuildContext context) {
    final appointmentAsync = ref.watch(appointmentProvider(widget.appointmentId));

    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de la cita')),
      body: SafeArea(
        child: appointmentAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(
            onRetry: () => ref.invalidate(appointmentProvider(widget.appointmentId)),
          ),
          data: (appointment) {
            if (appointment == null) {
              return const EmptyState(
                icon: Icons.calendar_month_rounded,
                title: 'No encontramos esta cita',
                message: 'Vuelve a Mis citas e inténtalo de nuevo.',
              );
            }
            return _buildContent(appointment);
          },
        ),
      ),
    );
  }

  Widget _buildContent(Appointment appointment) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        _DoctorCard(appointment: appointment),
        const SizedBox(height: AppSpacing.md),
        _DetailsCard(appointment: appointment),
        const SizedBox(height: AppSpacing.xl),
        if (appointment.isVideoCall && appointment.isScheduled) ...[
          AppButton(
            label: 'Unirse a la videollamada',
            icon: Icons.videocam_rounded,
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.videoCall,
              arguments: appointment.id,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        AppButton(
          label: 'Escribirle al médico',
          variant: AppButtonVariant.secondary,
          icon: Icons.chat_bubble_rounded,
          onPressed: () => openChatWith(
            context,
            ref,
            patientId: appointment.patientId,
            patientName: appointment.patientName,
            doctorId: appointment.doctorId,
            doctorName: appointment.doctorName,
          ),
        ),
        if (appointment.isScheduled) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Cancelar cita',
            variant: AppButtonVariant.destructive,
            isLoading: _cancelling,
            onPressed: () => _cancel(appointment),
          ),
        ],
      ],
    );
  }

  Future<void> _cancel(Appointment appointment) async {
    if (_cancelling) return;
    final confirmed = await confirmCancelAppointment(context, appointment);
    if (!confirmed || !mounted) return;

    setState(() => _cancelling = true);
    String? message;
    var leave = true;
    try {
      await ref
          .read(appointmentRepositoryProvider)
          .cancelAppointment(appointment.id, UserRole.patient);
      message = 'Cancelamos tu cita. El horario quedó libre.';
    } on TimeoutException {
      // The cancellation stays queued and syncs on reconnect.
      message = 'Cancelamos tu cita. Se confirmará cuando vuelvas a tener conexión.';
    } catch (_) {
      message = 'No pudimos cancelar tu cita. Revisa tu internet e inténtalo de nuevo.';
      leave = false;
    }
    if (!mounted) return;
    setState(() => _cancelling = false);
    showAppSnackBar(context, message);
    if (leave) Navigator.pop(context);
  }
}

/// Avatar, name and specialty of the doctor.
class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      child: Row(
        children: [
          AppAvatar(name: appointment.doctorName, size: _avatarSize),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appointment.doctorName, style: textTheme.titleMedium),
                Text(
                  appointment.specialtyName,
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Date with the status chip, time and duration, modality and reason.
class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.appointment});

  final Appointment appointment;

  String? get _cancelledByText => switch (appointment.cancelledBy) {
        UserRole.patient => 'La cancelaste tú.',
        UserRole.doctor => 'La canceló tu médico.',
        null => null,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);
    final reason = appointment.reason.trim();
    final cancelledBy = appointment.isCancelled ? _cancelledByText : null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  formatLongDate(appointment.startAt),
                  style: textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusChip(status: appointment.status, startAt: appointment.startAt),
            ],
          ),
          if (cancelledBy != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(cancelledBy, style: secondary),
          ],
          const SizedBox(height: AppSpacing.sm),
          AppointmentInfoRow(
            icon: Icons.schedule_rounded,
            text: '${formatTime(appointment.startAt)} · '
                '${appointment.durationMinutes} minutos',
          ),
          const SizedBox(height: AppSpacing.sm),
          AppointmentInfoRow(
            icon: modalityIcon(appointment.modality),
            text: appointment.modality.label,
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Motivo de la consulta', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            reason.isEmpty ? 'No indicaste un motivo.' : reason,
            style: reason.isEmpty ? secondary : textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
