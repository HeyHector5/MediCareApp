import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/utils/formatters.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

/// Asks the patient to confirm the cancellation. Returns true if they confirm.
Future<bool> confirmCancelAppointment(BuildContext context, Appointment appointment) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => CancelAppointmentDialog(appointment: appointment),
  );
  return confirmed ?? false;
}

/// Confirmation dialog (branding.md, section 6): question as the title, one
/// line of explanation, "Volver" on the left and the destructive action on
/// the right. Pops `true` when the user confirms.
class CancelAppointmentDialog extends StatelessWidget {
  const CancelAppointmentDialog({super.key, required this.appointment});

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
      title: const Text('¿Seguro que quieres cancelar esta cita?'),
      content: Text(
        'Tu cita con ${appointment.doctorName} el $date a las $time se cancelará '
        'y el horario quedará libre.',
      ),
      actions: [
        AppButton(
          label: 'Volver',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: 'Sí, cancelar cita',
          variant: AppButtonVariant.destructive,
          expand: false,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
