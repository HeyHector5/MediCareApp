// Formatos de fecha y hora de la app (branding.md, sección 8).
// Úsalos siempre para mostrar fechas y horas. No escribas formatos propios.
//
//   formatLongDate(cita.startAt)    -> "lunes, 9 de noviembre de 2026"
//   formatShortDate(cita.startAt)   -> "lun, 9 nov"
//   formatTime(cita.startAt)        -> "10:30 a. m."
//   formatDateTime(cita.startAt)    -> "lun, 9 nov · 10:30 a. m."
//   formatTimeString('14:30')       -> "2:30 p. m."
//   formatNumericDate(nacimiento)   -> "12/04/1998"
//   formatRelativeDay(fecha, ahora) -> "Hoy", "Ayer" o la fecha larga

const _weekdaysShort = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _weekdaysLong = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];
const _monthsShort = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sept',
  'oct',
  'nov',
  'dic',
];
const _monthsLong = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// "lunes, 9 de noviembre de 2026"
String formatLongDate(DateTime date) =>
    '${_weekdaysLong[date.weekday - 1]}, ${date.day} de '
    '${_monthsLong[date.month - 1]} de ${date.year}';

/// "lun, 9 nov"
String formatShortDate(DateTime date) =>
    '${_weekdaysShort[date.weekday - 1]}, ${date.day} ${_monthsShort[date.month - 1]}';

/// "10:30 a. m."
String formatTime(DateTime date) => _formatHourMinute(date.hour, date.minute);

/// "lun, 9 nov · 10:30 a. m."
String formatDateTime(DateTime date) => '${formatShortDate(date)} · ${formatTime(date)}';

/// Hora guardada como texto "HH:mm" (por ejemplo, en availability o bookedSlots).
/// "14:30" -> "2:30 p. m."
String formatTimeString(String hhmm) {
  final parts = hhmm.split(':');
  final hour = int.tryParse(parts.first) ?? 0;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return _formatHourMinute(hour, minute);
}

/// "12/04/1998"
String formatNumericDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final month = date.month.toString().padLeft(2, '0');
  return '$day/$month/${date.year}';
}

/// Días entre [date] y [now], sin contar la hora: 0 = hoy, 1 = ayer, -1 = mañana.
int daysAgo(DateTime date, DateTime now) {
  // En UTC para que un cambio de horario no haga que un día dure 23 horas.
  final today = DateTime.utc(now.year, now.month, now.day);
  final day = DateTime.utc(date.year, date.month, date.day);
  return today.difference(day).inDays;
}

/// "Hoy", "Ayer" o la fecha larga. Para separadores de días (chat, notificaciones).
String formatRelativeDay(DateTime date, DateTime now) => switch (daysAgo(date, now)) {
      0 => 'Hoy',
      1 => 'Ayer',
      _ => formatLongDate(date),
    };

String _formatHourMinute(int hour, int minute) {
  final hour12 = hour % 12 == 0 ? 12 : hour % 12;
  final period = hour < 12 ? 'a. m.' : 'p. m.';
  return '$hour12:${minute.toString().padLeft(2, '0')} $period';
}
