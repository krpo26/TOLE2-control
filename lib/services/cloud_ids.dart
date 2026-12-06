import 'dart:convert';

/// Identificadores de la nube. Firebase Authentication pide un correo, así
/// que cada usuario se guarda con un correo "falso" armado a partir de su
/// nombre de usuario (nadie lo ve ni recibe mensajes).
class CloudIds {
  CloudIds._();

  static const String domain = 'relevamiento-tuc.app';

  /// Máximo de bytes (UTF-8) del nombre de usuario.
  static const int maxUsernameBytes = 28;

  /// Nombre de usuario en hexadecimal, sin mayúsculas: clave del usuario
  /// en la nube.
  static String hex(String username) => utf8
      .encode(username.trim().toLowerCase())
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();

  /// Correo de acceso. La versión sube cuando el admin cambia la
  /// contraseña (se crea un acceso nuevo y el viejo queda inutilizable).
  static String email(String username, int version) {
    final h = hex(username);
    return version <= 1 ? 'u$h@$domain' : 'u$h-$version@$domain';
  }

  static bool usernameTooLong(String username) =>
      utf8.encode(username.trim()).length > maxUsernameBytes;
}
