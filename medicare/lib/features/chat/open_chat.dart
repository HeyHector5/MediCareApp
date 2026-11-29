import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_routes.dart';

import 'providers/chat_providers.dart';

/// Opens the patient-doctor chat from any screen (doctor detail, appointment
/// detail...). It works the same for the patient and for the doctor.
///
/// It does NOT create anything in Firestore: if the two of them have never
/// talked, the chat opens empty and the first message creates the
/// conversation. Use the names exactly as they are stored (the doctor's name
/// with "Dr."/"Dra.", as in `doctors.name` or `appointment.doctorName`).
///
/// Only show the button between a patient and a doctor who have or had an
/// appointment together; the security rules don't check that.
///
/// Example, from an appointment detail screen (ConsumerWidget):
///
///   AppButton(
///     label: 'Enviar mensaje',
///     variant: AppButtonVariant.secondary,
///     icon: Icons.chat_bubble_rounded,
///     onPressed: () => openChatWith(
///       context,
///       ref,
///       patientId: appointment.patientId,
///       patientName: appointment.patientName,
///       doctorId: appointment.doctorId,
///       doctorName: appointment.doctorName,
///     ),
///   )
Future<void> openChatWith(
  BuildContext context,
  WidgetRef ref, {
  required String patientId,
  required String patientName,
  required String doctorId,
  required String doctorName,
}) {
  final conversationId = ref.read(chatRepositoryProvider).openConversation(
        patientId: patientId,
        patientName: patientName,
        doctorId: doctorId,
        doctorName: doctorName,
      );

  // The chat route accepts a Conversation as its argument so it can show the
  // header and create the conversation even before it exists.
  return Navigator.pushNamed(
    context,
    AppRoutes.chat,
    arguments: Conversation(
      id: conversationId,
      patientId: patientId,
      patientName: patientName,
      doctorId: doctorId,
      doctorName: doctorName,
    ),
  );
}
