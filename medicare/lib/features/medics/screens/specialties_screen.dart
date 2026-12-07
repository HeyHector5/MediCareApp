import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/medics_providers.dart';

// Icon circle size; there is no named size for it in the theme.
const double _iconBoxSize = 48;

/// Material Rounded icon for each `icon` name saved in Firestore.
/// If a specialty uses a name that is not here, add it to this switch.
IconData _specialtyIcon(String name) => switch (name) {
  'favorite_rounded' => Icons.favorite_rounded,
  'child_care_rounded' => Icons.child_care_rounded,
  'face_rounded' => Icons.face_rounded,
  _ => Icons.medical_services_rounded,
};

class SpecialtiesScreen extends ConsumerWidget {
  const SpecialtiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final specialties = ref.watch(specialtiesProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Buscar médico')),
      body: SafeArea(
        child: specialties.when(
          loading: () => const LoadingView(),
          error: (_, _) =>
              ErrorState(onRetry: () => ref.invalidate(specialtiesProvider)),
          data: (items) {
            if (items.isEmpty) {
              return const EmptyState(
                icon: Icons.medical_services_rounded,
                title: 'Aún no hay especialidades',
                message: 'Vuelve a intentarlo en un rato.',
              );
            }
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text('Elige una especialidad', style: textTheme.headlineSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Te mostramos los médicos disponibles.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                for (final specialty in items) ...[
                  _SpecialtyCard(specialty: specialty),
                  const SizedBox(height: AppSpacing.md),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SpecialtyCard extends StatelessWidget {
  const _SpecialtyCard({required this.specialty});

  final Specialty specialty;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.doctors,
        arguments: specialty.id,
      ),
      child: Row(
        children: [
          Container(
            width: _iconBoxSize,
            height: _iconBoxSize,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.primaryLight,
              shape: BoxShape.circle,
            ),
            child: Icon(
              _specialtyIcon(specialty.icon),
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Text(specialty.name, style: textTheme.titleMedium)),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary,
          ),
        ],
      ),
    );
  }
}
