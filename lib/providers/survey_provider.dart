import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/database_helper.dart';

/// Datos del relevamiento en curso: quién releva y dónde. Se completan
/// una vez arriba de la pantalla y se proponen en cada carga (se pueden
/// cambiar en cada registro).
class SurveyProvider extends ChangeNotifier {
  static const _kSurveyor = 'survey_surveyor';
  static const _kLocation = 'survey_location';

  String _surveyor = '';
  String _location = '';
  bool _loaded = false;

  String get surveyor => _surveyor;
  String get location => _location;
  bool get loaded => _loaded;

  Future<void> load(String defaultSurveyor) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _surveyor = prefs.getString(_kSurveyor) ?? '';
      _location = prefs.getString(_kLocation) ?? '';
    } catch (_) {}
    if (_surveyor.trim().isEmpty) _surveyor = defaultSurveyor;
    _loaded = true;
    notifyListeners();
  }

  Future<void> update({String? surveyor, String? location}) async {
    if (surveyor != null) _surveyor = surveyor;
    if (location != null) _location = location;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kSurveyor, _surveyor);
      await prefs.setString(_kLocation, _location);
    } catch (_) {}
  }

  Future<List<String>> recentLocations() =>
      DatabaseHelper.instance.getRecentLocations();
}
