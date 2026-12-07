import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_theme.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/firebase_options.dart';
import 'package:medicare/routes/app_router.dart';
import 'package:medicare/routes/app_routes.dart';

import 'open_chat.dart';
import 'screens/chat_screen.dart';
import 'screens/conversations_screen.dart';

// flutter run -t lib/features/chat/chat_preview.dart
//   --dart-define=TEST_EMAIL=<email> --dart-define=TEST_PASSWORD=<password>
//
// To start a new conversation (there is no other screen that opens one yet),
// also pass the other person's uid and name (doctor's name with Dr./Dra.):
//   --dart-define=CHAT_WITH_ID=<uid> "--dart-define=CHAT_WITH_NAME=Dra. María Pérez"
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

  runApp(ProviderScope(child: ChatPreviewApp(signInError: signInError)));
}

class ChatPreviewApp extends StatelessWidget {
  const ChatPreviewApp({super.key, this.signInError});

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

// Until AppRouter maps AppRoutes.chat to ChatScreen, the preview does it here
// so tapping a conversation opens the real chat. Everything else goes to AppRouter.
Route<dynamic> _onGenerateRoute(RouteSettings settings) {
  if (settings.name == AppRoutes.chat) {
    return MaterialPageRoute(
      builder: (_) => ChatScreen.fromArguments(settings.arguments),
      settings: settings,
    );
  }
  return AppRouter.onGenerateRoute(settings);
}

class _PreviewHome extends ConsumerStatefulWidget {
  const _PreviewHome();

  @override
  ConsumerState<_PreviewHome> createState() => _PreviewHomeState();
}

class _PreviewHomeState extends ConsumerState<_PreviewHome> {
  static const _chatWithId = String.fromEnvironment('CHAT_WITH_ID');
  static const _chatWithName = String.fromEnvironment('CHAT_WITH_NAME');

  @override
  void initState() {
    super.initState();
    if (_chatWithId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openNewChat());
    }
  }

  Future<void> _openNewChat() async {
    final me = await ref.read(currentUserProvider.future);
    if (me == null || !mounted) return;

    if (me.isDoctor) {
      await openChatWith(
        context,
        ref,
        patientId: _chatWithId,
        patientName: _chatWithName,
        doctorId: me.id,
        doctorName: me.name,
      );
    } else {
      await openChatWith(
        context,
        ref,
        patientId: me.id,
        patientName: me.name,
        doctorId: _chatWithId,
        doctorName: _chatWithName,
      );
    }
  }

  @override
  Widget build(BuildContext context) => const ConversationsScreen();
}
