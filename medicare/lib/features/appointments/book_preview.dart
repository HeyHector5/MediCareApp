import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_theme.dart';
import 'package:medicare/firebase_options.dart';
import 'package:medicare/routes/app_router.dart';
import 'package:medicare/routes/app_routes.dart';

import 'screens/book_appointment_screen.dart';
import 'screens/booking_confirmed_screen.dart';

// flutter run -d chrome -t lib/features/appointments/book_preview.dart
//   --dart-define=TEST_EMAIL=<patient email> --dart-define=TEST_PASSWORD=<password>
//   --dart-define=DOCTOR_ID=<doctors/{uid}>
//
// Opens "Reservar cita" on top of the patient home ("/"), as in the app, so
// "Ver mis citas" and "Volver al inicio" have somewhere to go back to.
const _doctorId = String.fromEnvironment('DOCTOR_ID');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  const email = String.fromEnvironment('TEST_EMAIL');
  const password = String.fromEnvironment('TEST_PASSWORD');
  if (email.isEmpty || password.isEmpty) {
    throw StateError('Missing --dart-define=TEST_EMAIL and/or TEST_PASSWORD.');
  }
  if (_doctorId.isEmpty) {
    throw StateError('Missing --dart-define=DOCTOR_ID.');
  }
  await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);

  runApp(const ProviderScope(child: BookPreviewApp()));
}

/// Opens our screens for the routes we own; everything else goes to
/// AppRouter (placeholders and shells).
Route<dynamic> _onGenerateRoute(RouteSettings settings) {
  final id = settings.arguments is String ? settings.arguments as String : null;

  final Widget? page = switch (settings.name) {
    AppRoutes.bookAppointment => BookAppointmentScreen(doctorId: id ?? _doctorId),
    AppRoutes.bookingConfirmed when id != null => BookingConfirmedScreen(appointmentId: id),
    _ => null,
  };
  if (page == null) return AppRouter.onGenerateRoute(settings);
  return MaterialPageRoute(builder: (_) => page, settings: settings);
}

class BookPreviewApp extends StatelessWidget {
  const BookPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // "/book" makes Flutter push "/" (home) first and then "/book".
      initialRoute: AppRoutes.bookAppointment,
      onGenerateRoute: _onGenerateRoute,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
