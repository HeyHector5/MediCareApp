import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/models/models.dart';

/// Rango de fechas de la agenda: desde [from] (incluido) hasta [to] (excluido).
/// Es un "record": dos rangos con las mismas fechas son iguales, así Riverpod
/// reutiliza la misma consulta en vez de abrir otra.
typedef AgendaRange = ({DateTime from, DateTime to});

/// Citas del médico con sesión iniciada dentro de [AgendaRange], en orden de hora.
///
/// Siempre filtra por doctorId == uid: las reglas de Firestore solo dejan leer
/// las citas donde soy el paciente o el médico. Usa el índice
/// (doctorId, startAt) que ya está en firestore.indexes.json.
final doctorAgendaProvider = StreamProvider.autoDispose
    .family<List<Appointment>, AgendaRange>((ref, range) {
      final uid = ref.watch(currentUidProvider);
      if (uid == null) return Stream.value(const []);
      return ref
          .watch(firestoreProvider)
          .collection(Collections.appointments)
          .where('doctorId', isEqualTo: uid)
          .where(
            'startAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(range.from),
          )
          .where('startAt', isLessThan: Timestamp.fromDate(range.to))
          .orderBy('startAt')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs.map(Appointment.fromFirestore).toList(),
          );
    });

/// Una cita en tiempo real. null si no existe.
final doctorAppointmentProvider = StreamProvider.autoDispose
    .family<Appointment?, String>((ref, appointmentId) {
      if (appointmentId.isEmpty) return Stream.value(null);
      return ref
          .watch(firestoreProvider)
          .collection(Collections.appointments)
          .doc(appointmentId)
          .snapshots()
          .map((doc) => doc.exists ? Appointment.fromFirestore(doc) : null);
    });

/// Perfil del paciente (users/{uid}), para mostrar su teléfono en el detalle.
final agendaPatientProvider = StreamProvider.autoDispose
    .family<AppUser?, String>((ref, patientId) {
      if (patientId.isEmpty) return Stream.value(null);
      return ref
          .watch(firestoreProvider)
          .collection(Collections.users)
          .doc(patientId)
          .snapshots()
          .map((doc) => doc.exists ? AppUser.fromFirestore(doc) : null);
    });

/// Guarda la consulta en la cita y la marca como completada.
Future<void> saveConsultation({
  required FirebaseFirestore firestore,
  required String appointmentId,
  required Consultation consultation,
}) {
  return firestore
      .collection(Collections.appointments)
      .doc(appointmentId)
      .update({
        'consultation': consultation.toMap(),
        'status': AppointmentStatus.completed.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
