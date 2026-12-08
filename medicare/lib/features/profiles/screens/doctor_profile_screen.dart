import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/profile_providers.dart';
import '../widgets/profile_actions.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_save_mixin.dart';

const _maxYearsOfExperience = 60;
const _descriptionLines = 5;

class DoctorProfileScreen extends ConsumerStatefulWidget {
  const DoctorProfileScreen({super.key});

  @override
  ConsumerState<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends ConsumerState<DoctorProfileScreen>
    with ProfileSaveMixin {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _yearsController = TextEditingController();

  String? _loadedDoctorId;

  @override
  void initState() {
    super.initState();
    // Fill the form once per doctor so live updates don't overwrite unsaved edits.
    ref.listenManual(currentDoctorProvider, (_, next) {
      final doctor = next.value;
      if (doctor != null && doctor.id != _loadedDoctorId) _fillForm(doctor);
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _yearsController.dispose();
    super.dispose();
  }

  void _fillForm(Doctor doctor) {
    _loadedDoctorId = doctor.id;
    _descriptionController.text = doctor.description;
    _yearsController.text = doctor.yearsOfExperience.toString();
  }

  Future<void> _save(Doctor doctor) async {
    if (!_formKey.currentState!.validate()) return;

    await saveProfile(
      () => ref.read(profileRepositoryProvider).updateDoctorProfile(
            doctor.copyWith(
              description: _descriptionController.text.trim(),
              yearsOfExperience: int.parse(_yearsController.text.trim()),
            ),
          ),
    );
  }

  void _retry() {
    ref.invalidate(currentUserProvider);
    ref.invalidate(currentDoctorProvider);
  }

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);
    final doctorAsync = ref.watch(currentDoctorProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi perfil'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(child: _buildBody(userAsync, doctorAsync)),
    );
  }

  Widget _buildBody(AsyncValue<AppUser?> userAsync, AsyncValue<Doctor?> doctorAsync) {
    return userAsync.when(
      loading: () => const LoadingView(),
      error: (_, _) => ErrorState(onRetry: _retry),
      data: (user) {
        if (user == null) {
          return ErrorState(
            title: 'No encontramos tu perfil',
            message: 'Inicia sesión de nuevo para ver tus datos.',
            onRetry: _retry,
          );
        }
        return doctorAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(onRetry: _retry),
          data: (doctor) => doctor == null
              ? ErrorState(
                  title: 'No encontramos tu ficha de médico',
                  message: 'Pide al equipo de MediCare que active tu ficha profesional.',
                  onRetry: _retry,
                )
              : _buildForm(user, doctor),
        );
      },
    );
  }

  Widget _buildForm(AppUser user, Doctor doctor) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileHeader(
              name: doctor.name,
              details: [doctor.specialtyName, user.email],
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Descripción',
              controller: _descriptionController,
              helperText: 'Los pacientes ven este texto en tu perfil.',
              enabled: !saving,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              maxLines: _descriptionLines,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Años de experiencia',
              controller: _yearsController,
              hint: '12',
              enabled: !saving,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              validator: _validateYears,
            ),
            const SizedBox(height: AppSpacing.lg),
            AppButton(
              label: 'Mi disponibilidad',
              variant: AppButtonVariant.secondary,
              icon: Icons.schedule_rounded,
              onPressed: saving
                  ? null
                  : () => Navigator.pushNamed(context, AppRoutes.availability),
            ),
            const SizedBox(height: AppSpacing.xl),
            ProfileActions(saving: saving, onSave: () => _save(doctor)),
          ],
        ),
      ),
    );
  }
}

String? _validateYears(String? value) {
  final years = int.tryParse(value?.trim() ?? '');
  if (years == null || years < 0 || years > _maxYearsOfExperience) {
    return 'Escribe un número de años entre 0 y $_maxYearsOfExperience.';
  }
  return null;
}
