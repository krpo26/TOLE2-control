import 'package:flutter/foundation.dart';

import '../models/user_account.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  UserAccount? _currentUser;

  UserAccount? get currentUser => _currentUser;
  String get username => _currentUser?.username ?? '';
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isLoggedIn => _currentUser != null;

  /// ¿Puede cargar/modificar esta área? El admin siempre; el usuario solo
  /// si el admin se lo habilitó.
  bool can(String permission) => _currentUser?.can(permission) ?? false;

  Future<void> refresh() async {
    _currentUser = await AuthService.instance.currentUser();
    notifyListeners();
  }

  /// Devuelve null si ingresó bien, o el mensaje de error.
  Future<String?> login(String username, String password) async {
    final error = await AuthService.instance.login(username, password);
    if (error == null) await refresh();
    return error;
  }

  Future<void> logout() async {
    await AuthService.instance.logout();
    _currentUser = null;
    notifyListeners();
  }
}
