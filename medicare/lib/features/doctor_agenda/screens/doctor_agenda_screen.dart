import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/doctor_agenda/providers/doctor_agenda_providers.dart';
import 'package:medicare/features/doctor_agenda/utils/agenda_formatters.dart';
import 'package:medicare/features/doctor_agenda/widgets/agenda_appointment_tile.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

/// Día o semana.
enum _AgendaMode { day, week }

/// Pestaña "Agenda" del médico: sus citas del día o de la semana.
/// Flujo: Agenda > Detalle de la cita > Videollamada > Registro de la consulta.
class DoctorAgendaScreen extends ConsumerStatefulWidget {
  const DoctorAgendaScreen({super.key});

  @override
  ConsumerState<DoctorAgendaScreen> createState() => _DoctorAgendaScreenState();
}

class _DoctorAgendaScreenState extends ConsumerState<DoctorAgendaScreen> {
  _AgendaMode _mode = _AgendaMode.day;

  /// El día que se está mirando (en modo semana, cualquier día de esa semana).
  DateTime _selectedDay = startOfDay(DateTime.now());

  /// Desde y hasta qué fecha pedir citas, según el modo.
  AgendaRange get _range {
    if (_mode == _AgendaMode.day) {
      return (
        from: _selectedDay,
        to: _selectedDay.add(const Duration(days: 1)),
      );
    }
    final monday = startOfWeek(_selectedDay);
    return (from: monday, to: monday.add(const Duration(days: 7)));
  }

  /// Avanza o retrocede un día o una semana. [direction] es 1 o -1.
  void _move(int direction) {
    final days = _mode == _AgendaMode.day ? 1 : 7;
    setState(() {
      _selectedDay = startOfDay(
        _selectedDay.add(Duration(days: days * direction)),
      );
    });
  }

  String get _periodLabel {
    if (_mode == _AgendaMode.day) {
      return isSameDay(_selectedDay, DateTime.now())
          ? 'Hoy'
          : formatAgendaShortDate(_selectedDay);
    }
    final range = _range;
    final sunday = range.to.subtract(const Duration(days: 1));
    return '${formatAgendaShortDate(range.from)} – '
        '${formatAgendaShortDate(sunday)}';
  }

  void _openAppointment(Appointment appointment) {
    Navigator.pushNamed(
      context,
      AppRoutes.doctorAppointmentDetail,
      arguments: appointment.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final range = _range;
    final appointments = ref.watch(doctorAgendaProvider(range));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Agenda'),
        actions: [
          if (!isSameDay(_selectedDay, DateTime.now()))
            TextButton(
              onPressed: () =>
                  setState(() => _selectedDay = startOfDay(DateTime.now())),
              child: const Text('Hoy'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: SegmentedButton<_AgendaMode>(
              segments: const [
                ButtonSegment(value: _AgendaMode.day, label: Text('Día')),
                ButtonSegment(value: _AgendaMode.week, label: Text('Semana')),
              ],
              selected: {_mode},
              onSelectionChanged: (selection) =>
                  setState(() => _mode = selection.first),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: [
                IconButton(
                  tooltip: _mode == _AgendaMode.day
                      ? 'Día anterior'
                      : 'Semana anterior',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => _move(-1),
                ),
                Expanded(
                  child: Text(
                    _periodLabel,
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: _mode == _AgendaMode.day
                      ? 'Día siguiente'
                      : 'Semana siguiente',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => _move(1),
                ),
              ],
            ),
          ),
          Expanded(
            child: appointments.when(
              loading: () => const LoadingView(),
              error: (_, _) => ErrorState(
                onRetry: () => ref.invalidate(doctorAgendaProvider(range)),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return EmptyState(
                    icon: Icons.event_available_rounded,
                    title: _mode == _AgendaMode.day
                        ? 'No tienes citas este día'
                        : 'No tienes citas esta semana',
                    message:
                        'Aquí verás las citas que te reserven tus pacientes.',
                  );
                }
                return _mode == _AgendaMode.day
                    ? _buildDayList(list)
                    : _buildWeekList(list, textTheme);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayList(List<Appointment> list) {
    return ListView.separated(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (_, index) => AgendaAppointmentTile(
        appointment: list[index],
        onTap: () => _openAppointment(list[index]),
      ),
    );
  }

  /// En la semana, las citas se agrupan por día con un título encima.
  Widget _buildWeekList(List<Appointment> list, TextTheme textTheme) {
    final children = <Widget>[];
    DateTime? currentDay;
    for (final appointment in list) {
      final day = startOfDay(appointment.startAt);
      if (currentDay == null || !isSameDay(day, currentDay)) {
        currentDay = day;
        children.add(
          Padding(
            padding: EdgeInsets.only(
              top: children.isEmpty ? 0 : AppSpacing.md,
              bottom: AppSpacing.sm,
            ),
            child: Text(
              formatAgendaLongDate(day),
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        );
      } else {
        children.add(const SizedBox(height: AppSpacing.sm));
      }
      children.add(
        AgendaAppointmentTile(
          appointment: appointment,
          onTap: () => _openAppointment(appointment),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: children,
    );
  }
}
