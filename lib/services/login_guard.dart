import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Bloqueo por intentos fallidos: después de 5 errores seguidos el ingreso
/// (y la creación del administrador) se bloquea un tiempo que va creciendo
/// (1, 2, 4, ... hasta 60 minutos). Un ingreso correcto lo reinicia.
class LoginGuard {
  LoginGuard._();
  static final LoginGuard instance = LoginGuard._();

  final _storage = const FlutterSecureStorage();
  static const _kFails = 'guard_fails';
  static const _kUntil = 'guard_locked_until';
  static const int _freeAttempts = 4;

  /// Tiempo que falta para poder volver a intentar, o null si no hay bloqueo.
  Future<Duration?> lockRemaining() async {
    try {
      final raw = await _storage.read(key: _kUntil);
      final until = raw == null ? null : DateTime.tryParse(raw);
      if (until == null) return null;
      final left = until.difference(DateTime.now());
      return left.isNegative || left == Duration.zero ? null : left;
    } catch (_) {
      return null;
    }
  }

  static String describe(Duration d) {
    final m = d.inMinutes;
    if (m >= 1) return '$m min';
    return '${d.inSeconds.clamp(1, 59)} s';
  }

  Future<void> registerFailure() async {
    try {
      final fails = int.tryParse(await _storage.read(key: _kFails) ?? '') ?? 0;
      final n = fails + 1;
      await _storage.write(key: _kFails, value: '$n');
      if (n > _freeAttempts) {
        final exp = (n - _freeAttempts - 1).clamp(0, 6);
        final minutes = (1 << exp).clamp(1, 60);
        await _storage.write(
            key: _kUntil,
            value:
                DateTime.now().add(Duration(minutes: minutes)).toIso8601String());
      }
    } catch (_) {}
  }

  Future<void> reset() async {
    try {
      await _storage.delete(key: _kFails);
      await _storage.delete(key: _kUntil);
    } catch (_) {}
  }
}
