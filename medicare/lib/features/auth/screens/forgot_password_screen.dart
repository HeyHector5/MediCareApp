import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../utils/auth_error_messages.dart';
import '../utils/auth_validators.dart';

/// Recuperar contraseña: Firebase envía un correo con un enlace
/// para que el usuario elija una contraseña nueva.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _isLoading = false;

  // La pantalla tiene dos "modos": el formulario y la confirmación.
  // Este bool decide cuál se dibuja en build().
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    setState(() => _isLoading = true);

    try {
      // Firebase envía el correo de recuperación.
      // Por seguridad, NO avisa si el correo no tiene cuenta: responde igual que
      // si existiera. Así nadie puede usar esta pantalla para averiguar
      // qué correos están registrados.
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: _emailController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _emailSent = true); // cambia al modo confirmación
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, authErrorMessage(error));
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, 'Algo salió mal. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar contraseña')),
      body: SafeArea(
        // Operador ternario: condición ? siTrue : siFalse
        child: _emailSent ? _buildConfirmation() : _buildForm(context),
      ),
    );
  }

  /// Modo 1: pedir el correo.
  Widget _buildForm(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Escribe el correo de tu cuenta y te enviaremos un enlace para crear una contraseña nueva.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AppTextField(
              label: 'Correo electrónico',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.done,
              prefixIcon: Icons.mail_rounded,
              validator: validateEmail,
            ),
            const SizedBox(height: AppSpacing.xl),
            AppButton(
              label: 'Enviar enlace',
              isLoading: _isLoading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }

  /// Modo 2: confirmación. Reutiliza EmptyState de ELVIS
  /// (ícono + título + mensaje + botón, centrado).
  Widget _buildConfirmation() {
    return EmptyState(
      icon: Icons.mark_email_read_rounded,
      title: 'Revisa tu correo',
      message:
          'Si ${_emailController.text.trim()} tiene una cuenta, te llegará un enlace para crear una contraseña nueva. Revisa también la carpeta de spam.',
      actionLabel: 'Volver a iniciar sesión',
      onAction: () => Navigator.of(context).pop(),
    );
  }
}
