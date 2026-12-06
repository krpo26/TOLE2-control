import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/auth_service.dart';
import 'auth/login_screen.dart';
import 'auth/setup_screen.dart';
import 'home_screen.dart';

/// Decide qué pantalla mostrar: configuración inicial (primer uso),
/// login o inicio. La sesión se resuelve UNA sola vez en initState.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _resolved = false;
  bool _needsSetup = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  Future<void> _resolve() async {
    try {
      // Primero la sesión guardada en el celular (sin internet).
      await context
          .read<AuthProvider>()
          .refresh()
          .timeout(const Duration(seconds: 8));
      if (!mounted) return;
      if (!context.read<AuthProvider>().isLoggedIn) {
        // Sin sesión: se consulta la nube para saber si falta crear el admin.
        _needsSetup = await AuthService.instance
            .needsSetup()
            .timeout(const Duration(seconds: 10));
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _resolved = true);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!_resolved) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (auth.isLoggedIn) return const HomeScreen();
    if (_needsSetup) {
      return SetupScreen(onCreated: () async {
        await context.read<AuthProvider>().refresh();
        if (mounted) setState(() => _needsSetup = false);
      });
    }
    return const LoginScreen();
  }
}
