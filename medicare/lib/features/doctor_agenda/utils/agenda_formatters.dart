// Temporal hasta que exista lib/core/utils/formatters.dart (branding.md, sección 8).
// Cuando ELVIS lo cree, cambiar estas funciones por las suyas y borrar este archivo.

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
String formatAgendaTime(DateTime date) {
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'a. m.' : 'p. m.';
  return '$hour:$minute $period';
}

/// "lun, 9 nov"
String formatAgendaShortDate(DateTime date) =>
    '${_weekdaysShort[date.weekday - 1]}, ${date.day} ${_monthsShort[date.month - 1]}';

/// "lunes, 9 de noviembre de 2026"
String formatAgendaLongDate(DateTime date) =>
    '${_weekdaysLong[date.weekday - 1]}, ${date.day} de '
    '${_monthsLong[date.month - 1]} de ${date.year}';

/// La fecha a las 00:00 (quita la hora).
DateTime startOfDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// El lunes de la semana de [date], a las 00:00.
DateTime startOfWeek(DateTime date) =>
    startOfDay(date).subtract(Duration(days: date.weekday - 1));

/// true si las dos fechas caen el mismo día (sin mirar la hora).
bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
