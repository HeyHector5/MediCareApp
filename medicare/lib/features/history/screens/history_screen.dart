import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/history_providers.dart';
import '../utils/history_formatters.dart';
import '../widgets/history_appointment_card.dart';
import '../widgets/history_filters.dart';

/// "Historial de consultas": completed and cancelled appointments of the
/// patient, grouped by month. Opened from the "Historial" tab of "Mis citas",
/// so it has a back arrow and no bottom menu.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  HistoryFilters _filters = const HistoryFilters();

  void _setFilters(HistoryFilters filters) => setState(() => _filters = filters);

  @override
  Widget build(BuildContext context) {
    final historyAsync = ref.watch(patientHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Historial de consultas')),
      body: SafeArea(
        child: historyAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(onRetry: () => ref.invalidate(patientHistoryProvider)),
          data: (appointments) {
            if (appointments.isEmpty) {
              return const EmptyState(
                icon: Icons.history_rounded,
                title: 'Aún no tienes consultas',
                message: 'Aquí verás las citas que ya completaste.',
              );
            }
            return _FilteredHistory(
              appointments: appointments,
              filters: _filters,
              onFiltersChanged: _setFilters,
            );
          },
        ),
      ),
    );
  }
}

class _FilteredHistory extends StatelessWidget {
  const _FilteredHistory({
    required this.appointments,
    required this.filters,
    required this.onFiltersChanged,
  });

  final List<Appointment> appointments;
  final HistoryFilters filters;
  final ValueChanged<HistoryFilters> onFiltersChanged;

  @override
  Widget build(BuildContext context) {
    final visible = filters.apply(appointments, DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: HistoryFilterBar(
            filters: filters,
            options: HistoryFilterOptions.from(appointments),
            onChanged: onFiltersChanged,
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const EmptyState(
                  icon: Icons.search_rounded,
                  title: 'No hay consultas con estos filtros',
                  message: 'Prueba con otra fecha, médico o especialidad.',
                )
              : _MonthGroupedList(
                  appointments: visible,
                  // The query stops at historyLimit, so older ones aren't loaded.
                  showLimitNote: appointments.length >= historyLimit,
                ),
        ),
      ],
    );
  }
}

class _MonthGroupedList extends StatelessWidget {
  const _MonthGroupedList({required this.appointments, required this.showLimitNote});

  /// Already sorted newest first.
  final List<Appointment> appointments;
  final bool showLimitNote;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final children = <Widget>[];
    String? currentMonth;

    for (final appointment in appointments) {
      final month = formatMonthYear(appointment.startAt);
      if (month != currentMonth) {
        if (currentMonth != null) children.add(const SizedBox(height: AppSpacing.lg));
        children
          ..add(Semantics(header: true, child: Text(month, style: textTheme.titleLarge)))
          ..add(const SizedBox(height: AppSpacing.sm));
        currentMonth = month;
      } else {
        children.add(const SizedBox(height: AppSpacing.md));
      }
      children.add(
        HistoryAppointmentCard(
          appointment: appointment,
          onTap: () => Navigator.pushNamed(
            context,
            AppRoutes.consultationDetail,
            arguments: appointment.id,
          ),
        ),
      );
    }

    if (showLimitNote) {
      children
        ..add(const SizedBox(height: AppSpacing.lg))
        ..add(Text(
          'Mostramos tus $historyLimit consultas más recientes.',
          style: textTheme.bodySmall,
        ));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      children: children,
    );
  }
}
