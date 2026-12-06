import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

/// Colores de acento para elegir.
class ThemeColorOption {
  final String name;
  final Color color;
  const ThemeColorOption(this.name, this.color);
}

/// Fuentes del sistema para elegir (no hace falta descargar nada).
class ThemeFontOption {
  final String name;
  final String? family;
  const ThemeFontOption(this.name, this.family);
}

const List<ThemeColorOption> kThemeColors = [
  ThemeColorOption('Azul', kSeedColor),
  ThemeColorOption('Verde', Color(0xFF2E7D32)),
  ThemeColorOption('Turquesa', Color(0xFF00796B)),
  ThemeColorOption('Naranja', Color(0xFFEF6C00)),
  ThemeColorOption('Rojo', Color(0xFFC62828)),
  ThemeColorOption('Violeta', Color(0xFF6A1B9A)),
  ThemeColorOption('Gris azulado', Color(0xFF455A64)),
];

const List<ThemeFontOption> kThemeFonts = [
  ThemeFontOption('Predeterminada', null),
  ThemeFontOption('Con serifa', 'serif'),
  ThemeFontOption('Condensada', 'sans-serif-condensed'),
  ThemeFontOption('Liviana', 'sans-serif-light'),
  ThemeFontOption('Monoespaciada', 'monospace'),
  ThemeFontOption('Informal', 'casual'),
  ThemeFontOption('Manuscrita', 'cursive'),
];

/// Tema, color, fuente y tamaño de letra. Se guardan en este celular.
class ThemeProvider extends ChangeNotifier {
  static const _kMode = 'theme_mode';
  static const _kColor = 'theme_color';
  static const _kFont = 'theme_font';
  static const _kScale = 'theme_scale';

  ThemeMode _mode = ThemeMode.system;
  int _colorIndex = 0;
  int _fontIndex = 0;
  double _scale = 1.0;

  ThemeMode get mode => _mode;
  int get colorIndex => _colorIndex;
  int get fontIndex => _fontIndex;
  double get scale => _scale;
  Color get seed => kThemeColors[_colorIndex].color;
  String? get fontFamily => kThemeFonts[_fontIndex].family;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final m = p.getString(_kMode);
      _mode = ThemeMode.values.firstWhere((e) => e.name == m,
          orElse: () => ThemeMode.system);
      _colorIndex = (p.getInt(_kColor) ?? 0).clamp(0, kThemeColors.length - 1);
      _fontIndex = (p.getInt(_kFont) ?? 0).clamp(0, kThemeFonts.length - 1);
      _scale = (p.getDouble(_kScale) ?? 1.0).clamp(0.85, 1.4);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setMode(ThemeMode m) async {
    _mode = m;
    notifyListeners();
    (await SharedPreferences.getInstance()).setString(_kMode, m.name);
  }

  Future<void> setColor(int i) async {
    _colorIndex = i;
    notifyListeners();
    (await SharedPreferences.getInstance()).setInt(_kColor, i);
  }

  Future<void> setFont(int i) async {
    _fontIndex = i;
    notifyListeners();
    (await SharedPreferences.getInstance()).setInt(_kFont, i);
  }

  Future<void> setScale(double v) async {
    _scale = v.clamp(0.85, 1.4);
    notifyListeners();
    (await SharedPreferences.getInstance()).setDouble(_kScale, _scale);
  }

  Future<void> reset() async {
    _mode = ThemeMode.system;
    _colorIndex = 0;
    _fontIndex = 0;
    _scale = 1.0;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.remove(_kMode);
    await p.remove(_kColor);
    await p.remove(_kFont);
    await p.remove(_kScale);
  }
}
