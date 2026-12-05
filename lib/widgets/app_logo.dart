import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/appearance_provider.dart';

/// Dónde se muestra el logo.
enum AppLogoKind { login, interfaceTop }

/// Logo de la app: el que eligió el admin para ese lugar (inicio o
/// interfaz) o, si no eligió ninguno, el logo de fábrica.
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
