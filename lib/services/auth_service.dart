import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../models/user_account.dart';
import 'audit_service.dart';
import 'database_helper.dart';
import 'password_hasher.dart';

/// Autenticación y ciclo de vida de los usuarios.
///
/// Hay UN administrador (se crea una única vez en el primer uso de la
/// app) y los usuarios que él crea y habilita. Las contraseñas se
/// guardan hasheadas (PBKDF2-HMAC-SHA256 con sal) en SQLite; la sesión
/// activa se guarda en el almacenamiento seguro del sistema.
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  final _storage = const FlutterSecureStorage();
  static const _kSessionUserIdKey = 'session_user_id';

  /// true si todavía no existe el administrador (primer uso).
  Future<bool> needsSetup() async =>
      (await DatabaseHelper.instance.getAdminUser()) == null;

  Future<void> createAdmin(String username, String password) async {
    final user = UserAccount(
      id: const Uuid().v4(),
      username: username.trim(),
      passwordHash: await PasswordHasher.hash(password),
      role: UserRole.admin,
    );
    await DatabaseHelper.instance.insertUser(user);
    await _storage.write(key: _kSessionUserIdKey, value: user.id);
  }

  /// Devuelve null si el ingreso fue correcto, o el mensaje de error.
  Future<String?> login(String username, String password) async {
    final user =
        await DatabaseHelper.instance.getUserByUsername(username.trim());
    if (user == null ||
        !await PasswordHasher.verify(password, user.passwordHash)) {
      return 'Usuario o contraseña incorrectos';
    }
    if (!user.active) {
      return 'Tu usuario está deshabilitado. Consultá al administrador.';
    }
    if (PasswordHasher.needsUpgrade(user.passwordHash)) {
      await DatabaseHelper.instance.updateUser(
          user.copyWith(passwordHash: await PasswordHasher.hash(password)));
    }
    await _storage.write(key: _kSessionUserIdKey, value: user.id);
    return null;
  }

  /// Usuario con sesión iniciada. Si el admin lo deshabilitó o lo borró
  /// mientras tanto, la sesión deja de valer.
  Future<UserAccount?> currentUser() async {
    final id = await _storage.read(key: _kSessionUserIdKey);
    if (id == null) return null;
    final user = await DatabaseHelper.instance.getUserById(id);
    if (user == null || !user.active) return null;
    return user;
  }

  Future<void> logout() => _storage.delete(key: _kSessionUserIdKey);

  Future<bool> changePassword(
      String currentPassword, String newPassword) async {
    final user = await currentUser();
    if (user == null ||
        !await PasswordHasher.verify(currentPassword, user.passwordHash)) {
      return false;
    }
    await DatabaseHelper.instance.updateUser(
        user.copyWith(passwordHash: await PasswordHasher.hash(newPassword)));
    return true;
  }

  // ------------------- Administración de usuarios (admin) -------------------

  Future<List<UserAccount>> listUsers() =>
      DatabaseHelper.instance.getRegularUsers();

  /// Devuelve null si se creó bien, o un mensaje de error.
  Future<String?> createUser({
    required String actor,
    required String username,
    required String password,
    required List<String> permissions,
    bool active = true,
  }) async {
    final existing =
        await DatabaseHelper.instance.getUserByUsername(username.trim());
    if (existing != null) return 'Ese usuario ya existe';
    final user = UserAccount(
      id: const Uuid().v4(),
      username: username.trim(),
      passwordHash: await PasswordHasher.hash(password),
      role: UserRole.user,
      permissions: permissions,
      active: active,
    );
    await DatabaseHelper.instance.insertUser(user);
    await AuditService.log(
        actor: actor,
        action: 'creó',
        entityType: 'Usuario',
        entityLabel: user.username);
    return null;
  }

  /// Si [newPassword] es null o vacío no se cambia la contraseña.
  Future<String?> updateUser(
    UserAccount user, {
    required String actor,
    required String newUsername,
    String? newPassword,
    required List<String> permissions,
    required bool active,
  }) async {
    if (newUsername.trim().toLowerCase() != user.username.toLowerCase()) {
      final existing =
          await DatabaseHelper.instance.getUserByUsername(newUsername.trim());
      if (existing != null) return 'Ese usuario ya existe';
    }
    final updated = user.copyWith(
      username: newUsername.trim(),
      passwordHash: (newPassword != null && newPassword.isNotEmpty)
          ? await PasswordHasher.hash(newPassword)
          : null,
      permissions: permissions,
      active: active,
    );
    await DatabaseHelper.instance.updateUser(updated);
    await AuditService.log(
        actor: actor,
        action: 'editó permisos/datos de',
        entityType: 'Usuario',
        entityLabel: updated.username);
    return null;
  }

  Future<void> deleteUser(UserAccount user, {required String actor}) async {
    await DatabaseHelper.instance.deleteUser(user.id);
    await AuditService.log(
        actor: actor,
        action: 'eliminó',
        entityType: 'Usuario',
        entityLabel: user.username);
  }
}
