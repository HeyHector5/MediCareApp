import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/medics_providers.dart';
import '../providers/patients_providers.dart';
import '../widgets/patient_card.dart';

/// "Pacientes" tab of the doctor's bottom menu: everyone who has booked with
/// them, with a search box. Lives inside DoctorShell (no back arrow).
class PatientsScreen extends ConsumerStatefulWidget {
  const PatientsScreen({super.key});

  @override
  ConsumerState<PatientsScreen> createState() => _PatientsScreenState();
}

class _PatientsScreenState extends ConsumerState<PatientsScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final patientsAsync = ref.watch(doctorPatientsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pacientes'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: patientsAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(
            onRetry: () => ref.invalidate(doctorAppointmentsProvider),
          ),
          data: (patients) {
            if (patients.isEmpty) {
              return const EmptyState(
                icon: Icons.group_rounded,
                title: 'Aún no tienes pacientes',
                message: 'Aquí verás a los pacientes que reserven una cita contigo.',
              );
            }
            return _buildList(patients);
          },
        ),
      ),
    );
  }

  Widget _buildList(List<PatientSummary> patients) {
    final query = normalizeForSearch(_query.trim());
    final visible = query.isEmpty
        ? patients
        : patients
            .where((p) => normalizeForSearch(p.patientName).contains(query))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0),
          child: AppTextField(
            label: 'Buscar por nombre',
            hint: 'Por ejemplo, Laura Méndez',
            prefixIcon: Icons.search_rounded,
            textInputAction: TextInputAction.search,
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? const EmptyState(
                  icon: Icons.search_rounded,
                  title: 'No encontramos pacientes',
                  message: 'Prueba con otro nombre.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final patient = visible[index];
                    return PatientCard(
                      patient: patient,
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.patientDetail,
                        arguments: patient.patientId,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
