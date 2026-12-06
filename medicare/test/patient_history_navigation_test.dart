import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/features/history/providers/history_providers.dart';
import 'package:medicare/features/notifications/providers/notification_providers.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_router.dart';
import 'package:medicare/routes/patient_shell.dart';

void main() {
  testWidgets(
    'Desde Inicio el paciente abre su historial y el detalle de la cita',
    (tester) async {
      final appointment = Appointment.fromMap('consulta-1', {
        'doctorName': 'Dra. Pérez',
        'specialtyName': 'Pediatría',
        'status': AppointmentStatus.completed.value,
        'consultation': {'diagnosis': 'Consulta de prueba'},
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWith((ref) => null),
            patientHistoryProvider.overrideWith(
              (ref) => Stream.value([appointment]),
            ),
            historyAppointmentProvider(appointment.id)
                .overrideWith((ref) => Stream.value(appointment)),
          ],
          child: MaterialApp(
            home: const PatientShell(),
            onGenerateRoute: AppRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.tap(find.text('Historial de consultas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dra. Pérez'));
      await tester.pumpAndSettle();
      expect(find.text('Consulta de prueba'), findsOneWidget);
    },
  );

  testWidgets(
    'Desde Inicio el paciente abre las notificaciones y puede volver',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUidProvider.overrideWith((ref) => null),
            notificationsProvider.overrideWith(
              (ref) => Stream.value(const <AppNotification>[]),
            ),
          ],
          child: MaterialApp(
            home: const PatientShell(),
            onGenerateRoute: AppRouter.onGenerateRoute,
          ),
        ),
      );
      await tester.tap(find.text('Notificaciones'));
      await tester.pumpAndSettle();
      expect(find.text('No tienes notificaciones'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Historial de consultas'), findsOneWidget);
    },
  );
}
