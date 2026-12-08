import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/chat_providers.dart';

// Above this, the badge shows "99+".
const _maxShownCount = 99;

/// Icon of the "Mensajes" tab, with the number of unread messages.
class UnreadMessagesIcon extends ConsumerWidget {
  const UnreadMessagesIcon({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(unreadMessagesCountProvider);
    return Badge(
      isLabelVisible: count > 0,
      label: Text(count > _maxShownCount ? '$_maxShownCount+' : '$count'),
      child: const Icon(Icons.chat_bubble_rounded),
    );
  }
}
