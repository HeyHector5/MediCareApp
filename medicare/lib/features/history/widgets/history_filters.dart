import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

// Bottom sheet elevation from branding.md section 5; the theme doesn't set it.
const double _sheetElevation = 3;

enum HistoryDateRange {
  all('Todas las fechas'),
  last30Days('Últimos 30 días'),
  last3Months('Últimos 3 meses');

  const HistoryDateRange(this.label);

  final String label;

  /// Earliest `startAt` included, or null for no limit.
  DateTime? since(DateTime now) {
    switch (this) {
      case HistoryDateRange.all:
        return null;
      case HistoryDateRange.last30Days:
        return DateTime(now.year, now.month, now.day - 30);
      case HistoryDateRange.last3Months:
        final month = DateUtils.addMonthsToMonthDate(now, -3);
        final lastDay = DateUtils.getDaysInMonth(month.year, month.month);
        return DateTime(month.year, month.month, now.day.clamp(1, lastDay));
    }
  }
}

/// Filters chosen by the user. They only work on data already loaded:
/// they never start a new Firestore query.
@immutable
class HistoryFilters {
  const HistoryFilters({
    this.dateRange = HistoryDateRange.all,
    this.doctorId,
    this.doctorName,
    this.specialtyName,
  });

  final HistoryDateRange dateRange;
  final String? doctorId;

  /// Kept to show the selected doctor in the button.
  final String? doctorName;
  final String? specialtyName;

  bool get isActive =>
      dateRange != HistoryDateRange.all || doctorId != null || specialtyName != null;

  HistoryFilters withDateRange(HistoryDateRange value) => HistoryFilters(
        dateRange: value,
        doctorId: doctorId,
        doctorName: doctorName,
        specialtyName: specialtyName,
      );

  HistoryFilters withDoctor(HistoryDoctorOption? value) => HistoryFilters(
        dateRange: dateRange,
        doctorId: value?.id,
        doctorName: value?.name,
        specialtyName: specialtyName,
      );

  HistoryFilters withSpecialty(String? value) => HistoryFilters(
        dateRange: dateRange,
        doctorId: doctorId,
        doctorName: doctorName,
        specialtyName: value,
      );

  List<Appointment> apply(List<Appointment> appointments, DateTime now) {
    final since = dateRange.since(now);
    return appointments.where((a) {
      if (since != null && a.startAt.isBefore(since)) return false;
      if (doctorId != null && a.doctorId != doctorId) return false;
      if (specialtyName != null && a.specialtyName != specialtyName) return false;
      return true;
    }).toList();
  }
}

@immutable
class HistoryDoctorOption {
  const HistoryDoctorOption({required this.id, required this.name});

  final String id;
  final String name;
}

/// Doctors and specialties that appear in the loaded history, sorted by name.
class HistoryFilterOptions {
  const HistoryFilterOptions({required this.doctors, required this.specialties});

  factory HistoryFilterOptions.from(List<Appointment> appointments) {
    final doctors = <String, String>{};
    final specialties = <String>{};
    for (final a in appointments) {
      if (a.doctorId.isNotEmpty) doctors.putIfAbsent(a.doctorId, () => a.doctorName);
      if (a.specialtyName.isNotEmpty) specialties.add(a.specialtyName);
    }
    return HistoryFilterOptions(
      doctors: [
        for (final entry in doctors.entries) HistoryDoctorOption(id: entry.key, name: entry.value),
      ]..sort((a, b) => _compareNames(a.name, b.name)),
      specialties: specialties.toList()..sort(_compareNames),
    );
  }

  final List<HistoryDoctorOption> doctors;
  final List<String> specialties;
}

int _compareNames(String a, String b) => a.toLowerCase().compareTo(b.toLowerCase());

/// Filter buttons above the history list. Each one opens a bottom sheet.
/// "Limpiar filtros" appears while a filter is active.
class HistoryFilterBar extends StatelessWidget {
  const HistoryFilterBar({
    super.key,
    required this.filters,
    required this.options,
    required this.onChanged,
  });

  final HistoryFilters filters;
  final HistoryFilterOptions options;
  final ValueChanged<HistoryFilters> onChanged;

  Future<void> _pickDateRange(BuildContext context) async {
    final picked = await _showOptionsSheet<HistoryDateRange>(
      context: context,
      title: 'Filtrar por fecha',
      options: [for (final range in HistoryDateRange.values) (range, range.label)],
      selected: filters.dateRange,
    );
    if (picked != null) onChanged(filters.withDateRange(picked.$1));
  }

  Future<void> _pickDoctor(BuildContext context) async {
    final picked = await _showOptionsSheet<HistoryDoctorOption?>(
      context: context,
      title: 'Filtrar por médico',
      options: [
        (null, 'Todos los médicos'),
        for (final doctor in options.doctors) (doctor, doctor.name),
      ],
      selected: options.doctors.where((d) => d.id == filters.doctorId).firstOrNull,
    );
    if (picked != null) onChanged(filters.withDoctor(picked.$1));
  }

  Future<void> _pickSpecialty(BuildContext context) async {
    final picked = await _showOptionsSheet<String?>(
      context: context,
      title: 'Filtrar por especialidad',
      options: [
        (null, 'Todas las especialidades'),
        for (final specialty in options.specialties) (specialty, specialty),
      ],
      selected: filters.specialtyName,
    );
    if (picked != null) onChanged(filters.withSpecialty(picked.$1));
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppButton(
          label: filters.dateRange == HistoryDateRange.all ? 'Fecha' : filters.dateRange.label,
          variant: AppButtonVariant.secondary,
          expand: false,
          onPressed: () => _pickDateRange(context),
        ),
        AppButton(
          label: filters.doctorName ?? 'Médico',
          variant: AppButtonVariant.secondary,
          expand: false,
          onPressed: () => _pickDoctor(context),
        ),
        AppButton(
          label: filters.specialtyName ?? 'Especialidad',
          variant: AppButtonVariant.secondary,
          expand: false,
          onPressed: () => _pickSpecialty(context),
        ),
        if (filters.isActive)
          AppButton(
            label: 'Limpiar filtros',
            variant: AppButtonVariant.text,
            expand: false,
            onPressed: () => onChanged(const HistoryFilters()),
          ),
      ],
    );
  }
}

/// Shows a list of options and returns the chosen one wrapped in a record,
/// or null if the sheet was closed without choosing (the value itself can be
/// null, meaning "all").
Future<(T,)?> _showOptionsSheet<T>({
  required BuildContext context,
  required String title,
  required List<(T, String)> options,
  required T selected,
}) {
  return showModalBottomSheet<(T,)>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    elevation: _sheetElevation,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    ),
    builder: (context) => _OptionsSheet<T>(title: title, options: options, selected: selected),
  );
}

class _OptionsSheet<T> extends StatelessWidget {
  const _OptionsSheet({
    required this.title,
    required this.options,
    required this.selected,
  });

  final String title;
  final List<(T, String)> options;
  final T selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Semantics(
            header: true,
            child: Text(title, style: textTheme.titleLarge),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            children: [
              for (final (value, label) in options)
                ListTile(
                  title: Text(label, style: textTheme.bodyLarge),
                  selected: value == selected,
                  selectedColor: AppColors.primary,
                  trailing: value == selected
                      ? const Icon(Icons.check_rounded, color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.of(context).pop((value,)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
