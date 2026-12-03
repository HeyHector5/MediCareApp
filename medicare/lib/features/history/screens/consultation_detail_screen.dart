import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/history_providers.dart';
import '../utils/history_formatters.dart';
import '../widgets/consultation_summary.dart';

// Doctor avatar size from branding.md section 7; AppAvatar has no named size for it.
const double _doctorAvatarSize = 56;

/// "Detalle de la consulta" of a past appointment. Receives the appointmentId.
class ConsultationDetailScreen extends ConsumerWidget {
  const ConsultationDetailScreen({super.key, required this.appointmentId});

  /// For the router: `settings.arguments` should be the appointmentId (String).
  /// Anything else shows the "not found" state instead of crashing.
  factory ConsultationDetailScreen.fromArguments(Object? arguments) =>
      ConsultationDetailScreen(appointmentId: arguments is String ? arguments : '');

  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de la consulta')),
      body: SafeArea(
        child: appointmentId.isEmpty ? const _NotFound() : _buildBody(ref),
      ),
    );
  }

  Widget _buildBody(WidgetRef ref) {
    final provider = historyAppointmentProvider(appointmentId);
    return ref.watch(provider).when(
          loading: () => const LoadingView(),
          error: (error, _) => isHistoryAccessDenied(error)
              ? const _NotFound()
              : ErrorState(onRetry: () => ref.invalidate(provider)),
          data: (appointment) =>
              appointment == null ? const _NotFound() : _Detail(appointment: appointment),
        );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return const ErrorState(
      title: 'No encontramos esta consulta',
      message: 'Es posible que ya no exista. Vuelve al historial e inténtalo de nuevo.',
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final consultation = appointment.consultation;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(appointment: appointment),
          const SizedBox(height: AppSpacing.lg),
          if (appointment.isCancelled)
            _MessageCard(
              title: 'Cita cancelada',
              message: _cancelledMessage(appointment),
            )
          else if (appointment.isCompleted && consultation != null) ...[
            Semantics(
              header: true,
              child: Text(
                'Resumen de la consulta',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ConsultationSummary(consultation: consultation),
          ] else if (appointment.isCompleted)
            const _MessageCard(
              title: 'Sin resumen registrado',
              message: 'Tu médico aún no registra el resumen de esta consulta. '
                  'Cuando lo haga, lo verás aquí.',
            )
          else
            const _MessageCard(
              title: 'Esta cita aún no se realiza',
              message: 'Cuando termine la consulta, verás aquí el resumen.',
            ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(
            label: 'Reservar seguimiento',
            onPressed: appointment.doctorId.isEmpty
                ? null
                : () => Navigator.pushNamed(
                      context,
                      AppRoutes.bookAppointment,
                      arguments: appointment.doctorId,
                    ),
          ),
        ],
      ),
    );
  }
}

String _cancelledMessage(Appointment appointment) {
  final doctorName = appointment.doctorName.trim();
  return switch (appointment.cancelledBy) {
    UserRole.patient => 'Cancelaste esta cita.',
    UserRole.doctor when doctorName.isNotEmpty => '$doctorName canceló esta cita.',
    UserRole.doctor => 'Tu médico canceló esta cita.',
    null => 'Esta cita fue cancelada.',
  };
}

class _Header extends StatelessWidget {
  const _Header({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final startAt = appointment.startAt;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AppAvatar(name: appointment.doctorName, size: _doctorAvatarSize),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(appointment.doctorName, style: textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      appointment.specialtyName,
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _InfoRow(icon: Icons.calendar_month_rounded, text: formatLongDate(startAt)),
                    const SizedBox(height: AppSpacing.sm),
                    _InfoRow(icon: Icons.schedule_rounded, text: formatTime(startAt)),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusChip(status: appointment.status, startAt: startAt),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.textSecondary),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
