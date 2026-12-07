import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/widgets/widgets.dart';

const _saveTimeout = Duration(seconds: 10);

/// Shared save flow for the profile screens: tracks [saving], waits up to
/// 10 seconds and shows the result in a snack bar.
mixin ProfileSaveMixin<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool _saving = false;

  bool get saving => _saving;

  Future<void> saveProfile(Future<void> Function() write) async {
    if (_saving) return;

    setState(() => _saving = true);
    try {
      await write().timeout(_saveTimeout);
      if (mounted) showAppSnackBar(context, 'Tus cambios se guardaron.');
    } on TimeoutException {
      // Firestore keeps the write queued offline and syncs it on reconnect.
      if (mounted) {
        showAppSnackBar(
          context,
          'Guardamos tus cambios. Se enviarán cuando vuelvas a tener conexión.',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppSnackBar(
          context,
          'No pudimos guardar tus cambios. Revisa tu internet e inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
