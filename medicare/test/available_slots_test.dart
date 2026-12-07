import 'package:flutter_test/flutter_test.dart';
import 'package:medicare/features/appointments/utils/available_slots.dart';
import 'package:medicare/models/models.dart';

void main() {
  // Monday to Friday, 08:00–16:00, every 30 minutes. 2026-12-24 is blocked.
  const availability = Availability(
    days: [1, 2, 3, 4, 5],
    startTime: '08:00',
    endTime: '16:00',
    slotMinutes: 30,
    blockedDates: ['2026-12-24'],
  );

  final monday = DateTime(2026, 12, 7);
  final saturday = DateTime(2026, 12, 12);
  final blockedThursday = DateTime(2026, 12, 24);
  // A "now" well before every tested day, so no slot is in the past.
  final earlier = DateTime(2026, 12, 1, 9);

  test('the test dates fall on the expected weekdays', () {
    expect(monday.weekday, DateTime.monday);
    expect(saturday.weekday, DateTime.saturday);
    expect(blockedThursday.weekday, DateTime.thursday);
  });

  group('availableSlots', () {
    test('a working day returns every slot from startTime to endTime', () {
      final slots = availableSlots(availability, monday, const {}, earlier);

      expect(slots.length, 16);
      expect(slots.first, '08:00');
      expect(slots[1], '08:30');
      expect(slots.last, '15:30');
    });

    test('a day the doctor does not work returns nothing', () {
      expect(availableSlots(availability, saturday, const {}, earlier), isEmpty);
    });

    test('a blocked date returns nothing', () {
      expect(availableSlots(availability, blockedThursday, const {}, earlier), isEmpty);
    });

    test('booked times are removed', () {
      final slots = availableSlots(availability, monday, {'08:00', '10:30'}, earlier);

      expect(slots.length, 14);
      expect(slots, isNot(contains('08:00')));
      expect(slots, isNot(contains('10:30')));
      expect(slots.first, '08:30');
    });

    test('today only returns the hours that have not passed', () {
      final now = DateTime(2026, 12, 7, 10, 15);
      final slots = availableSlots(availability, monday, const {}, now);

      expect(slots.first, '10:30');
      expect(slots, isNot(contains('10:00')));
      expect(slots.length, 11);
    });

    test('a slot starting exactly now is not offered', () {
      final now = DateTime(2026, 12, 7, 10);
      final slots = availableSlots(availability, monday, const {}, now);

      expect(slots.first, '10:30');
    });

    test('today after endTime returns nothing', () {
      final now = DateTime(2026, 12, 7, 16, 5);
      expect(availableSlots(availability, monday, const {}, now), isEmpty);
    });

    test('a slot that would end after endTime is not offered', () {
      const odd = Availability(startTime: '08:00', endTime: '09:10', slotMinutes: 30);
      expect(availableSlots(odd, monday, const {}, earlier), ['08:00', '08:30']);
    });

    test('a malformed schedule returns nothing', () {
      const broken = Availability(startTime: '8h', endTime: '16:00');
      expect(availableSlots(broken, monday, const {}, earlier), isEmpty);
    });
  });

  group('nextAvailableDays', () {
    test('includes the start day and skips the weekend', () {
      final days = nextAvailableDays(availability, DateTime(2026, 12, 10, 18, 45), 3);

      expect(days, [
        DateTime(2026, 12, 10),
        DateTime(2026, 12, 11),
        DateTime(2026, 12, 14),
      ]);
    });

    test('skips blocked dates', () {
      final days = nextAvailableDays(availability, DateTime(2026, 12, 23), 3);

      expect(days, [
        DateTime(2026, 12, 23),
        DateTime(2026, 12, 25),
        DateTime(2026, 12, 28),
      ]);
    });

    test('returns nothing without working days or with count 0', () {
      const noDays = Availability(days: []);
      expect(nextAvailableDays(noDays, monday, 5), isEmpty);
      expect(nextAvailableDays(availability, monday, 0), isEmpty);
    });
  });

  test('slotStartAt joins the day and the time', () {
    expect(slotStartAt(DateTime(2026, 12, 7, 23, 59), '10:30'), DateTime(2026, 12, 7, 10, 30));
    expect(() => slotStartAt(monday, '10'), throwsFormatException);
  });
}
