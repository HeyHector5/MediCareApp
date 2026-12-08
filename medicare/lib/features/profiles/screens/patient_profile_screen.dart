import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

import '../providers/profile_providers.dart';
import '../widgets/profile_actions.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_save_mixin.dart';

final _phonePattern = RegExp(r'^\d{3}-\d{3}-\d{4}$');

class PatientProfileScreen extends ConsumerStatefulWidget {
  const PatientProfileScreen({super.key});

  @override
  ConsumerState<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends ConsumerState<PatientProfileScreen>
    with ProfileSaveMixin {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _birthDateController = TextEditingController();

  String? _loadedUserId;
  DateTime? _birthDate;

  @override
  void initState() {
    super.initState();
    // Fill the form once per user so live updates don't overwrite unsaved edits.
    ref.listenManual(currentUserProvider, (_, next) {
      final user = next.value;
      if (user != null && user.id != _loadedUserId) _fillForm(user);
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _birthDateController.dispose();
    super.dispose();
  }

  void _fillForm(AppUser user) {
    _loadedUserId = user.id;
    _nameController.text = user.name;
    _phoneController.text = user.phone;
    _setBirthDate(user.birthDate);
  }

  void _setBirthDate(DateTime? date) {
    _birthDate = date;
    _birthDateController.text = date == null ? '' : _formatDate(date);
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 30),
      firstDate: DateTime(1900),
      lastDate: now,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'Elige tu fecha de nacimiento',
      cancelText: 'Volver',
      confirmText: 'Elegir fecha',
    );
    if (picked != null) setState(() => _setBirthDate(picked));
  }

  Future<void> _save(AppUser user) async {
    if (!_formKey.currentState!.validate()) return;

    await saveProfile(
      () => ref.read(profileRepositoryProvider).updateProfile(
            user.copyWith(
              name: _nameController.text.trim(),
              phone: _phoneController.text.trim(),
              birthDate: _birthDate,
            ),
          ),
    );
  }

  void _retry() => ref.invalidate(currentUserProvider);

  @override
  Widget build(BuildContext context) {
    final userAsync = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi perfil'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: userAsync.when(
          loading: () => const LoadingView(),
          error: (_, _) => ErrorState(onRetry: _retry),
          data: (user) => user == null
              ? ErrorState(
                  title: 'No encontramos tu perfil',
                  message: 'Inicia sesión de nuevo para ver tus datos.',
                  onRetry: _retry,
                )
              : _buildForm(user),
        ),
      ),
    );
  }

  Widget _buildForm(AppUser user) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProfileHeader(name: user.name, details: [user.email]),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Nombre completo',
              controller: _nameController,
              enabled: !saving,
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.next,
              validator: _validateName,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Teléfono',
              controller: _phoneController,
              hint: '809-555-1234',
              enabled: !saving,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              validator: _validatePhone,
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              label: 'Fecha de nacimiento',
              controller: _birthDateController,
              hint: 'dd/mm/aaaa',
              prefixIcon: Icons.calendar_month_rounded,
              enabled: !saving,
              readOnly: true,
              onTap: _pickBirthDate,
            ),
            const SizedBox(height: AppSpacing.xl),
            ProfileActions(saving: saving, onSave: () => _save(user)),
          ],
        ),
      ),
    );
  }
}

String? _validateName(String? value) {
  if (value == null || value.trim().isEmpty) return 'Escribe tu nombre completo.';
  return null;
}

String? _validatePhone(String? value) {
  if (value == null || !_phonePattern.hasMatch(value.trim())) {
    return 'Escribe tu teléfono con el formato 809-555-1234.';
  }
  return null;
}

// Temporary until lib/core/utils/formatters.dart exists.
String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}
