import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/doctor_agenda/providers/doctor_agenda_providers.dart';
import 'package:medicare/models/models.dart';

/// Formulario que llena el médico al terminar la cita. Guarda el campo
/// `consultation` (diagnosis, notes, recommendations, recordedAt) y pasa
/// `status` a "completed".
/// Ruta: AppRoutes.recordConsultation, argumento: appointmentId.
class RecordConsultationScreen extends ConsumerStatefulWidget {
  const RecordConsultationScreen({super.key, required this.appointmentId});

  final String appointmentId;

  @override
  ConsumerState<RecordConsultationScreen> createState() =>
      _RecordConsultationScreenState();
}

class _RecordConsultationScreenState
    extends ConsumerState<RecordConsultationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _diagnosisController = TextEditingController();
  final _notesController = TextEditingController();
  final _recommendationsController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _diagnosisController.dispose();
    _notesController.dispose();
    _recommendationsController.dispose();
    super.dispose();
  }

  String? _validateDiagnosis(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Escribe el diagnóstico.';
    }
    return null;
  }

  /// "Tomar agua\n\n Reposo " → ["Tomar agua", "Reposo"]
  List<String> _recommendationsList() => _recommendationsController.text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList();

  Future<void> _save() async {
    if (widget.appointmentId.isEmpty) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await saveConsultation(
        firestore: ref.read(firestoreProvider),
        appointmentId: widget.appointmentId,
        consultation: Consultation(
          diagnosis: _diagnosisController.text.trim(),
          notes: _notesController.text.trim(),
          recommendations: _recommendationsList(),
        ),
      );
      if (!mounted) return;
      showAppSnackBar(context, 'La consulta se guardó.');
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'No pudimos guardar la consulta. Revisa tu internet e inténtalo de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final appointment = ref
        .watch(doctorAppointmentProvider(widget.appointmentId))
        .value;

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar consulta')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (appointment != null) ...[
                  Text(appointment.patientName, style: textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.lg),
                ],
                AppTextField(
                  label: 'Diagnóstico',
                  controller: _diagnosisController,
                  validator: _validateDiagnosis,
                  maxLines: 2,
                  textInputAction: TextInputAction.newline,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Notas (opcional)',
                  controller: _notesController,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Recomendaciones (opcional)',
                  helperText: 'Escribe una por línea.',
                  controller: _recommendationsController,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                ),
                const SizedBox(height: AppSpacing.xl),
                AppButton(
                  label: 'Guardar consulta',
                  isLoading: _isSaving,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
