import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:medicare/core/providers/firebase_providers.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';

/// Asks for confirmation and signs the user out. Shows a snack bar if it fails.
Future<void> confirmSignOut(BuildContext context, WidgetRef ref) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => const SignOutDialog(),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await ref.read(firebaseAuthProvider).signOut();
  } catch (_) {
    if (context.mounted) {
      showAppSnackBar(context, 'No pudimos cerrar tu sesión. Inténtalo de nuevo.');
    }
  }
}

/// Pops `true` when the user confirms, `false` when they go back.
class SignOutDialog extends StatelessWidget {
  const SignOutDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: const Text('¿Seguro que quieres cerrar sesión?'),
      content: const Text('Tendrás que volver a entrar para ver tus citas.'),
      actions: [
        AppButton(
          label: 'Volver',
          variant: AppButtonVariant.text,
          expand: false,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: 'Cerrar sesión',
          variant: AppButtonVariant.destructive,
          expand: false,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
