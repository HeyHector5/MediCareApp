import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/features/history/providers/history_providers.dart';
import 'package:medicare/features/notifications/providers/notification_providers.dart';
import 'package:medicare/models/models.dart';
import 'package:medicare/routes/app_router.dart';
import 'package:medicare/routes/app_routes.dart';
import 'package:medicare/routes/doctor_shell.dart';
import 'package:medicare/routes/patient_shell.dart';

void main() {
  testWidgets('El médico abre un aviso de agenda y navega a su cita', (tester) async {
    const notification = AppNotification(
      id: 'aviso-1',
      type: NotificationType.reminder,
      title: 'Recordatorio de agenda',
      body: 'Tu próxima cita comienza en 30 minutos.',
      appointmentId: 'cita-1',
      read: true,
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentUidProvider.overrideWith((ref) => null),
        currentUserProvider.overrideWith((ref) => Stream.value(AppUser.fromMap('d1', {'role': 'doctor'}))),
        notificationsProvider.overrideWith((ref) => Stream.value([notification])),
      ],
      child: MaterialApp(home: const DoctorShell(), onGenerateRoute: AppRouter.onGenerateRoute),
    ));
    await tester.tap(find.byTooltip('Notificaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(notification.title));
    await tester.pumpAndSettle();
    final route = ModalRoute.of(tester.element(find.text('Detalle de la cita').first))!;
    expect(route.settings.name, AppRoutes.doctorAppointmentDetail);
    expect(route.settings.arguments, notification.appointmentId);
  });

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
