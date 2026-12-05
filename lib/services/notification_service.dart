import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';
import 'database_helper.dart';

/// Tipos de aviso. Cada uno se puede encender/apagar. Los periódicos
/// tienen además su propia frecuencia de repetición y un umbral en días.
enum AlertType { newNovelty, noMileage, noFuel, oldNovelties }

extension AlertTypeX on AlertType {
  String get label {
    switch (this) {
      case AlertType.newNovelty:
        return 'Novedad registrada';
      case AlertType.noMileage:
        return 'Kilometraje sin actualizar';
      case AlertType.noFuel:
        return 'Combustible sin cargar';
      case AlertType.oldNovelties:
        return 'Novedades VIEJAS repetidas';
    }
  }

  String get description {
    switch (this) {
      case AlertType.newNovelty:
        return 'Aviso al instante cada vez que se registra una novedad, '
            'indicando si es NUEVA o VIEJA.';
      case AlertType.noMileage:
        return 'TUC que llevan varios días sin kilometraje cargado.';
      case AlertType.noFuel:
        return 'TUC que llevan varios días sin carga de combustible.';
      case AlertType.oldNovelties:
        return 'TUC con novedades VIEJAS (que se repiten) cargadas '
            'en los últimos días.';
    }
  }

  /// Se dispara en el momento (no tiene frecuencia de repetición).
  bool get immediate => this == AlertType.newNovelty;

  /// Usa un umbral en días.
  bool get hasThreshold => !immediate;

  int get defaultThresholdDays {
    switch (this) {
      case AlertType.noMileage:
        return 1;
      case AlertType.noFuel:
        return 2;
      default:
        return 1;
    }
  }
}

class AlertTypeConfig {
  final bool enabled;
  final int intervalMinutes;
  final int thresholdDays;
  const AlertTypeConfig({
    required this.enabled,
    required this.intervalMinutes,
    required this.thresholdDays,
  });
}

