import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/medics_providers.dart';

// Avatar size for doctor cards (branding.md, section 7).
const double _avatarSize = 56;

/// Lowercase and remove accents so "maria" finds "María".
String _normalize(String text) {
  const from = 'áéíóúüñ';
  const to = 'aeiouun';
  var result = text.toLowerCase();
  for (var i = 0; i < from.length; i++) {
    result = result.replaceAll(from[i], to[i]);
  }
  return result;
}

/// List of doctors with a search box. If [specialtyId] is null, shows all.
class DoctorsScreen extends ConsumerStatefulWidget {
  const DoctorsScreen({super.key, this.specialtyId});

  final String? specialtyId;

  @override
  ConsumerState<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends ConsumerState<DoctorsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final doctors = ref.watch(doctorsProvider(widget.specialtyId));

    return Scaffold(
      appBar: AppBar(title: const Text('Médicos')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: AppTextField(
                label: 'Buscar por nombre',
                hint: 'Por ejemplo, María Pérez',
                prefixIcon: Icons.search_rounded,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            Expanded(
              child: doctors.when(
                loading: () => const LoadingView(),
                error: (_, _) => ErrorState(
                  onRetry: () =>
                      ref.invalidate(doctorsProvider(widget.specialtyId)),
                ),
                data: (items) {
                  final query = _normalize(_query.trim());
                  final visible = query.isEmpty
                      ? items
                      : items
                            .where((d) => _normalize(d.name).contains(query))
                            .toList();

                  if (visible.isEmpty) {
                    return EmptyState(
                      icon: Icons.search_rounded,
                      title: items.isEmpty
                          ? 'No hay médicos en esta especialidad'
                          : 'No encontramos médicos',
                      message: items.isEmpty
                          ? 'Prueba con otra especialidad.'
                          : 'Revisa el nombre e inténtalo de nuevo.',
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) =>
                        _DoctorCard(doctor: visible[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.doctor});

  final Doctor doctor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final years = doctor.yearsOfExperience;

    return AppCard(
      onTap: () => Navigator.pushNamed(
        context,
        AppRoutes.doctorDetail,
        arguments: doctor.id,
      ),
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
    );
  }
}
