import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

/// Pide al médico que confirme la cancelación. Devuelve true si confirma.
Future<bool> confirmDoctorCancelAppointment(
  BuildContext context,
  Appointment appointment,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => DoctorCancelAppointmentDialog(appointment: appointment),
  );
  return confirmed ?? false;
}

/// Diálogo de confirmación del médico (branding.md, sección 6): pregunta como
/// título, una línea de explicación, "Volver" a la izquierda y la acción
/// destructiva a la derecha. Devuelve `true` al confirmar.
/// Es distinto de CancelAppointmentDialog porque ese texto le habla al paciente.
class DoctorCancelAppointmentDialog extends StatelessWidget {
  const DoctorCancelAppointmentDialog({super.key, required this.appointment});

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final date = formatShortDate(appointment.startAt);
    final time = formatTime(appointment.startAt);

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: const Text('¿Cancelar esta cita?'),
      content: Text(
        'La cita con ${appointment.patientName} el $date a las $time se '
        'cancelará y se le avisará al paciente.',
      ),
      actions: [
        AppButton(
          label: 'Volver',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: 'Cancelar cita',
          variant: AppButtonVariant.destructive,
          expand: false,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
