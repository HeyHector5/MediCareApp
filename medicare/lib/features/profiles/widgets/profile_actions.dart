import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';

import 'sign_out_dialog.dart';

/// Bottom of a profile form: "Guardar cambios" and "Cerrar sesión".
class ProfileActions extends ConsumerWidget {
  const ProfileActions({
    super.key,
    required this.saving,
    required this.onSave,
  });

  final bool saving;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(
          label: 'Guardar cambios',
          isLoading: saving,
          onPressed: onSave,
        ),
        const SizedBox(height: AppSpacing.lg),
        AppButton(
          label: 'Cerrar sesión',
          variant: AppButtonVariant.destructive,
          onPressed: saving ? null : () => confirmSignOut(context, ref),
        ),
      ],
    );
  }
}
