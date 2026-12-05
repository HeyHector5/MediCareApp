import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_theme.dart';
import 'package:medicare/firebase_options.dart';
import 'package:medicare/routes/app_router.dart';
import 'package:medicare/routes/app_routes.dart';

import 'screens/doctor_detail_screen.dart';
import 'screens/doctors_screen.dart';
import 'screens/specialties_screen.dart';

// flutter run -d chrome -t lib/features/medics/medics_preview.dart
//   --dart-define=TEST_EMAIL=<email> --dart-define=TEST_PASSWORD=<password>
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  const email = String.fromEnvironment('TEST_EMAIL');
  const password = String.fromEnvironment('TEST_PASSWORD');
  if (email.isEmpty || password.isEmpty) {
    throw StateError('Missing --dart-define=TEST_EMAIL and/or TEST_PASSWORD.');
  }
  await FirebaseAuth.instance.signInWithEmailAndPassword(
    email: email,
    password: password,
  );

  runApp(const ProviderScope(child: MedicsPreviewApp()));
}

/// Opens our own screens for the routes we own.
/// Everything else goes to Elvis's router (placeholders).
Route<dynamic> _onGenerateRoute(RouteSettings settings) {
  final id = settings.arguments is String ? settings.arguments as String : null;

  if (settings.name == AppRoutes.doctors) {
    return MaterialPageRoute(
      builder: (_) => DoctorsScreen(specialtyId: id),
      settings: settings,
    );
  }
  if (settings.name == AppRoutes.doctorDetail && id != null) {
    return MaterialPageRoute(
      builder: (_) => DoctorDetailScreen(doctorId: id),
      settings: settings,
    );
  }
  return AppRouter.onGenerateRoute(settings);
}

class MedicsPreviewApp extends StatelessWidget {
  const MedicsPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      onGenerateRoute: _onGenerateRoute,
      home: const SpecialtiesScreen(),
    );
  }
}
