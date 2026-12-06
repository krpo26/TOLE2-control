import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/appearance_provider.dart';

/// Dónde se muestra el logo.
enum AppLogoKind { login, interfaceTop }

/// Logo de la app: el que eligió el admin para ese lugar (inicio o
/// interfaz) o, si no eligió ninguno, el logo de fábrica (el escudo del
/// Parque Automotor en el ingreso).
class AppLogo extends StatelessWidget {
  final double height;
  final AppLogoKind kind;

  const AppLogo({super.key, this.height = 88, this.kind = AppLogoKind.login});

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<AppearanceProvider>();
    final bytes = kind == AppLogoKind.login
        ? appearance.loginLogo
        : appearance.interfaceLogo;
    if (bytes != null) {
      return Image.memory(bytes,
          height: height, fit: BoxFit.contain, gaplessPlayback: true);
    }
    // Logo de fábrica de la pantalla de ingreso: el escudo del Parque
    // Automotor. En la barra superior se mantiene el ícono simple.
    if (kind == AppLogoKind.login) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(height * 0.12),
        child: Image.asset('assets/images/logo_ingreso.jpg',
            height: height, width: height, fit: BoxFit.cover),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: height,
      height: height,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(height * 0.24),
      ),
      child: Icon(Icons.directions_bus_filled,
          size: height * 0.6, color: scheme.onPrimary),
    );
  }
}
