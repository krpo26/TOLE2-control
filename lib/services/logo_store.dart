import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Dónde se usa el logo: pantallas de entrada o interfaz de trabajo.
enum LogoSlot { login, interfaceTop }

/// Guarda los logos elegidos por el admin como archivos privados de la
/// app (carpeta `logos/`). También los entrega/recibe en base64 para
/// incluirlos en el respaldo.
class LogoStore {
  LogoStore._();

  static String _name(LogoSlot s) =>
      s == LogoSlot.login ? 'login' : 'interface';

  static Future<File> _file(LogoSlot s) async {
    final dir = await getApplicationDocumentsDirectory();
    final logos = Directory(p.join(dir.path, 'logos'));
    if (!await logos.exists()) await logos.create(recursive: true);
    return File(p.join(logos.path, '${_name(s)}.img'));
  }

  static Future<Uint8List?> read(LogoSlot s) async {
    try {
      final f = await _file(s);
      return await f.exists() ? await f.readAsBytes() : null;
    } catch (_) {
      return null;
    }
  }

  /// [bytes] null = volver al logo original.
  static Future<void> write(LogoSlot s, Uint8List? bytes) async {
    final f = await _file(s);
    if (bytes == null) {
      if (await f.exists()) await f.delete();
    } else {
      await f.writeAsBytes(bytes, flush: true);
    }
  }

  static Future<Map<String, String>> exportBase64() async {
    final out = <String, String>{};
    for (final s in LogoSlot.values) {
      final b = await read(s);
      if (b != null) out[_name(s)] = base64Encode(b);
    }
    return out;
  }

  /// Aplica los logos de un respaldo (los que no vengan se borran).
  static Future<void> importBase64(Map<dynamic, dynamic> data) async {
    for (final s in LogoSlot.values) {
      final v = data[_name(s)];
      Uint8List? bytes;
      if (v is String) {
        try {
          bytes = base64Decode(v);
        } catch (_) {}
      }
      await write(s, bytes);
    }
  }
}
