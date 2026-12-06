import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Código de acceso del ADMINISTRADOR. Sin este código nadie puede crear
/// ni ingresar como administrador. Se guarda solo su hash (SHA-256), no el
/// código en texto.
class AdminCode {
  AdminCode._();

  static const String _hash =
      '8809316ffad52dc6ef7ff6355493d89106bfda789f86e22be29f042ae29e7e76';

  static String _digest(String code) => sha256
      .convert(utf8.encode('relevamiento_tuc:admin:${code.trim()}'))
      .toString();

  static bool verify(String code) {
    final a = utf8.encode(_digest(code));
    final b = utf8.encode(_hash);
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
