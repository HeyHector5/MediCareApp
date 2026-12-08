import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/appointments/providers/appointment_providers.dart';
import 'package:medicare/features/appointments/utils/available_slots.dart';
import 'package:medicare/features/medics/providers/medics_providers.dart';
import 'package:medicare/models/models.dart';

// Bottom sheets llevan elevación 3 (branding.md, sección 5).
const double _sheetElevation = 3;
// Cuántos días de trabajo del médico se ofrecen.
const int _daysToShow = 14;

/// Abre el selector para mover [appointment] a otro horario libre del médico.
/// Devuelve el nuevo inicio si se guardó, o null si se cerró sin cambios.
Future<DateTime?> showRescheduleAppointmentSheet(
  BuildContext context,
  Appointment appointment,
) {
  return showModalBottomSheet<DateTime>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    elevation: _sheetElevation,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    ),
    builder: (_) => RescheduleAppointmentSheet(appointment: appointment),
  );
}

/// Días y horarios libres del médico (available_slots.dart) y el botón para
/// guardar el cambio con rescheduleAppointment. Si el horario se ocupó
/// mientras tanto, lo dice aquí mismo y deja elegir otro.
class RescheduleAppointmentSheet extends ConsumerStatefulWidget {
  const RescheduleAppointmentSheet({super.key, required this.appointment});

  final Appointment appointment;

  @override
  ConsumerState<RescheduleAppointmentSheet> createState() =>
      _RescheduleAppointmentSheetState();
}

class _RescheduleAppointmentSheetState
    extends ConsumerState<RescheduleAppointmentSheet> {
  DateTime? _day;
  String? _time;
  bool _saving = false;

  /// Error del último intento. Se muestra dentro del sheet: un SnackBar
  /// quedaría detrás de él.
  String? _error;

  String get _doctorId => widget.appointment.doctorId;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final doctorAsync = ref.watch(doctorProvider(_doctorId));
    final doctor = doctorAsync.value;

    final days = doctor == null
        ? const <DateTime>[]
        : nextAvailableDays(doctor.availability, now, _daysToShow);
    final day = days.contains(_day) ? _day : null;
    final freeTimes = doctor == null || day == null
        ? null
        : _freeTimes(doctor, day, now);
    // La hora elegida solo cuenta mientras siga libre.
    final time = (freeTimes?.value?.contains(_time) ?? false) ? _time : null;

    final Widget content;
    if (doctor != null) {
      content = _buildPicker(days, day, freeTimes, time);
    } else if (doctorAsync.isLoading) {
      content = const _Loading();
    } else if (doctorAsync.hasError) {
      content = _RetryHint(
        text: 'No pudimos cargar tu horario. Revisa tu internet.',
        onRetry: () => ref.invalidate(doctorProvider(_doctorId)),
      );
    } else {
      content = const _Hint('No encontramos tu horario de atención.');
    }

    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Semantics(
            header: true,
            child: Text('Reprogramar cita', style: textTheme.titleLarge),
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: content,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.error),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppButton(
                label: 'Confirmar nuevo horario',
                isLoading: _saving,
                onPressed: day != null && time != null
                    ? () => _confirm(day, time)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Horarios libres de [day], o el estado de carga/error de los ocupados.
  AsyncValue<List<String>> _freeTimes(
    Doctor doctor,
    DateTime day,
    DateTime now,
  ) {
    final key = (doctorId: doctor.id, date: BookedSlot.formatDate(day));
    return ref
        .watch(bookedTimesProvider(key))
        .whenData(
          (booked) => availableSlots(doctor.availability, day, booked, now),
        );
  }

  Widget _buildPicker(
    List<DateTime> days,
    DateTime? day,
    AsyncValue<List<String>>? freeTimes,
    String? time,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Fecha'),
        if (days.isEmpty)
          const _Hint('No tienes días de atención en las próximas semanas.')
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final option in days) ...[
                  if (option != days.first)
                    const SizedBox(width: AppSpacing.sm),
                  AppChoiceChip(
                    label: formatShortDate(option),
                    selected: option == day,
                    onTap: () => _select(day: option),
                  ),
                ],
              ],
            ),
          ),
        if (days.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const _SectionTitle('Horario'),
          if (day == null || freeTimes == null)
            const _Hint('Elige una fecha para ver los horarios libres.')
          else
            _buildTimes(day, freeTimes, time),
        ],
      ],
    );
  }

  Widget _buildTimes(
    DateTime day,
    AsyncValue<List<String>> freeTimes,
    String? selected,
  ) {
    return freeTimes.when(
      loading: () => const _Loading(),
      error: (_, _) => _RetryHint(
        text: 'No pudimos cargar los horarios. Revisa tu internet.',
        onRetry: () => ref.invalidate(
          bookedTimesProvider((
            doctorId: _doctorId,
            date: BookedSlot.formatDate(day),
          )),
        ),
      ),
      data: (times) {
        if (times.isEmpty) {
          return const _Hint('No hay horarios libres este día.');
        }
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final option in times)
              AppChoiceChip(
                label: formatTimeString(option),
                selected: option == selected,
                onTap: () => _select(day: day, time: option),
              ),
          ],
        );
      },
    );
  }

  /// Elegir otro día borra la hora; mientras guarda no se cambia nada.
  void _select({required DateTime day, String? time}) {
    if (_saving) return;
    setState(() {
      _day = day;
      _time = time;
      _error = null;
    });
  }

  Future<void> _confirm(DateTime day, String time) async {
    if (_saving) return;
    final startAt = slotStartAt(day, time);
    setState(() {
      _saving = true;
      _error = null;
    });

    String? error;
    var slotTaken = false;
    try {
      await ref
          .read(appointmentRepositoryProvider)
          .rescheduleAppointment(widget.appointment.id, startAt);
    } on SlotTakenException {
      slotTaken = true;
      error = 'Ese horario se acaba de ocupar. Elige otro.';
    } on StateError {
      // La cita se canceló o se completó mientras tanto.
      error = 'Esta cita ya no está activa y no se puede reprogramar.';
    } on TimeoutException {
      // Las transacciones necesitan conexión: no se guardó nada.
      error = 'No pudimos reprogramar la cita. Revisa tu internet e inténtalo de nuevo.';
    } catch (_) {
      error = 'No pudimos reprogramar la cita. Inténtalo de nuevo.';
    }

    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(startAt);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
      if (slotTaken) _time = null;
    });
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

/// Explicación corta cuando no hay nada que elegir.
class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: AppColors.textSecondary),
    );
  }
}

class _RetryHint extends StatelessWidget {
  const _RetryHint({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Hint(text),
        AppButton(
          label: 'Reintentar',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.all(AppSpacing.md),
      child: LoadingView(),
    );
  }
}
