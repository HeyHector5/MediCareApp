import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';

import '../providers/patients_providers.dart';

/// "1 consulta" / "3 consultas".
String consultationsLabel(int count) => count == 1 ? '1 consulta' : '$count consultas';

/// One patient in the doctor's list: avatar, name, last appointment and
/// number of completed consultations. The whole card is tappable.
class PatientCard extends StatelessWidget {
  const PatientCard({super.key, required this.patient, this.onTap});

  final PatientSummary patient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final secondary = textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          AppAvatar(name: patient.patientName),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(patient.patientName, style: textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Última cita: ${formatShortDate(patient.lastAppointmentAt)}',
                  style: secondary,
                ),
                Text(consultationsLabel(patient.completedCount), style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
