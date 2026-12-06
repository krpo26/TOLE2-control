import 'package:flutter/material.dart';

const Color kSeedColor = Color(0xFF1565C0);

/// Verde = NUEVO, naranja = VIEJO (novedades).
const Color kNewColor = Color(0xFF2E7D32);
const Color kOldColor = Color(0xFFEF6C00);

ThemeData buildAppTheme(
  Brightness brightness, {
  Color seed = kSeedColor,
  String? fontFamily,
}) {
  return ThemeData(
    colorSchemeSeed: seed,
    brightness: brightness,
    useMaterial3: true,
    fontFamily: fontFamily,
    appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
