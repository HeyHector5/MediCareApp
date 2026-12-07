import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../../../models/models.dart';
import '../utils/auth_error_messages.dart';
import '../utils/auth_validators.dart';

/// Registro de pacientes: crea la cuenta en Firebase Authentication
/// y su documento users/{uid} con role "patient".
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  // ---------- Validaciones ----------

  String? _validateName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Escribe tu nombre.';
    if (name.length < 3) return 'Escribe tu nombre completo.';
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Escribe una contraseña.';
    // Firebase exige mínimo 6 caracteres. Lo revisamos antes para no esperar su respuesta.
    if (value.length < 6) return 'Usa al menos 6 caracteres.';
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value == null || value.isEmpty) return 'Repite tu contraseña.';
    // Compara con lo que está escrito en el otro campo.
    if (value != _passwordController.text) {
      return 'Las contraseñas no coinciden.';
    }
    return null;
  }

  // ---------- Registro ----------

  Future<void> _submit() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    setState(() => _isLoading = true);

    try {
      // Paso 1: crear la cuenta en Authentication.
      // Si sale bien, Firebase además deja la sesión iniciada.
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      final uid = credential.user!.uid;

      // Paso 2: crear el documento users/{uid}.
      // Usamos el modelo AppUser de ELVIS para respetar los nombres de data-model.md.
      final newUser = AppUser(
        id: uid,
        role: UserRole
            .patient, // siempre paciente: las reglas rechazan otro valor
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
      );

      try {
        await FirebaseFirestore.instance
            .collection(Collections.users)
            .doc(uid)
            .set(newUser.toMap());
      } catch (_) {
        // Si no se pudo guardar el perfil, borramos la cuenta recién creada.
        // Así no queda una cuenta "a medias" (en Auth pero sin users/{uid}),
        // y el usuario puede volver a intentarlo con el mismo correo.
        await credential.user?.delete();
        rethrow; // lanza el error otra vez para que lo atrape el catch de abajo
      }

      // Todo salió bien. AuthGate (la pantalla de abajo) ya cambió al menú del paciente;
      // cerramos el registro para que se vea.
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      showAppSnackBar(context, authErrorMessage(error));
    } catch (_) {
      if (!mounted) return;
      showAppSnackBar(
        context,
        'No pudimos crear tu cuenta. Inténtalo de nuevo.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ---------- Interfaz ----------

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      // AppBar con flecha de regreso automática (pantalla interna).
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Regístrate para reservar y consultar tus citas.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: AppSpacing.lg),

                AppTextField(
                  label: 'Nombre completo',
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  prefixIcon: Icons.person_rounded,
                  validator: _validateName,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Correo electrónico',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  prefixIcon: Icons.mail_rounded,
                  validator: validateEmail,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Contraseña',
                  controller: _passwordController,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  prefixIcon: Icons.lock_rounded,
                  helperText: 'Mínimo 6 caracteres.',
                  validator: _validatePassword,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Confirmar contraseña',
                  controller: _confirmController,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  prefixIcon: Icons.lock_rounded,
                  validator: _validateConfirm,
                ),

                const SizedBox(height: AppSpacing.xl),
                AppButton(
                  label: 'Crear cuenta',
                  isLoading: _isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Ya tengo cuenta',
                  variant: AppButtonVariant.text,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
