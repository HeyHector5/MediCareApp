// Temporary until lib/core/utils/formatters.dart exists (branding.md section 8).
// When it does, replace this import with formatters.dart and delete this file.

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
String formatTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'a. m.' : 'p. m.';
  return '$hour:$minute $period';
}

/// "lun, 9 nov"
String formatShortDate(DateTime date) =>
    '${_weekdaysShort[date.weekday - 1]}, ${date.day} ${_monthsShort[date.month - 1]}';

/// "lunes, 9 de noviembre de 2026"
String formatLongDate(DateTime date) =>
    '${_weekdaysLong[date.weekday - 1]}, ${date.day} de ${_monthsLong[date.month - 1]} '
    'de ${date.year}';

/// "Octubre 2026" (month section header).
String formatMonthYear(DateTime date) {
  final month = _monthsLong[date.month - 1];
  return '${month[0].toUpperCase()}${month.substring(1)} ${date.year}';
}
