import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/medics/providers/medics_providers.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/appointment_providers.dart';
import '../utils/available_slots.dart';

// Doctor card avatar (branding.md, section 7).
const double _avatarSize = 56;
// How many bookable days are offered.
const int _daysToShow = 10;
// Time grid columns.
const int _timeColumns = 3;

/// "Reservar cita": pick a day, a free time, the modality and an optional
/// reason, then book. Route: AppRoutes.bookAppointment, argument: doctorId.
class BookAppointmentScreen extends ConsumerStatefulWidget {
  const BookAppointmentScreen({super.key, required this.doctorId});

  final String doctorId;

  @override
  ConsumerState<BookAppointmentScreen> createState() => _BookAppointmentScreenState();
}

class _BookAppointmentScreenState extends ConsumerState<BookAppointmentScreen> {
  final _reason = TextEditingController();

  DateTime? _day;
  String? _time;
  AppointmentModality? _modality;
  bool _booking = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doctorAsync = ref.watch(doctorProvider(widget.doctorId));
    // Watched so the patient is loaded by the time they confirm.
    ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Reservar cita')),
      body: SafeArea(
        child: doctorAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(
            onRetry: () => ref.invalidate(doctorProvider(widget.doctorId)),
          ),
          data: (doctor) {
            if (doctor == null) {
              return const EmptyState(
                icon: Icons.medical_services_rounded,
                title: 'No encontramos al médico',
                message: 'Vuelve a la lista de médicos e inténtalo de nuevo.',
              );
            }
            return _buildForm(doctor);
          },
        ),
      ),
    );
  }

  Widget _buildForm(Doctor doctor) {
    final now = DateTime.now();
    final availability = doctor.availability;

    // Skip days with no hours left (for example, today in the evening).
    final days = nextAvailableDays(availability, now, _daysToShow + 1)
        .where((day) => availableSlots(availability, day, const {}, now).isNotEmpty)
        .take(_daysToShow)
        .toList();
    final day = days.contains(_day) ? _day : null;

    // Modality: preselected when the doctor offers only one.
    final modalities = doctor.modalities;
    final modality = modalities.length == 1 ? modalities.first : _modality;

    // The chosen time only counts while it is still free.
    final freeTimes = day == null ? null : _freeTimes(doctor, day, now);
    final time = (freeTimes?.value?.contains(_time) ?? false) ? _time : null;

    final canBook = day != null && time != null && modality != null;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            children: [
              _DoctorCard(doctor: doctor),
              const SizedBox(height: AppSpacing.lg),
              const _SectionTitle('Fecha'),
              if (days.isEmpty)
                const _Hint('Este médico no tiene fechas disponibles por ahora. '
                    'Prueba con otro especialista.')
              else
                _DayPicker(
                  days: days,
                  selected: day,
                  onSelected: (value) => setState(() {
                    _day = value;
                    _time = null;
                  }),
                ),
              if (days.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                const _SectionTitle('Horario'),
                if (day == null)
                  const _Hint('Elige una fecha para ver los horarios libres.')
                else
                  _buildTimes(doctor, day, freeTimes!, time),
              ],
              const SizedBox(height: AppSpacing.lg),
              const _SectionTitle('Modalidad'),
              if (modalities.isEmpty)
                const _Hint('Este médico no tiene modalidades disponibles por ahora.')
              else
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final option in modalities)
                      AppChoiceChip(
                        label: option.label,
                        selected: option == modality,
                        onTap: () => setState(() => _modality = option),
                      ),
                  ],
                ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Motivo de la consulta (opcional)',
                hint: 'Cuéntale al médico qué te pasa',
                controller: _reason,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                maxLines: 3,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppButton(
            label: 'Confirmar reserva',
            isLoading: _booking,
            onPressed: canBook
                ? () => _confirm(doctor, slotStartAt(day, time), modality)
                : null,
          ),
        ),
      ],
    );
  }

  /// Free times of [day], or the loading/error state of the booked times.
  AsyncValue<List<String>> _freeTimes(Doctor doctor, DateTime day, DateTime now) {
    final key = (doctorId: doctor.id, date: BookedSlot.formatDate(day));
    return ref
        .watch(bookedTimesProvider(key))
        .whenData((booked) => availableSlots(doctor.availability, day, booked, now));
  }

  Widget _buildTimes(
    Doctor doctor,
    DateTime day,
    AsyncValue<List<String>> freeTimes,
    String? selected,
  ) {
    return freeTimes.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.md),
        child: LoadingView(),
      ),
      error: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Hint('No pudimos cargar los horarios. Revisa tu internet.'),
          AppButton(
            label: 'Reintentar',
            variant: AppButtonVariant.text,
            expand: false,
            onPressed: () => ref.invalidate(
              bookedTimesProvider(
                (doctorId: doctor.id, date: BookedSlot.formatDate(day)),
              ),
            ),
          ),
        ],
      ),
      data: (times) {
        if (times.isEmpty) {
          return const _Hint('No quedan horarios libres este día. Elige otra fecha.');
        }
        return _TimeGrid(
          times: times,
          selected: selected,
          onSelected: (value) => setState(() => _time = value),
        );
      },
    );
  }

  Future<void> _confirm(
    Doctor doctor,
    DateTime startAt,
    AppointmentModality modality,
  ) async {
    if (_booking) return;

    final patient = ref.read(currentUserProvider).value;
    if (patient == null) {
      showAppSnackBar(
        context,
        'No pudimos cargar tus datos. Revisa tu internet e inténtalo de nuevo.',
      );
      return;
    }

    setState(() => _booking = true);
    try {
      final appointmentId = await ref.read(appointmentRepositoryProvider).bookAppointment(
            doctor: doctor,
            patient: patient,
            startAt: startAt,
            modality: modality,
            reason: _reason.text,
          );
      if (!mounted) return;
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.bookingConfirmed,
        arguments: appointmentId,
      );
    } on SlotTakenException {
      if (!mounted) return;
      setState(() => _time = null);
      showAppSnackBar(context, SlotTakenException.message);
    } on TimeoutException {
      // Nothing was saved: booking needs a connection.
      if (mounted) {
        showAppSnackBar(
          context,
          'No pudimos conectarnos. Revisa tu internet e inténtalo de nuevo.',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(context, 'No pudimos reservar tu cita. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }
}

/// Doctor card: avatar, name and specialty (branding.md, section 6).
class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.doctor});

  final Doctor doctor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      child: Row(
        children: [
          AppAvatar(name: doctor.name, size: _avatarSize),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(doctor.name, style: textTheme.titleMedium),
                Text(
                  doctor.specialtyName,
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

/// Bookable days in a horizontal row.
class _DayPicker extends StatelessWidget {
  const _DayPicker({
    required this.days,
    required this.selected,
    required this.onSelected,
  });

  final List<DateTime> days;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final day in days) ...[
            if (day != days.first) const SizedBox(width: AppSpacing.sm),
            AppChoiceChip(
              label: formatShortDate(day),
              selected: day == selected,
              onTap: () => onSelected(day),
            ),
          ],
        ],
      ),
    );
  }
}

/// Free times in a grid of [_timeColumns] columns. Built with rows instead of
/// a GridView so each cell grows with the system text size.
class _TimeGrid extends StatelessWidget {
  const _TimeGrid({
    required this.times,
    required this.selected,
    required this.onSelected,
  });

  final List<String> times;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var start = 0; start < times.length; start += _timeColumns) {
      if (start > 0) rows.add(const SizedBox(height: AppSpacing.sm));
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var column = 0; column < _timeColumns; column++) ...[
              if (column > 0) const SizedBox(width: AppSpacing.sm),
              Expanded(child: _cell(start + column)),
            ],
          ],
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _cell(int index) {
    if (index >= times.length) return const SizedBox.shrink();
    final time = times[index];
    return AppChoiceChip(
      label: formatTimeString(time),
      selected: time == selected,
      onTap: () => onSelected(time),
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

/// Short explanation when a section has nothing to choose.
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
