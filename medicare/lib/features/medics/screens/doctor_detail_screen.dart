import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/appointments/utils/available_slots.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/medics_providers.dart';

// Avatar size for the doctor profile (branding.md, section 7).
const double _avatarSize = 96;
// How many days ahead we look for days the doctor works.
const int _daysAhead = 14;

/// Days in the next [_daysAhead] days (today included) on which the doctor
/// works and that are not blocked.
List<DateTime> _availableDays(Availability availability) {
  final now = DateTime.now();
  final limit = DateTime(now.year, now.month, now.day + _daysAhead);
  return nextAvailableDays(availability, now, _daysAhead)
      .where((day) => day.isBefore(limit))
      .toList();
}

class DoctorDetailScreen extends ConsumerStatefulWidget {
  const DoctorDetailScreen({super.key, required this.doctorId});

  final String doctorId;

  @override
  ConsumerState<DoctorDetailScreen> createState() => _DoctorDetailScreenState();
}

class _DoctorDetailScreenState extends ConsumerState<DoctorDetailScreen> {
  DateTime? _selectedDay;

  @override
  Widget build(BuildContext context) {
    final doctorAsync = ref.watch(doctorProvider(widget.doctorId));

    return Scaffold(
      appBar: AppBar(title: const Text('Médico')),
      body: SafeArea(
        child: doctorAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(
            onRetry: () => ref.invalidate(doctorProvider(widget.doctorId)),
          ),
          data: (doctor) {
            if (doctor == null) {
              return const EmptyState(
                icon: Icons.search_rounded,
                title: 'No encontramos al médico',
                message: 'Vuelve a la lista e inténtalo de nuevo.',
              );
            }
            return _buildContent(doctor);
          },
        ),
      ),
    );
  }

  Widget _buildContent(Doctor doctor) {
    final textTheme = Theme.of(context).textTheme;
    final days = _availableDays(doctor.availability);
    final selected = _selectedDay ?? (days.isEmpty ? null : days.first);
    final years = doctor.yearsOfExperience;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Row(
                children: [
                  AppAvatar(name: doctor.name, size: _avatarSize),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(doctor.name, style: textTheme.headlineSmall),
                        Text(
                          doctor.specialtyName,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (years > 0) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            years == 1
                                ? '1 año de experiencia'
                                : '$years años de experiencia',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final modality in doctor.modalities)
                    _InfoChip(
                      label: modality.label,
                      icon: modality == AppointmentModality.videoCall
                          ? Icons.videocam_rounded
                          : null,
                    ),
                ],
              ),
              if (doctor.description.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Text('Sobre el médico', style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(doctor.description, style: textTheme.bodyMedium),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text('Horarios disponibles', style: textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Citas de ${doctor.availability.slotMinutes} minutos',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              if (selected == null)
                Text(
                  'Este médico no tiene horarios disponibles por ahora.',
                  style: textTheme.bodyMedium,
                )
              else ...[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final day in days)
                      AppChoiceChip(
                        label: formatShortDate(day),
                        selected: day == selected,
                        onTap: () => setState(() => _selectedDay = day),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _SlotsSection(doctor: doctor, day: selected),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: AppButton(
            label: 'Reservar cita',
            icon: Icons.calendar_today_rounded,
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.bookAppointment,
              arguments: doctor.id,
            ),
          ),
        ),
      ],
    );
  }
}

/// Free times of one day: all slots minus booked ones (and past ones today).
class _SlotsSection extends ConsumerWidget {
  const _SlotsSection({required this.doctor, required this.day});

  final Doctor doctor;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final date = BookedSlot.formatDate(day);
    final key = (doctorId: doctor.id, date: date);
    final bookedAsync = ref.watch(bookedTimesProvider(key));

    return bookedAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (_, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('No pudimos cargar los horarios.', style: textTheme.bodyMedium),
          AppButton(
            label: 'Reintentar',
            variant: AppButtonVariant.text,
            expand: false,
            onPressed: () => ref.invalidate(bookedTimesProvider(key)),
          ),
        ],
      ),
      data: (booked) {
        final free = availableSlots(doctor.availability, day, booked, DateTime.now());

        if (free.isEmpty) {
          return Text(
            'No quedan horarios libres este día. Prueba con otro día.',
            style: textTheme.bodyMedium,
          );
        }
        return Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final time in free) AppChoiceChip(label: formatTimeString(time)),
          ],
        );
      },
    );
  }
}

/// Small label on a light primary background (modality, etc.).
class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: AppSpacing.md, color: AppColors.primaryDark),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(color: AppColors.primaryDark),
          ),
        ],
      ),
    );
  }
}
