import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_theme.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/notifications/screens/notifications_screen.dart';
import 'package:medicare/firebase_options.dart';
import 'package:medicare/routes/app_router.dart';
import 'package:medicare/routes/app_routes.dart';

import 'screens/consultation_detail_screen.dart';
import 'screens/history_screen.dart';

// flutter run -t lib/features/history/history_preview.dart
//   --dart-define=TEST_EMAIL=<email> --dart-define=TEST_PASSWORD=<password>
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  const email = String.fromEnvironment('TEST_EMAIL');
  const password = String.fromEnvironment('TEST_PASSWORD');

  // On web an exception here only reaches the browser console and leaves a
  // blank page, so show the problem on screen instead.
  String? signInError;
  if (email.isEmpty || password.isEmpty) {
    signInError = 'Faltan --dart-define=TEST_EMAIL y/o TEST_PASSWORD.';
  } else {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);
    } on FirebaseAuthException catch (e) {
      signInError = 'Código: ${e.code}. Revisa TEST_EMAIL y TEST_PASSWORD ($email).';
    } catch (e) {
      signInError = '$e';
    }
  }

  runApp(ProviderScope(child: HistoryPreviewApp(signInError: signInError)));
}

class HistoryPreviewApp extends StatelessWidget {
  const HistoryPreviewApp({super.key, this.signInError});

  /// Developer-facing reason the preview couldn't sign in, if any.
  final String? signInError;

  @override
  Widget build(BuildContext context) {
    final error = signInError;
    return MaterialApp(
      title: 'MediCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: error == null
          ? const _PreviewHome()
          : Scaffold(
              body: SafeArea(
                child: ErrorState(title: 'La vista previa no pudo iniciar sesión', message: error),
              ),
            ),
      onGenerateRoute: _onGenerateRoute,
    );
  }
}

// Until AppRouter maps these routes to the real screens, the preview does it
// here. Everything else goes to AppRouter.
Route<dynamic> _onGenerateRoute(RouteSettings settings) {
  final Widget? page = switch (settings.name) {
    AppRoutes.consultationDetail => ConsultationDetailScreen.fromArguments(settings.arguments),
    AppRoutes.notifications => const NotificationsScreen(),
    _ => null,
  };
  if (page == null) return AppRouter.onGenerateRoute(settings);
  return MaterialPageRoute(builder: (_) => page, settings: settings);
}

class _PreviewHome extends StatelessWidget {
  const _PreviewHome();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: const HistoryScreen(),
      // TEMPORARY (preview only): no real screen opens Notificaciones yet.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, AppRoutes.notifications),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.notifications_rounded),
        label: const Text('Notificaciones'),
      ),
    );
  }
}
