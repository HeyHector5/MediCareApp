import '../../../models/models.dart';

/// Servidor público de Jitsi Meet.
const _jitsiServer = 'https://meet.jit.si';

/// Nombre de la sala de una cita (data-model.md: `medicare-<appointmentId>`).
/// Si la cita ya trae `videoRoom` guardado, se usa ese. Si no, se arma con el ID:
/// así el paciente y el médico siempre caen en la MISMA sala sin guardar nada extra.
String videoRoomFor(Appointment appointment) {
  final saved = appointment.videoRoom;
  if (saved != null && saved.isNotEmpty) return saved;
  return 'medicare-${appointment.id}';
}

/// Enlace completo para entrar a la sala.
/// Lo que va después de "#" son opciones de Jitsi: aquí ponemos el nombre que
/// verán los demás en la llamada, para que no tenga que escribirlo.
Uri jitsiUri({required String room, required String displayName}) {
  final name = Uri.encodeComponent('"$displayName"');
  return Uri.parse('$_jitsiServer/$room#userInfo.displayName=$name');
}
