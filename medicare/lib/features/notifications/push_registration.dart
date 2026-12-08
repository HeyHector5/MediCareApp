import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../chat/active_conversation.dart';

const _webKey = String.fromEnvironment('FCM_WEB_VAPID_KEY');

Future<void> _bindToken(String uid, String token) async {
  if (FirebaseAuth.instance.currentUser?.uid != uid) return;
  await FirebaseFirestore.instance
      .collection('notificationDevices')
      .doc(token)
      .set({'uid': uid});
}

Future<bool> registerAppointmentAlerts({bool ask = false}) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return false;
  final messaging = FirebaseMessaging.instance;
  if (!await messaging.isSupported()) return false;
  if (kIsWeb && _webKey.isEmpty) {
    if (ask) {
      throw StateError(
        'Los avisos del navegador aún no están disponibles. Puedes verlos en la aplicación.',
      );
    }
    return false;
  }
  final settings = ask
      ? await messaging.requestPermission()
      : await messaging.getNotificationSettings();
  if (settings.authorizationStatus != AuthorizationStatus.authorized &&
      settings.authorizationStatus != AuthorizationStatus.provisional) {
    return false;
  }
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      await messaging.getAPNSToken() == null) {
    return false;
  }
  final token = await messaging.getToken(vapidKey: kIsWeb ? _webKey : null);
  if (token == null || FirebaseAuth.instance.currentUser?.uid != uid) {
    return false;
  }
  await _bindToken(uid, token);
  return true;
}

/// Runs once for the application, including when the user is outside the inbox.
class AppointmentPushSession extends StatefulWidget {
  const AppointmentPushSession({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<AppointmentPushSession> createState() => _AppointmentPushSessionState();
}

class _AppointmentPushSessionState extends State<AppointmentPushSession> {
  final _subscriptions = <StreamSubscription<dynamic>>[];
  String? _previousUid;

  @override
  void initState() {
    super.initState();
    unawaited(_start().catchError(_log));
  }

  static void _log(Object error) =>
      debugPrint('No se completó el registro de avisos: ${error.runtimeType}');

  Future<void> _start() async {
    final messaging = FirebaseMessaging.instance;
    if (!await messaging.isSupported() || !mounted) return;
    final auth = FirebaseAuth.instance;
    _subscriptions.add(
      auth
          .authStateChanges()
          .asyncMap((user) async {
            final previous = _previousUid;
            _previousUid = user?.uid;
            if (user == null && previous != null) await messaging.deleteToken();
            if (user != null) await registerAppointmentAlerts();
          })
          .listen((_) {}, onError: _log),
    );
    _subscriptions.add(
      messaging.onTokenRefresh.listen((token) {
        final uid = auth.currentUser?.uid;
        if (uid != null) unawaited(_bindToken(uid, token).catchError(_log));
      }, onError: _log),
    );
    _subscriptions.add(
      FirebaseMessaging.onMessage.listen((message) {
        final context = widget.navigatorKey.currentContext;
        if (context == null || !context.mounted || !_isMine(message)) return;
        final conversationId = _chatId(message);
        // Already reading that chat: the message is on screen.
        if (conversationId != null &&
            conversationId == activeConversationId.value) {
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              conversationId == null
                  ? 'Tienes un nuevo aviso de tu cita.'
                  : _chatSnackText(message),
            ),
            action: SnackBarAction(
              label: 'Ver',
              onPressed: () => _open(message),
            ),
          ),
        );
      }),
    );
    _subscriptions.add(FirebaseMessaging.onMessageOpenedApp.listen(_open));
    final initial = await messaging.getInitialMessage();
    if (initial != null && mounted) {
      await auth.authStateChanges().first;
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _open(initial);
        });
      }
      WidgetsBinding.instance.scheduleFrame();
    }
  }

  /// For the signed-in user: an appointment notice (noticeId) or a chat
  /// message (type "chat" with a conversationId).
  bool _isMine(RemoteMessage message) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid != null &&
        message.data['uid'] == uid &&
        (message.data['noticeId'] is String || _chatId(message) != null);
  }

  /// The conversation of a chat push (chatMessageCreated), or null.
  static String? _chatId(RemoteMessage message) {
    final id = message.data['conversationId'];
    return message.data['type'] == 'chat' && id is String && id.isNotEmpty
        ? id
        : null;
  }

  /// The title of a chat push is the sender's name.
  static String _chatSnackText(RemoteMessage message) {
    final sender = message.notification?.title ?? '';
    return sender.isEmpty
        ? 'Tienes un mensaje nuevo.'
        : 'Nuevo mensaje de $sender';
  }

  void _open(RemoteMessage message) {
    if (!_isMine(message)) return;
    final navigator = widget.navigatorKey.currentState;
    final conversationId = _chatId(message);
    if (conversationId == null) {
      navigator?.pushNamed(AppRoutes.notifications);
    } else if (conversationId != activeConversationId.value) {
      // Not when that chat is already open: it would be stacked twice.
      navigator?.pushNamed(AppRoutes.chat, arguments: conversationId);
    }
  }

  @override
  void dispose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
