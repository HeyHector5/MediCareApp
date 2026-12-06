/// Validaciones compartidas por las pantallas de acceso.
/// Cada función recibe el texto del campo y devuelve:
///   null    -> el campo está bien
///   String  -> el mensaje de error que se muestra debajo del campo
library;

// Revisión simple: algo@algo.algo (sin espacios).
final _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Escribe tu correo electrónico.';
  if (!_emailRegex.hasMatch(email)) {
    return 'Revisa tu correo, parece incompleto.';
  }
  return null;
}
