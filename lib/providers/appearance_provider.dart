import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../services/logo_store.dart';

/// Logos elegidos por el admin: el de inicio (login / configuración) y
/// el de la interfaz (barra superior).
class AppearanceProvider extends ChangeNotifier {
  Uint8List? _login;
  Uint8List? _interface;

  Uint8List? get loginLogo => _login;
  Uint8List? get interfaceLogo => _interface;

  Future<void> load() async {
    _login = await LogoStore.read(LogoSlot.login);
    _interface = await LogoStore.read(LogoSlot.interfaceTop);
    notifyListeners();
  }

  Future<void> setLogo(LogoSlot slot, Uint8List? bytes) async {
    await LogoStore.write(slot, bytes);
    if (slot == LogoSlot.login) {
      _login = bytes;
    } else {
      _interface = bytes;
    }
    notifyListeners();
  }
}
