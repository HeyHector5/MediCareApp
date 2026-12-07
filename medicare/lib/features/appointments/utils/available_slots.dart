import 'package:medicare/models/models.dart';

// Pure functions to compute a doctor's free slots from `doctors.availability`
// (docs/data-model.md). Free slots are never stored: they are calculated here
// and the booked ones come from `bookedSlots` (bookedTimesProvider).
//
// All dates are local time. Times are "HH:mm" strings in 24 h, the same format
// used by `availability` and `bookedSlots` (BookedSlot.formatTime).
//
// Typical use in a booking screen:
//
//   final days = nextAvailableDays(doctor.availability, DateTime.now(), 14);
//   final booked = ref.watch(bookedTimesProvider(
//     (doctorId: doctor.id, date: BookedSlot.formatDate(day)),
//   )).value ?? const <String>{};
//   final times = availableSlots(doctor.availability, day, booked, DateTime.now());
//   final startAt = slotStartAt(day, times.first); // pass to bookAppointment

/// Whether the doctor works on [day]: its weekday is in `availability.days`
/// and its date is not in `availability.blockedDates`. The time of [day] is
/// ignored.
bool isAvailableDay(Availability availability, DateTime day) {
  if (!availability.days.contains(day.weekday)) return false;
  return !availability.blockedDates.contains(BookedSlot.formatDate(day));
}

/// Free slots ("HH:mm") of [day], in ascending order.
///
/// - Empty if the doctor does not work that day or the date is blocked
///   (see [isAvailableDay]), or if `startTime`/`endTime` are malformed.
/// - Slots go from `startTime` every `slotMinutes`; the last one must end at
///   or before `endTime` (08:00–16:00 every 30 min → "08:00" … "15:30").
/// - Removes the times in [bookedTimes] (from `bookedTimesProvider`).
/// - Removes the slots that start at or before [now], so for today only the
///   remaining hours are returned (and a past day returns nothing).
///
/// [now] is a parameter, not `DateTime.now()`, so the function stays pure
/// and testable.
List<String> availableSlots(
  Availability availability,
  DateTime day,
  Set<String> bookedTimes,
  DateTime now,
) {
  if (!isAvailableDay(availability, day)) return const [];

  final start = _minutesOf(availability.startTime);
  final end = _minutesOf(availability.endTime);
  final step = availability.slotMinutes;
  if (start == null || end == null || step <= 0) return const [];

  final slots = <String>[];
  for (var minutes = start; minutes + step <= end; minutes += step) {
    final startAt = DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
    final time = BookedSlot.formatTime(startAt);
    if (bookedTimes.contains(time)) continue;
    if (!startAt.isAfter(now)) continue;
    slots.add(time);
  }
  return slots;
}

/// The next [count] days, starting with [from] itself, on which the doctor
/// works and that are not blocked (see [isAvailableDay]). Each day is returned
/// at 00:00 local time.
///
/// It only looks at the schedule, not at booked slots: a returned day may be
/// fully booked, or (for today) have no hours left. Use [availableSlots] for
/// that.
///
/// Returns an empty list if [count] <= 0 or `availability.days` has no valid
/// weekday (1–7).
List<DateTime> nextAvailableDays(Availability availability, DateTime from, int count) {
  if (count <= 0) return const [];
  if (!availability.days.any((d) => d >= DateTime.monday && d <= DateTime.sunday)) {
    return const [];
  }

  final days = <DateTime>[];
  // Ends because there is a working weekday and blockedDates is finite.
  for (var offset = 0; days.length < count; offset++) {
    // Built with the day number (not by adding 24 h) to be safe with DST.
    final day = DateTime(from.year, from.month, from.day + offset);
    if (isAvailableDay(availability, day)) days.add(day);
  }
  return days;
}

/// Local [DateTime] of a slot: the date of [day] at [time] ("HH:mm").
/// This is the `startAt` to pass to `bookAppointment` or
/// `rescheduleAppointment`.
///
/// Throws [FormatException] if [time] is not "HH:mm".
DateTime slotStartAt(DateTime day, String time) {
  final minutes = _minutesOf(time);
  if (minutes == null) throw FormatException('Invalid time, expected HH:mm', time);
  return DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
}

/// "HH:mm" → minutes since midnight, or null if malformed.
int? _minutesOf(String hhmm) {
  final parts = hhmm.split(':');
  if (parts.length != 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  if (hour < 0 || hour > 24 || minute < 0 || minute > 59) return null;
  if (hour == 24 && minute != 0) return null;
  return hour * 60 + minute;
}
