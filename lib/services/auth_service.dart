import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_account.dart';
import 'admin_code.dart';
import 'audit_service.dart';
import 'cloud_ids.dart';
import 'database_helper.dart';
import 'login_guard.dart';
import 'sync_service.dart';

/// Autenticación y usuarios, conectados a la nube (Firebase).
///
/// - Hay UN administrador. Se crea una sola vez y solo con el código de
///   administrador; para ingresar como admin también se pide el código.
/// - SOLO el administrador crea usuarios y contraseñas, y es el único que
///   los modifica. Todos los celulares se conectan a la misma nube.
/// - Las contraseñas las guarda Firebase Authentication (nunca viajan ni
///   se guardan en el celular). Para ingresar la primera vez en un celular
///   hace falta internet; después la sesión sigue aunque no haya señal.
class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  final _storage = const FlutterSecureStorage();
  final _db = DatabaseHelper.instance;
  static const _kSessionUserIdKey = 'session_user_id';
  static const _kDeviceReady = 'cloud_device_ready';
  static const _timeout = Duration(seconds: 15);

  static const _netError =
      'No se pudo conectar con la nube. Revisá tu conexión a internet.';
  static const _onlyAdmin = 'Solo el administrador puede hacer esto.';

  FirebaseFirestore get _fs => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// true si todavía no existe el administrador en la nube (primer uso).
  /// Sin internet devuelve false (se muestra el ingreso normal).
  Future<bool> needsSetup() async {
    try {
      final doc = await _fs
          .collection('meta')
          .doc('admin')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 8));
      return !doc.exists;
    } catch (_) {
      return false;
    }
  }

  /// Crea el administrador. Exige el código de administrador. Devuelve
  /// null si se creó bien, o el mensaje de error.
  Future<String?> createAdmin(
      String username, String password, String adminCode) async {
    final lock = await LoginGuard.instance.lockRemaining();
    if (lock != null) {
      return 'Demasiados intentos. Esperá ${LoginGuard.describe(lock)}.';
    }
    if (!AdminCode.verify(adminCode)) {
      await LoginGuard.instance.registerFailure();
      return 'Código de administrador incorrecto';
    }
    final name = username.trim();
    if (name.isEmpty || CloudIds.usernameTooLong(name)) {
      return 'Usuario inválido (máximo ${CloudIds.maxUsernameBytes} caracteres).';
    }
    try {
      if (!await needsSetup()) return 'Ya existe un administrador en la nube.';
      final cred = await _auth
          .createUserWithEmailAndPassword(
              email: CloudIds.email(name, 1), password: password)
          .timeout(_timeout);
      final uid = cred.user!.uid;
      final profile = _profileMap(name, UserRole.admin, const [], true);
      try {
        final batch = _fs.batch();
        batch.set(_fs.collection('meta').doc('admin'),
            {'uid': uid, 'created_at': profile['created_at']});
        batch.set(_fs.collection('users').doc(uid), profile);
        batch.set(_fs.collection('aliases').doc(CloudIds.hex(name)),
            {'v': 1, 'uid': uid});
        await batch.commit().timeout(_timeout);
      } catch (_) {
        try {
          await cred.user!.delete();
        } catch (_) {}
        return 'No se pudo crear el administrador (¿ya existe uno?).';
      }
      await LoginGuard.instance.reset();
      final me = SyncService.profileFromCloud(uid, profile);
      await _db.upsertUserCache(me);
      await _initDevice(me);
      await _storage.write(key: _kSessionUserIdKey, value: uid);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } on TimeoutException {
      return _netError;
    } on FirebaseException catch (e) {
      return _cloudMessage(e);
    }
  }

  /// Devuelve null si el ingreso fue correcto, o el mensaje de error.
  /// Para ingresar como administrador además hay que dar el código.
  Future<String?> login(String username, String password,
      {String adminCode = ''}) async {
    final lock = await LoginGuard.instance.lockRemaining();
    if (lock != null) {
      return 'Demasiados intentos. Esperá ${LoginGuard.describe(lock)}.';
    }
    const generic = 'Usuario o contraseña incorrectos '
        '(si sos administrador, revisá también el código).';
    final name = username.trim();
    if (name.isEmpty) return generic;
    try {
      final alias = await _fs
          .collection('aliases')
          .doc(CloudIds.hex(name))
          .get()
          .timeout(const Duration(seconds: 10));
      if (!alias.exists) {
        await LoginGuard.instance.registerFailure();
        return generic;
      }
      final v = (alias.data()?['v'] as num?)?.toInt() ?? 1;
      final UserCredential cred;
      try {
        cred = await _auth
            .signInWithEmailAndPassword(
                email: CloudIds.email(name, v), password: password)
            .timeout(_timeout);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'network-request-failed') return _netError;
        await LoginGuard.instance.registerFailure();
        return generic;
      }
      final uid = cred.user!.uid;
      final doc = await _fs
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 10));
      if (!doc.exists) {
        await _auth.signOut();
        return 'Tu usuario ya no existe. Consultá al administrador.';
      }
      final me = SyncService.profileFromCloud(uid, doc.data()!);
      if (!me.active) {
        await _auth.signOut();
        return 'Tu usuario está deshabilitado. Consultá al administrador.';
      }
      if (me.isAdmin && !AdminCode.verify(adminCode)) {
        await _auth.signOut();
        await LoginGuard.instance.registerFailure();
        return generic;
      }
      await LoginGuard.instance.reset();
      await _db.upsertUserCache(me);
      await _initDevice(me);
      await _storage.write(key: _kSessionUserIdKey, value: uid);
      return null;
    } on TimeoutException {
      return _netError;
    } on FirebaseException catch (e) {
      return _cloudMessage(e);
    }
  }

  /// Primer uso de la nube en este celular: el admin sube lo que ya tenía
  /// guardado; un usuario común parte de lo que hay en la nube.
  Future<void> _initDevice(UserAccount me) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kDeviceReady) == true) return;
    if (me.isAdmin) {
      await _db.enqueueAllLocal();
    } else {
      await _db.clearBusinessData();
    }
    await prefs.setBool(_kDeviceReady, true);
  }

  /// Usuario con sesión iniciada (se lee del celular, funciona sin señal).
  /// Si el admin lo deshabilitó o lo borró, la sesión deja de valer.
  Future<UserAccount?> currentUser() async {
    final id = await _storage.read(key: _kSessionUserIdKey);
    if (id == null) return null;
    final user = await _db.getUserById(id);
    if (user == null || !user.active) return null;
    return user;
  }

  Future<void> logout() async {
    try {
      await SyncService.instance.stop();
      await _auth.signOut();
    } catch (_) {}
    await _storage.delete(key: _kSessionUserIdKey);
  }

  /// Cambio de contraseña del propio administrador.
  Future<bool> changePassword(
      String currentPassword, String newPassword) async {
    final user = await currentUser();
    final fu = _auth.currentUser;
    if (user == null || !user.isAdmin || fu == null || fu.email == null) {
      return false;
    }
    try {
      await fu.reauthenticateWithCredential(EmailAuthProvider.credential(
          email: fu.email!, password: currentPassword));
      await fu.updatePassword(newPassword);
      return true;
    } catch (_) {
      return false;
    }
  }

  // ------------------- Administración de usuarios (admin) -------------------

  Future<List<UserAccount>> listUsers() => _db.getRegularUsers();

  Future<bool> _actorIsAdmin() async => (await currentUser())?.isAdmin ?? false;

  Map<String, Object?> _profileMap(
      String username, UserRole role, List<String> permissions, bool active,
      {DateTime? createdAt}) {
    return {
      'username': username,
      'role': role.value,
      'permissions': permissions,
      'active': active,
      'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
    };
  }

  /// Crea la cuenta en Firebase Authentication SIN cerrar la sesión del
  /// administrador (se usa una segunda instancia de la app).
  Future<String> _createAuthAccount(String email, String password) async {
    FirebaseApp app;
    try {
      app = Firebase.app('secondary');
    } catch (_) {
      app = await Firebase.initializeApp(
          name: 'secondary', options: Firebase.app().options);
    }
    final auth = FirebaseAuth.instanceFor(app: app);
    final cred = await auth
        .createUserWithEmailAndPassword(email: email, password: password)
        .timeout(_timeout);
    final uid = cred.user!.uid;
    await auth.signOut();
    return uid;
  }

  /// Devuelve null si se creó bien, o un mensaje de error.
  Future<String?> createUser({
    required String actor,
    required String username,
    required String password,
    required List<String> permissions,
    bool active = true,
  }) async {
    if (!await _actorIsAdmin()) return _onlyAdmin;
    final name = username.trim();
    if (CloudIds.usernameTooLong(name)) {
      return 'El usuario es muy largo (máximo ${CloudIds.maxUsernameBytes} caracteres).';
    }
    try {
      final aliasRef = _fs.collection('aliases').doc(CloudIds.hex(name));
      if ((await aliasRef.get().timeout(_timeout)).exists) {
        return 'Ese usuario ya existe';
      }
      final uid = await _createAuthAccount(CloudIds.email(name, 1), password);
      final profile = _profileMap(name, UserRole.user, permissions, active);
      final batch = _fs.batch();
      batch.set(_fs.collection('users').doc(uid), profile);
      batch.set(aliasRef, {'v': 1, 'uid': uid});
      await batch.commit().timeout(_timeout);
      await _db.upsertUserCache(SyncService.profileFromCloud(uid, profile));
      await AuditService.log(
          actor: actor,
          action: 'creó',
          entityType: 'Usuario',
          entityLabel: name);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } on TimeoutException {
      return _netError;
    } on FirebaseException catch (e) {
      return _cloudMessage(e);
    }
  }

  /// Si [newPassword] es null o vacío no se cambia la contraseña. Cambiar
  /// el nombre o la contraseña crea un acceso nuevo y deja inutilizable el
  /// anterior.
  Future<String?> updateUser(
    UserAccount user, {
    required String actor,
    required String newUsername,
    String? newPassword,
    required List<String> permissions,
    required bool active,
  }) async {
    if (!await _actorIsAdmin()) return _onlyAdmin;
    final name = newUsername.trim();
    if (CloudIds.usernameTooLong(name)) {
      return 'El usuario es muy largo (máximo ${CloudIds.maxUsernameBytes} caracteres).';
    }
    final renamed = CloudIds.hex(name) != CloudIds.hex(user.username);
    final newPass = newPassword ?? '';
    try {
      if (!renamed && newPass.isEmpty) {
        // Solo cambian permisos / estado / mayúsculas del nombre.
        await _fs.collection('users').doc(user.id).update({
          'username': name,
          'permissions': permissions,
          'active': active,
        });
        await _db.upsertUserCache(
            user.copyWith(username: name, permissions: permissions, active: active));
      } else {
        if (newPass.isEmpty) {
          return 'Al cambiar el nombre de usuario hay que escribir una '
              'contraseña nueva.';
        }
        final oldRef = _fs.collection('aliases').doc(CloudIds.hex(user.username));
        final newRef = _fs.collection('aliases').doc(CloudIds.hex(name));
        int version;
        if (renamed) {
          if ((await newRef.get().timeout(_timeout)).exists) {
            return 'Ese usuario ya existe';
          }
          version = 1;
        } else {
          final old = await oldRef.get().timeout(_timeout);
          version = ((old.data()?['v'] as num?)?.toInt() ?? 1) + 1;
        }
        final uid = await _createAuthAccount(CloudIds.email(name, version), newPass);
        final profile = _profileMap(name, user.role, permissions, active,
            createdAt: user.createdAt);
        final batch = _fs.batch();
        batch.set(_fs.collection('users').doc(uid), profile);
        batch.delete(_fs.collection('users').doc(user.id));
        batch.set(newRef, {'v': version, 'uid': uid});
        if (renamed) batch.delete(oldRef);
        await batch.commit().timeout(_timeout);
        await _db.deleteUser(user.id);
        await _db.upsertUserCache(SyncService.profileFromCloud(uid, profile));
      }
      await AuditService.log(
          actor: actor,
          action: 'editó permisos/datos de',
          entityType: 'Usuario',
          entityLabel: name);
      return null;
    } on FirebaseAuthException catch (e) {
      return _authMessage(e);
    } on TimeoutException {
      return _netError;
    } on FirebaseException catch (e) {
      return _cloudMessage(e);
    }
  }

  Future<void> deleteUser(UserAccount user, {required String actor}) async {
    if (!await _actorIsAdmin()) return;
    try {
      final batch = _fs.batch();
      batch.delete(_fs.collection('users').doc(user.id));
      batch.delete(_fs.collection('aliases').doc(CloudIds.hex(user.username)));
      await batch.commit().timeout(_timeout);
      await _db.deleteUser(user.id);
      await AuditService.log(
          actor: actor,
          action: 'eliminó',
          entityType: 'Usuario',
          entityLabel: user.username);
    } catch (_) {}
  }

  // --------------------------------- Mensajes ----------------------------

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Ese usuario ya existe en la nube.';
      case 'weak-password':
        return 'La contraseña es muy débil (mínimo 6 caracteres).';
      case 'network-request-failed':
        return _netError;
      case 'operation-not-allowed':
        return 'En Firebase falta activar el acceso por correo y contraseña.';
      default:
        return 'No se pudo completar (${e.code}).';
    }
  }

  String _cloudMessage(FirebaseException e) {
    if (e.code == 'unavailable') return _netError;
    if (e.code == 'permission-denied') {
      return 'La nube rechazó la operación (revisá las reglas de Firestore).';
    }
    return 'Error de la nube (${e.code}).';
  }
}
