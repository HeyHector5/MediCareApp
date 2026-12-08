import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

import '../providers/medics_providers.dart';
import '../providers/patients_providers.dart';

// Day chips: label and full name (for the tooltip and screen readers),
// 1 = lunes … 7 = domingo, like DateTime.weekday.
const _dayLabels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
const _dayNames = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

// Appointment lengths the doctor can choose, in minutes.
const _slotOptions = [15, 20, 30, 45, 60];

// How far ahead a day can be blocked.
const _blockDaysAhead = 365;

/// "Mi disponibilidad": the signed-in doctor edits doctors/{uid}.availability.
/// Route: AppRoutes.availability.
class AvailabilityScreen extends ConsumerStatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  ConsumerState<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends ConsumerState<AvailabilityScreen> {
  final _start = TextEditingController();
  final _end = TextEditingController();

  /// Edited copy. Null until the doctor is loaded.
  Availability? _draft;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    // Takes the saved availability once; later changes to the document don't
    // overwrite what the doctor is editing.
    ref.listenManual<AsyncValue<Doctor?>>(
      doctorProvider(uid),
      (_, next) {
        final doctor = next.value;
        if (_draft == null && doctor != null) _setDraft(doctor.availability);
      },
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  void _setDraft(Availability availability) {
    _start.text = formatTimeString(availability.startTime);
    _end.text = formatTimeString(availability.endTime);
    setState(() => _draft = availability);
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUidProvider);
    final doctorAsync = uid == null ? null : ref.watch(doctorProvider(uid));

    final Widget body;
    if (doctorAsync == null || (doctorAsync.hasValue && doctorAsync.value == null)) {
      body = const EmptyState(
        icon: Icons.event_available_rounded,
        title: 'No encontramos tu perfil de médico',
        message: 'Cierra sesión y vuelve a entrar. Si sigue pasando, avísale al equipo.',
      );
    } else if (_draft != null) {
      body = _buildForm(uid!, _draft!);
    } else if (doctorAsync.hasError) {
      body = ErrorState(onRetry: () => ref.invalidate(doctorProvider(uid!)));
    } else {
      body = const LoadingView();
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Mi disponibilidad')),
      body: SafeArea(child: body),
    );
  }

