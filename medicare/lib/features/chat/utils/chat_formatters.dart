// Temporary until lib/core/utils/formatters.dart exists (branding.md section 8).
// When it does, replace these with its functions and delete this file.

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

/// "10:30 a. m."
String formatChatTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'a. m.' : 'p. m.';
  return '$hour:$minute $period';
}

/// "lun, 9 nov"
String formatChatShortDate(DateTime date) =>
    '${_weekdaysShort[date.weekday - 1]}, ${date.day} ${_monthsShort[date.month - 1]}';

/// "lunes, 9 de noviembre de 2026"
String formatChatLongDate(DateTime date) =>
    '${_weekdaysLong[date.weekday - 1]}, ${date.day} de ${_monthsLong[date.month - 1]} '
    'de ${date.year}';

/// Days between [date] and [now], ignoring the time: 0 = today, 1 = yesterday.
int daysAgo(DateTime date, DateTime now) {
  // UTC so a daylight-saving change doesn't make a day last 23 hours.
  final today = DateTime.utc(now.year, now.month, now.day);
  final day = DateTime.utc(date.year, date.month, date.day);
  return today.difference(day).inDays;
}

/// Separator between days in the chat: "Hoy", "Ayer" or the long date.
String formatChatDayLabel(DateTime date, DateTime now) {
  return switch (daysAgo(date, now)) {
    0 => 'Hoy',
    1 => 'Ayer',
    _ => formatChatLongDate(date),
  };
}

/// Time in the conversation list: the hour today, "Ayer", or the short date.
String formatConversationTime(DateTime date, DateTime now) {
  return switch (daysAgo(date, now)) {
    0 => formatChatTime(date),
    1 => 'Ayer',
    _ => formatChatShortDate(date),
  };
}