/// Notificaciones locales del sistema (Android/iOS).
///
/// VISUAL: cada aviso sale en la barra de estado (ícono blanco
/// `ic_stat_tuc`, texto de ticker) y como banner emergente (importancia
/// alta); se puede expandir para leer el texto completo.
///
/// SONIDO: por defecto suena el sonido de notificación del sistema. En
/// Android se puede elegir un audio propio (ver
/// notification_sound_service.dart). Android no permite cambiar el sonido
/// de un canal ya creado, así que cada cambio crea un canal nuevo (con un
/// número de versión en el id) y borra el viejo.
///
/// SEGUNDO PLANO: la tarea periódica (background_service.dart) llama a
/// [checkForCurrentUser] cada ~15 minutos aunque la app esté cerrada; cada
/// aviso solo se repite cuando pasó SU frecuencia.
class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  static const _kEnabledPrefix = 'alert_enabled_';
  static const _kIntervalPrefix = 'alert_interval_';
  static const _kThresholdPrefix = 'alert_threshold_';
  static const _kLastPrefix = 'alert_last_';

  static const _kSoundUriKey = 'alert_custom_sound_uri';
  static const _kSoundNameKey = 'alert_custom_sound_name';
  static const _kSoundVersionKey = 'alert_sound_channel_version';

  static const int kDefaultIntervalMinutes = 360;

  /// Frecuencias (en minutos) que se pueden elegir.
  static const List<int> kIntervalOptionsMinutes = [
    15, 30, 60, 120, 180, 360, 720, 1440, 4320, 10080,
  ];

  /// Umbrales (en días) que se pueden elegir.
  static const List<int> kThresholdOptionsDays = [1, 2, 3, 5, 7, 15, 30];

  final _plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin? get _androidImpl =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// [isBackground] = true cuando lo llama la tarea en segundo plano (sin
  /// pantalla): ahí no se puede pedir el permiso.
  Future<void> init({bool isBackground = false}) async {
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    try {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_tuc'),
        iOS: iosInit,
      ));
    } catch (_) {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: iosInit,
      ));
    }
    if (!isBackground) {
      await _androidImpl?.requestNotificationsPermission();
    }
    await _createChannel();
  }

  // ------------------------- Permiso (Android 13+) -------------------------

  Future<bool> areNotificationsEnabled() async {
    final impl = _androidImpl;
    if (impl == null) return true;
    try {
      return await impl.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> requestPermission() async {
    final impl = _androidImpl;
    if (impl == null) return true;
    try {
      await impl.requestNotificationsPermission();
    } catch (_) {}
    return areNotificationsEnabled();
  }

  // ----------------------------- Sonido propio -----------------------------

  AndroidNotificationSound? _soundFrom(SharedPreferences prefs) {
    final uri = prefs.getString(_kSoundUriKey);
    if (uri == null || uri.isEmpty) return null; // sonido del sistema
    return UriAndroidNotificationSound(uri);
  }

  String _channelId(int version) => 'tuc_alerts_v$version';

  Future<void> _createChannel() async {
    final impl = _androidImpl;
    if (impl == null) return;
    final prefs = await SharedPreferences.getInstance();
    final version = prefs.getInt(_kSoundVersionKey) ?? 1;
    await impl.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId(version),
        'Alertas de relevamiento',
        description: 'Avisos de novedades, kilometraje y combustible',
        importance: Importance.high,
        playSound: true,
        sound: _soundFrom(prefs),
      ),
    );
  }

  Future<String?> getCustomSoundUri() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kSoundUriKey);
  }

  /// Nombre del audio elegido, o null si se usa el sonido del sistema.
  Future<String?> getCustomSoundName() async {
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getString(_kSoundUriKey) ?? '').isEmpty) return null;
    return prefs.getString(_kSoundNameKey);
  }

  /// [uri] null = volver al sonido del sistema.
  Future<void> applyCustomSound({String? uri, String? displayName}) async {
    final prefs = await SharedPreferences.getInstance();
    final oldVersion = prefs.getInt(_kSoundVersionKey) ?? 1;
    await _androidImpl?.deleteNotificationChannel(_channelId(oldVersion));
    await prefs.setInt(_kSoundVersionKey, oldVersion + 1);
    if (uri == null || uri.isEmpty) {
      await prefs.remove(_kSoundUriKey);
      await prefs.remove(_kSoundNameKey);
    } else {
      await prefs.setString(_kSoundUriKey, uri);
      await prefs.setString(_kSoundNameKey, displayName ?? 'Sonido propio');
    }
    await _createChannel();
  }

  // ------------------------------ Configuración ------------------------------

  AlertTypeConfig _readConfig(SharedPreferences prefs, AlertType t) =>
      AlertTypeConfig(
        enabled: prefs.getBool('$_kEnabledPrefix${t.name}') ?? true,
        intervalMinutes:
            prefs.getInt('$_kIntervalPrefix${t.name}') ?? kDefaultIntervalMinutes,
        thresholdDays: prefs.getInt('$_kThresholdPrefix${t.name}') ??
            t.defaultThresholdDays,
      );

  Future<AlertTypeConfig> getConfig(AlertType t) async =>
      _readConfig(await SharedPreferences.getInstance(), t);

  Future<void> setConfig(AlertType t,
      {bool? enabled, int? intervalMinutes, int? thresholdDays}) async {
    final prefs = await SharedPreferences.getInstance();
    if (enabled != null) {
      await prefs.setBool('$_kEnabledPrefix${t.name}', enabled);
    }
    if (intervalMinutes != null) {
      await prefs.setInt('$_kIntervalPrefix${t.name}', intervalMinutes);
    }
    if (thresholdDays != null) {
      await prefs.setInt('$_kThresholdPrefix${t.name}', thresholdDays);
    }
  }

  // ------------------------- Mostrar notificaciones -------------------------

  Future<void> _display(int id, String title, String body) async {
    final prefs = await SharedPreferences.getInstance();
    final version = prefs.getInt(_kSoundVersionKey) ?? 1;
    final sound = _soundFrom(prefs);

    NotificationDetails details(String icon) => NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId(version),
            'Alertas de relevamiento',
            channelDescription:
                'Avisos de novedades, kilometraje y combustible',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            sound: sound,
            icon: icon,
            ticker: title,
            styleInformation: BigTextStyleInformation(body),
            category: AndroidNotificationCategory.reminder,
            visibility: NotificationVisibility.public,
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentSound: true,
          ),
        );

    try {
      await _plugin.show(id, title, body, details('ic_stat_tuc'));
    } on PlatformException {
      await _plugin.show(id, title, body, details('@mipmap/ic_launcher'));
    }
  }

  /// Notificación de prueba. Devuelve null si salió bien o un texto
  /// explicando qué pasó.
  Future<String?> showTest() async {
    final enabled = await requestPermission();
    if (!enabled) {
      return 'Las notificaciones están bloqueadas para esta app. Activalas '
          'en Ajustes del celular → Aplicaciones → esta app → Notificaciones.';
    }
    try {
      await _display(990001, 'Prueba de notificación',
          'Así se verá y sonará una alerta de la app.');
      return null;
    } catch (e) {
      return 'No se pudo mostrar la notificación: $e';
    }
  }

  /// Aviso inmediato al registrar una novedad (NUEVA o VIEJA).
  Future<void> notifyNoveltySaved({
    required String tucLabel,
    required bool isRepeat,
    required String detail,
  }) async {
    try {
      final cfg = await getConfig(AlertType.newNovelty);
      if (!cfg.enabled) return;
      if (!await areNotificationsEnabled()) return;
      await _display(
        3000 + DateTime.now().millisecondsSinceEpoch % 1000,
        isRepeat
            ? 'Novedad VIEJA · $tucLabel'
            : 'Novedad NUEVA · $tucLabel',
        detail,
      );
    } catch (_) {}
  }

  // ---------------------- Revisión periódica (2º plano) ----------------------

  /// Solo avisa si hay una sesión iniciada en el celular (los usuarios
  /// que cerraron sesión no reciben avisos).
  Future<void> checkForCurrentUser() async {
    final user = await AuthService.instance.currentUser();
    if (user == null) return;
    await checkAndNotifyIfDue();
  }

  Future<void> checkAndNotifyIfDue() async {
    try {
      if (!await areNotificationsEnabled()) return;
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      for (final type in AlertType.values) {
        if (type.immediate) continue;
        final cfg = _readConfig(prefs, type);
        if (!cfg.enabled) continue;
        final lastStr = prefs.getString('$_kLastPrefix${type.name}');
        final last = lastStr == null ? null : DateTime.tryParse(lastStr);
        if (last != null &&
            now.difference(last).inMinutes < cfg.intervalMinutes) {
          continue;
        }
        final lines = await _hitsFor(type, cfg.thresholdDays, now);
        if (lines.isEmpty) continue;
        final shown = lines.take(6).toList();
        final extra = lines.length - shown.length;
        final body = [
          ...shown,
          if (extra > 0) 'y $extra más…',
        ].join('\n');
        await _display(2000 + type.index, type.label, body);
        await prefs.setString('$_kLastPrefix${type.name}', now.toIso8601String());
      }
    } catch (_) {}
  }

  String _daysText(int days) => days == 1 ? '1 día' : '$days días';

  Future<List<String>> _hitsFor(
      AlertType type, int thresholdDays, DateTime now) async {
    final db = DatabaseHelper.instance;
    final tucs = await db.getTucs();
    final lines = <String>[];
    for (final t in tucs) {
      switch (type) {
        case AlertType.noMileage:
        case AlertType.noFuel:
          final DateTime? lastDate;
          if (type == AlertType.noMileage) {
            final l = await db.getMileage(t.id);
            lastDate = l.isEmpty ? null : l.first.date;
          } else {
            final l = await db.getFuel(t.id);
            lastDate = l.isEmpty ? null : l.first.date;
          }
          final ref = lastDate ?? t.createdAt;
          final days = now.difference(ref).inDays;
          if (days >= thresholdDays) {
            lines.add(lastDate == null
                ? '${t.label}: todavía sin cargas (${_daysText(days)})'
                : '${t.label}: hace ${_daysText(days)} sin cargar');
          }
          break;
        case AlertType.oldNovelties:
          final n = (await db.getNovelties(t.id))
              .where((x) =>
                  x.isRepeat && now.difference(x.date).inDays < thresholdDays)
              .length;
          if (n > 0) {
            lines.add('${t.label}: $n novedad${n == 1 ? '' : 'es'} VIEJA'
                '${n == 1 ? '' : 'S'}');
          }
          break;
        case AlertType.newNovelty:
          break;
      }
    }
    return lines;
  }
}
