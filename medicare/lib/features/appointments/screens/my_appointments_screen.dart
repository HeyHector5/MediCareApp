import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/appointment_providers.dart';
import '../widgets/appointment_card.dart';

// Extra space under the list so the floating button doesn't cover the last
// card.
const double _listBottomPadding = AppSpacing.xxl * 2;
// Floating button elevation (branding.md, section 5).
const double _fabElevation = 3;

/// "Mis citas" tab of the patient's bottom menu: upcoming appointments.
/// Lives inside PatientShell, so it has no back arrow nor its own menu.
class MyAppointmentsScreen extends ConsumerWidget {
  const MyAppointmentsScreen({super.key});

  // AppRoutes has no specialties route yet: the doctors list is the start of
  // the booking flow.
  static void _openBooking(BuildContext context) =>
      Navigator.pushNamed(context, AppRoutes.doctors);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appointmentsAsync = ref.watch(upcomingAppointmentsProvider);
    // Hidden while the empty state shows its own "Reservar cita" button.
    final showFab = appointmentsAsync.value?.isNotEmpty ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis citas'),
        automaticallyImplyLeading: false,
      ),
      floatingActionButton: showFab
          ? FloatingActionButton.extended(
              onPressed: () => _openBooking(context),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: _fabElevation,
              icon: const Icon(Icons.calendar_month_rounded),
              label: const Text('Reservar cita'),
            )
          : null,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _ListSelector(),
            Expanded(
              child: appointmentsAsync.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorState(
                  onRetry: () => ref.invalidate(upcomingAppointmentsProvider),
                ),
                data: (appointments) {
                  if (appointments.isEmpty) {
                    return EmptyState(
                      icon: Icons.calendar_month_rounded,
                      title: 'No tienes citas próximas',
                      message: 'Reserva una cita con el especialista que necesites.',
                      actionLabel: 'Reservar cita',
                      onAction: () => _openBooking(context),
                    );
                  }
                  return _AppointmentList(appointments: appointments);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Próximas" (this list) / "Historial" (ROBINSON's screen).
class _ListSelector extends StatelessWidget {
  const _ListSelector();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          AppChoiceChip(label: 'Próximas', selected: true, onTap: () {}),
          AppChoiceChip(
            label: 'Historial',
            onTap: () => Navigator.pushNamed(context, AppRoutes.history),
          ),
        ],
      ),
    );
  }
}

class _AppointmentList extends StatelessWidget {
  const _AppointmentList({required this.appointments});

  final List<Appointment> appointments;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        _listBottomPadding,
      ),
      itemCount: appointments.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        final appointment = appointments[index];
        return AppointmentCard(
          appointment: appointment,
          onTap: () => Navigator.pushNamed(
            context,
            AppRoutes.appointmentDetail,
            arguments: appointment.id,
          ),
        );
      },
    );
  }
}