  Widget _buildForm(String uid, Availability draft) {
    final errors = _validate(draft);
    final today = _today();
    final blocked = draft.blockedDates.where((d) => d.compareTo(BookedSlot.formatDate(today)) >= 0).toList()
      ..sort();
    final slotOptions = {..._slotOptions, draft.slotMinutes}.toList()..sort();

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              const _Hint('Las citas ya reservadas no se modifican.'),
              const SizedBox(height: AppSpacing.lg),
              const _SectionTitle('Días de atención'),
              Row(
                children: [
                  for (var day = DateTime.monday; day <= DateTime.sunday; day++) ...[
                    if (day > DateTime.monday) const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Tooltip(
                        message: _dayNames[day - 1],
                        child: AppChoiceChip(
                          label: _dayLabels[day - 1],
                          selected: draft.days.contains(day),
                          onTap: () => _toggleDay(draft, day),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              _ErrorText(errors.days),
              const SizedBox(height: AppSpacing.lg),
              const _SectionTitle('Horario'),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      label: 'Desde',
                      controller: _start,
                      readOnly: true,
                      prefixIcon: Icons.schedule_rounded,
                      onTap: () => _pickTime(draft, isStart: true),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: AppTextField(
                      label: 'Hasta',
                      controller: _end,
                      readOnly: true,
                      prefixIcon: Icons.schedule_rounded,
                      onTap: () => _pickTime(draft, isStart: false),
                    ),
                  ),
                ],
              ),
              _ErrorText(errors.hours),
              const SizedBox(height: AppSpacing.lg),
              const _SectionTitle('Duración de cada cita'),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final minutes in slotOptions)
                    AppChoiceChip(
                      label: '$minutes min',
                      selected: draft.slotMinutes == minutes,
                      onTap: () => setState(() => _draft = draft.copyWith(slotMinutes: minutes)),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const _SectionTitle('Días bloqueados'),
              const _Hint('En estos días no se podrán reservar citas contigo.'),
              const SizedBox(height: AppSpacing.sm),
              if (blocked.isEmpty)
                const _Hint('No tienes días bloqueados.')
              else
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Column(
                    children: [
                      for (final date in blocked) ...[
                        if (date != blocked.first) const Divider(height: 1),
                        _BlockedDateRow(
                          date: date,
                          onRemove: () => setState(
                            () => _draft = draft.copyWith(
                              blockedDates: draft.blockedDates.where((d) => d != date).toList(),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Bloquear un día',
                variant: AppButtonVariant.secondary,
                icon: Icons.event_available_rounded,
                onPressed: () => _pickBlockedDate(draft),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppButton(
            label: 'Guardar cambios',
            isLoading: _saving,
            onPressed: errors.isEmpty ? () => _save(uid, draft) : null,
          ),
        ),
      ],
    );
  }

  void _toggleDay(Availability draft, int day) {
    final days = {...draft.days};
    if (!days.remove(day)) days.add(day);
    setState(() => _draft = draft.copyWith(days: days.toList()..sort()));
  }

  Future<void> _pickTime(Availability draft, {required bool isStart}) async {
    final current = _parse(isStart ? draft.startTime : draft.endTime);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: isStart ? 'Hora de inicio' : 'Hora de fin',
      cancelText: 'Volver',
      confirmText: 'Elegir',
    );
    if (picked == null || !mounted) return;

    final hhmm = '${picked.hour.toString().padLeft(2, '0')}:'
        '${picked.minute.toString().padLeft(2, '0')}';
    final latest = _draft ?? draft;
    if (isStart) {
      _start.text = formatTimeString(hhmm);
      setState(() => _draft = latest.copyWith(startTime: hhmm));
    } else {
      _end.text = formatTimeString(hhmm);
      setState(() => _draft = latest.copyWith(endTime: hhmm));
    }
  }

  Future<void> _pickBlockedDate(Availability draft) async {
    final tomorrow = _today().add(const Duration(days: 1));
    final last = _today().add(const Duration(days: _blockDaysAhead));
    final blocked = draft.blockedDates.toSet();
    bool selectable(DateTime day) => !blocked.contains(BookedSlot.formatDate(day));

    // The first selectable day, so the picker doesn't open on a blocked one.
    var initial = tomorrow;
    while (!selectable(initial) && initial.isBefore(last)) {
      initial = DateTime(initial.year, initial.month, initial.day + 1);
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: tomorrow,
      lastDate: last,
      selectableDayPredicate: selectable,
      helpText: 'Elige el día que no atenderás',
      cancelText: 'Volver',
      confirmText: 'Bloquear',
    );
    if (picked == null || !mounted) return;

    final latest = _draft ?? draft;
    final date = BookedSlot.formatDate(picked);
    setState(
      () => _draft = latest.copyWith(blockedDates: {...latest.blockedDates, date}.toList()..sort()),
    );
  }

  Future<void> _save(String uid, Availability draft) async {
    if (_saving) return;

    // Past blocked dates no longer matter: they are dropped when saving.
    final today = BookedSlot.formatDate(_today());
    final toSave = draft.copyWith(
      blockedDates: draft.blockedDates.where((d) => d.compareTo(today) >= 0).toList()..sort(),
    );

    setState(() => _saving = true);
    var saved = true;
    String message;
    try {
      await ref.read(availabilityRepositoryProvider).saveAvailability(uid, toSave);
      message = 'Disponibilidad actualizada';
    } on TimeoutException {
      // Firestore keeps the write queued offline and syncs it on reconnect.
      message = 'Guardamos tu disponibilidad. Se enviará cuando vuelvas a tener conexión.';
    } catch (_) {
      saved = false;
      message = 'No pudimos guardar tu disponibilidad. Revisa tu internet e inténtalo de nuevo.';
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (saved) _draft = toSave;
    });
    showAppSnackBar(context, message);
  }
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// "HH:mm" → minutes since midnight (0 if malformed).
int _parse(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return 0;
  return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
}

/// Validation messages of each section; null where everything is fine.
typedef _Errors = ({String? days, String? hours});

extension on _Errors {
  bool get isEmpty => days == null && hours == null;
}

_Errors _validate(Availability availability) {
  final start = _parse(availability.startTime);
  final end = _parse(availability.endTime);
  final slot = availability.slotMinutes;

  String? hours;
  if (end <= start) {
    hours = 'La hora "Hasta" debe ser después de la hora "Desde".';
  } else if (end - start < slot) {
    hours = 'El horario es muy corto: no cabe ni una cita de $slot minutos.';
  }

  return (
    days: availability.days.isEmpty ? 'Elige al menos un día de atención.' : null,
    hours: hours,
  );
}

class _BlockedDateRow extends StatelessWidget {
  const _BlockedDateRow({required this.date, required this.onRemove});

  /// "yyyy-MM-dd".
  final String date;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final day = DateTime.tryParse(date);

    return Row(
      children: [
        Expanded(
          child: Text(
            day == null ? date : formatLongDate(day),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        AppButton(
          label: 'Quitar',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: onRemove,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
    );
  }
}

/// Validation message under a section, in the error color. Nothing if null.
class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) {
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Text(
        text!,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.error),
      ),
    );
  }
}
