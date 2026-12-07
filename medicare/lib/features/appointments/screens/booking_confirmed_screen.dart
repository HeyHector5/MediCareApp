import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

import '../providers/appointment_providers.dart';

// Success icon size, the same as the state views (branding.md, section 7).
const double _successIconSize = 48;

/// "Cita confirmada": summary of the appointment just booked.
/// Route: AppRoutes.bookingConfirmed, argument: appointmentId.
///
/// Both buttons, and the system back gesture, go back to the first route
/// (the home with the bottom menu).
class BookingConfirmedScreen extends ConsumerWidget {
  const BookingConfirmedScreen({super.key, required this.appointmentId});

  final String appointmentId;

  static void _backToHome(BuildContext context) =>
      Navigator.popUntil(context, (route) => route.isFirst);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appointmentAsync = ref.watch(appointmentProvider(appointmentId));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToHome(context);
      },
      child: Scaffold(
        body: SafeArea(
          child: appointmentAsync.when(
            loading: () => const LoadingView(),
            error: (_, _) => ErrorState(
              onRetry: () => ref.invalidate(appointmentProvider(appointmentId)),
            ),
            data: (appointment) {
              if (appointment == null) {
                return EmptyState(
                  icon: Icons.calendar_month_rounded,
                  title: 'No encontramos tu cita',
                  message: 'Revísala en Mis citas.',
                  actionLabel: 'Volver al inicio',
                  onAction: () => _backToHome(context),
                );
              }
              return _Content(
                appointment: appointment,
                onDone: () => _backToHome(context),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.appointment, required this.onDone});

  final Appointment appointment;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xxl,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Icon(
                  Icons.check_circle_rounded,
                  size: _successIconSize,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text('Tu cita quedó reservada', style: textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Te enviaremos un recordatorio antes de la cita.',
                style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              _AppointmentSummary(appointment: appointment),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton(label: 'Ver mis citas', onPressed: onDone),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Volver al inicio',
                variant: AppButtonVariant.text,
                onPressed: onDone,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Appointment card: date with the status chip on the right, then time,
/// doctor and modality (branding.md, section 6).
class _AppointmentSummary extends StatelessWidget {
  const _AppointmentSummary({required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);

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
          const SizedBox(height: AppSpacing.sm),
          _InfoRow(
            icon: Icons.schedule_rounded,
            text: formatTime(appointment.startAt),
          ),
          const SizedBox(height: AppSpacing.sm),
          _InfoRow(
            icon: Icons.medical_services_rounded,
            text: appointment.doctorName,
          ),
          Padding(
            padding: const EdgeInsets.only(left: _InfoRow.textIndent),
            child: Text(appointment.specialtyName, style: secondary),
          ),
          const SizedBox(height: AppSpacing.sm),
          _InfoRow(
            icon: appointment.isVideoCall
                ? Icons.videocam_rounded
                : Icons.calendar_month_rounded,
            text: appointment.modality.label,
          ),
          if (appointment.reason.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text('Motivo: ${appointment.reason}', style: secondary),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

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
