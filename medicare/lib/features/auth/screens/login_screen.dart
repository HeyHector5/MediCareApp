import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/features/auth/utils/auth_error_messages.dart';
import 'package:medicare/features/auth/utils/auth_validators.dart';
import 'package:medicare/routes/app_routes.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Escribe tu contraseña.';
    return null;
  }

  /// Inicia sesión. Si sale bien NO navegamos: Firebase avisa por
  /// authStateChanges() y AuthGate cambia de pantalla solo (Lección 2).
  Future<void> _signIn() async {
    // 1. Validar todos los campos. Si alguno falla, se pinta en rojo y paramos.
    if (!_formKey.currentState!.validate()) return;

    // 2. Encender el indicador de carga del botón.
    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, authErrorMessage(error));
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(context, 'Algo salió mal. Inténtalo de nuevo.');
    } finally {
      // 3. Apagar la carga, haya salido bien o mal.
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Medi',
                            style: textTheme.headlineLarge?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextSpan(
                            text: 'Care',
                            style: textTheme.headlineLarge?.copyWith(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Center(
                    child: Text(
                      'Tu salud, a tiempo.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('Inicia sesión', style: textTheme.headlineSmall),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    label: 'Correo electrónico',
                    controller: _emailController,
                    validator: validateEmail,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    prefixIcon: Icons.mail_rounded,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _passwordController,
                    validator: _validatePassword,
                    label: 'Contraseña',
                    isPassword: true,
                    textInputAction: TextInputAction.done,
                    prefixIcon: Icons.lock_rounded,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: AppButton(
                      label: '¿Olvidaste tu contraseña?',
                      variant: AppButtonVariant.text,
                      expand: false,
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.forgotPassword,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppButton(
                    label: 'Iniciar sesión',
                    isLoading: _isLoading,
                    onPressed: _signIn,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('¿No tienes cuenta?', style: textTheme.bodyMedium),
                      AppButton(
                        label: 'Crea una',
                        variant: AppButtonVariant.text,
                        expand: false,
                        onPressed: () =>
                            Navigator.pushNamed(context, AppRoutes.register),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
