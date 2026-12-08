import 'package:firebase_auth/firebase_auth.dart';

/// Convierte un error de Firebase Authentication en un mensaje para el usuario.
/// Firebase identifica cada error con un "code" en inglés; aquí lo traducimos
/// a un texto en español, corto y sin tecnicismos (regla de branding.md).
String authErrorMessage(FirebaseAuthException error) {
  switch (error.code) {
    // Login
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'El correo o la contraseña no coinciden. Revísalos e inténtalo de nuevo.';
    case 'invalid-email':
      return 'Revisa tu correo, parece incompleto.';
    case 'user-disabled':
      return 'Esta cuenta está desactivada. Contacta al equipo de MediCare.';

    // Registro (los usaremos en la pantalla de registro)
    case 'email-already-in-use':
      return 'Ya existe una cuenta con este correo. Inicia sesión.';
    case 'weak-password':
      return 'Usa una contraseña de al menos 6 caracteres.';

    // Generales
    case 'too-many-requests':
      return 'Hiciste demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
    case 'network-request-failed':
      return 'No pudimos conectarnos. Revisa tu internet e inténtalo de nuevo.';

    default:
      return 'Algo salió mal. Inténtalo de nuevo.';
  }
}
