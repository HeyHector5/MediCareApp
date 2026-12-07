import 'package:flutter_test/flutter_test.dart';
import 'package:medicare/features/history/widgets/history_filters.dart';
import 'package:medicare/models/models.dart';

void main() {
  test('Tres meses conserva el día cuando existe y respeta el fin de mes', () {
    for (final (today, expected) in [
      (DateTime(2026, 5, 31), DateTime(2026, 2, 28)),
      (DateTime(2024, 5, 31), DateTime(2024, 2, 29)),
      (DateTime(2026, 7, 31), DateTime(2026, 4, 30)),
      (DateTime(2026, 1, 15, 18), DateTime(2025, 10, 15)),
    ]) {
      expect(HistoryDateRange.last3Months.since(today), expected);
    }
  });

  test('El historial incluye una cita en el límite y excluye el día anterior', () {
    final visits = [
      Appointment.fromMap('anterior', {'startAt': DateTime(2026, 2, 27, 23, 59)}),
      Appointment.fromMap('limite', {'startAt': DateTime(2026, 2, 28)}),
    ];
    const filters = HistoryFilters(dateRange: HistoryDateRange.last3Months);
    final visible = filters.apply(visits, DateTime(2026, 5, 31, 14));
    expect(visible.map((visit) => visit.id), ['limite']);
  });
}
