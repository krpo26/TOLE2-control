import 'package:flutter/foundation.dart';

import '../models/user_account.dart';
import '../services/auth_service.dart';
import '../services/sync_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider() {
    // Si el admin cambia mis permisos o me da de baja, se refleja solo.
    SyncService.instance.profileTick.addListener(_onProfileChanged);
  }

  UserAccount? _currentUser;

  void _onProfileChanged() {
    if (_currentUser != null) refresh();
  }

  UserAccount? get currentUser => _currentUser;
  String get username => _currentUser?.username ?? '';
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isLoggedIn => _currentUser != null;

  /// ¿Puede cargar/modificar esta área? El admin siempre; el usuario solo
  /// si el admin se lo habilitó.
  bool can(String permission) => _currentUser?.can(permission) ?? false;

  Future<void> refresh() async {
    _currentUser = await AuthService.instance.currentUser();
    final me = _currentUser;
    if (me != null) {
      await SyncService.instance.start(me);
    } else {
      await SyncService.instance.stop();
    }
    notifyListeners();
  }

  /// Devuelve null si ingresó bien, o el mensaje de error.
  Future<String?> login(String username, String password,
      {String adminCode = ''}) async {
    final error = await AuthService.instance
        .login(username, password, adminCode: adminCode);
    if (error == null) await refresh();
    return error;
  }

  Future<void> logout() async {
    await AuthService.instance.logout();
    _currentUser = null;
    notifyListeners();
  }
}
