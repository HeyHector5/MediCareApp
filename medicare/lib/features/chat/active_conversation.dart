import 'package:flutter/foundation.dart';

/// The conversation whose [ChatScreen] is open, or null if none is.
///
/// The push notifications (push_registration.dart) read it so they don't
/// announce a message the user is already reading.
/// ChatScreen sets it in initState and restores the previous value in dispose,
/// so a chat opened on top of another one hands it back when it closes.
final activeConversationId = ValueNotifier<String?>(null);
