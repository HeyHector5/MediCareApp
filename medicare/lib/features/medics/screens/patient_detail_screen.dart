import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/chat/open_chat.dart';
import 'package:medicare/features/doctor_agenda/providers/doctor_agenda_providers.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import '../providers/patients_providers.dart';
import '../widgets/patient_appointment_card.dart';

// Profile avatar (branding.md, section 7).
const double _avatarSize = 96;

/// Age in whole years on [now].
int ageOn(DateTime birthDate, DateTime now) {
  var age = now.year - birthDate.year;
  final hadBirthday = now.month > birthDate.month ||
      (now.month == birthDate.month && now.day >= birthDate.day);
  if (!hadBirthday) age--;
  return age;
}

/// Patient detail, doctor view: profile, contact, next appointment and the
/// rest of their appointments with this doctor.
/// Route: AppRoutes.patientDetail, argument: patientId.
class PatientDetailScreen extends ConsumerWidget {
  const PatientDetailScreen({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patientAsync = ref.watch(agendaPatientProvider(patientId));
    final appointmentsAsync = ref.watch(patientAppointmentsProvider(patientId));

    final Widget body;
    if (patientId.isEmpty) {
      body = const _NotFound();
    } else if (patientAsync.hasError || appointmentsAsync.hasError) {
      body = ErrorState(
        onRetry: () {
          ref.invalidate(agendaPatientProvider(patientId));
          ref.invalidate(doctorAppointmentsProvider);
        },
      );
    } else if (!patientAsync.hasValue || !appointmentsAsync.hasValue) {
      body = const LoadingView();
    } else {
      final patient = patientAsync.value;
      final appointments = appointmentsAsync.value ?? const <Appointment>[];
      body = patient == null && appointments.isEmpty
          ? const _NotFound()
          : _Content(patient: patient, appointments: appointments);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Paciente')),
      body: SafeArea(child: body),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return const EmptyState(
      icon: Icons.group_rounded,
      title: 'No encontramos a este paciente',
      message: 'Vuelve a tu lista de pacientes e inténtalo de nuevo.',
    );
  }
}

class _Content extends ConsumerWidget {
  const _Content({required this.patient, required this.appointments});

  /// Null if users/{patientId} doesn't exist: the name comes from the
  /// appointments then.
  final AppUser? patient;

  /// Most recent first.
  final List<Appointment> appointments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final now = DateTime.now();
    final name = patient?.name ?? appointments.first.patientName;
    final birthDate = patient?.birthDate;

    // The soonest scheduled appointment that hasn't started yet.
    final upcoming = appointments.where((a) => a.isScheduled && a.startAt.isAfter(now));
    final next = upcoming.isEmpty ? null : upcoming.last;
    final history = [
      for (final appointment in appointments)
        if (appointment.id != next?.id) appointment,
    ];

    void openAppointment(Appointment appointment) => Navigator.pushNamed(
          context,
          AppRoutes.doctorAppointmentDetail,
          arguments: appointment.id,
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        Row(
          children: [
            AppAvatar(name: name, size: _avatarSize),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: textTheme.headlineSmall),
                  if (birthDate != null)
                    Text(
                      _ageLabel(ageOn(birthDate, now)),
                      style: textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const _SectionTitle('Contacto'),
        _ContactCard(patient: patient),
        if (appointments.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: 'Enviar mensaje',
            variant: AppButtonVariant.secondary,
            icon: Icons.chat_bubble_rounded,
            onPressed: () {
              final appointment = appointments.first;
              openChatWith(
                context,
                ref,
                patientId: appointment.patientId,
                patientName: appointment.patientName,
                doctorId: appointment.doctorId,
                doctorName: appointment.doctorName,
              );
            },
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        const _SectionTitle('Próxima cita'),
        if (next == null)
          const _Hint('No tiene citas próximas contigo.')
        else
          PatientAppointmentCard(appointment: next, onTap: () => openAppointment(next)),
        const SizedBox(height: AppSpacing.lg),
        const _SectionTitle('Historial'),
        if (history.isEmpty)
          const _Hint('Aún no hay otras citas con este paciente.')
        else
          for (final appointment in history) ...[
            if (appointment != history.first) const SizedBox(height: AppSpacing.md),
            PatientAppointmentCard(
              appointment: appointment,
              onTap: () => openAppointment(appointment),
            ),
          ],
      ],
    );
  }

  static String _ageLabel(int age) => age == 1 ? '1 año' : '$age años';
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.patient});

  final AppUser? patient;

  @override
  Widget build(BuildContext context) {
    final phone = patient?.phone.trim() ?? '';
    final email = patient?.email.trim() ?? '';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ContactRow(label: 'Teléfono', value: phone.isEmpty ? null : phone),
          const SizedBox(height: AppSpacing.sm),
          _ContactRow(label: 'Correo', value: email.isEmpty ? null : email),
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.label, required this.value});

  final String label;

  /// Null shows "No registrado".
  final String? value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.bodySmall),
        Text(
          value ?? 'No registrado',
          style: value == null
              ? textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary)
              : textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
    );
  }
}
