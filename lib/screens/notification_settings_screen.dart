import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../services/notification_sound_service.dart';

String _intervalLabel(int minutes) {
  if (minutes < 60) return '$minutes minutos';
  if (minutes == 60) return '1 hora';
  if (minutes < 1440) return '${minutes ~/ 60} horas';
  if (minutes == 1440) return '1 día';
  return '${minutes ~/ 1440} días';
}

String _daysLabel(int d) => d == 1 ? '1 día' : '$d días';

/// Notificaciones de ESTE celular: qué avisos recibir, cada cuánto, y el
/// sonido. Funciona con la app cerrada (tarea en segundo plano).
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  final _svc = NotificationService.instance;
  Map<AlertType, AlertTypeConfig> _cfg = {};
  String? _soundName;
  bool _permOk = true;
  bool _loading = true;
  bool _soundBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cfg = <AlertType, AlertTypeConfig>{};
    for (final t in AlertType.values) {
      cfg[t] = await _svc.getConfig(t);
    }
    final name = await _svc.getCustomSoundName();
    final perm = await _svc.areNotificationsEnabled();
    if (!mounted) return;
    setState(() {
      _cfg = cfg;
      _soundName = name;
      _permOk = perm;
      _loading = false;
    });
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _update(AlertType t,
      {bool? enabled, int? interval, int? threshold}) async {
    await _svc.setConfig(t,
        enabled: enabled, intervalMinutes: interval, thresholdDays: threshold);
    final c = await _svc.getConfig(t);
    if (mounted) setState(() => _cfg[t] = c);
  }

  Future<void> _pickSound() async {
    setState(() => _soundBusy = true);
    try {
      final name = await NotificationSoundService.instance.pickAndApply();
      if (name != null) {
        _snack('Sonido elegido: $name');
        await _load();
      }
    } catch (e) {
      _snack(e.toString());
    } finally {
      if (mounted) setState(() => _soundBusy = false);
    }
  }

  Future<void> _resetSound() async {
    setState(() => _soundBusy = true);
    try {
      await NotificationSoundService.instance.reset();
      _snack('Se volvió al sonido del sistema.');
      await _load();
    } catch (e) {
      _snack('No se pudo restablecer el sonido.');
    } finally {
      if (mounted) setState(() => _soundBusy = false);
    }
  }

  Future<void> _test() async {
    final err = await _svc.showTest();
    if (err != null) _snack(err);
    await _load();
  }

  Widget _typeCard(AlertType t) {
    final c = _cfg[t]!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.label,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(t.description),
              value: c.enabled,
              onChanged: (v) => _update(t, enabled: v),
            ),
            if (c.enabled && t.hasThreshold) ...[
              Row(
                children: [
                  const Expanded(child: Text('Avisar a partir de')),
                  DropdownButton<int>(
                    value: NotificationService.kThresholdOptionsDays
                            .contains(c.thresholdDays)
                        ? c.thresholdDays
                        : NotificationService.kThresholdOptionsDays.first,
                    items: [
                      for (final d in NotificationService.kThresholdOptionsDays)
                        DropdownMenuItem(value: d, child: Text(_daysLabel(d))),
                    ],
                    onChanged: (v) => v == null ? null : _update(t, threshold: v),
                  ),
                ],
              ),
              Row(
                children: [
                  const Expanded(child: Text('Repetir cada')),
                  DropdownButton<int>(
                    value: NotificationService.kIntervalOptionsMinutes
                            .contains(c.intervalMinutes)
                        ? c.intervalMinutes
                        : NotificationService.kDefaultIntervalMinutes,
                    items: [
                      for (final m in NotificationService.kIntervalOptionsMinutes)
                        DropdownMenuItem(
                            value: m, child: Text(_intervalLabel(m))),
                    ],
                    onChanged: (v) =>
                        v == null ? null : _update(t, interval: v),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notificaciones')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!_permOk)
                  Card(
                    color: Theme.of(context).colorScheme.errorContainer,
                    child: ListTile(
                      leading: const Icon(Icons.notifications_off_outlined),
                      title: const Text('Las notificaciones están bloqueadas'),
                      subtitle: const Text(
                          'Activalas para recibir avisos con la app cerrada.'),
                      trailing: TextButton(
                        onPressed: () async {
                          await _svc.requestPermission();
                          await _load();
                        },
                        child: const Text('Activar'),
                      ),
                    ),
                  ),
                const Text(
                  'Los avisos llegan aunque la app esté cerrada: se ven en la '
                  'barra de arriba del celular y suenan. Son de este celular.',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 12),
                for (final t in AlertType.values) _typeCard(t),
                const SizedBox(height: 4),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Sonido de los avisos',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(_soundName == null
                            ? 'Sonido del sistema'
                            : 'Sonido propio: $_soundName'),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _soundBusy ? null : _pickSound,
                          icon: const Icon(Icons.music_note),
                          label: const Text('Elegir audio (MP3, M4A, OGG…)'),
                        ),
                        if (_soundName != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: _soundBusy ? null : _resetSound,
                            child: const Text('Volver al sonido del sistema'),
                          ),
                        ],
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _test,
                          icon: const Icon(Icons.notifications_active_outlined),
                          label: const Text('Probar notificación'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Si el celular no avisa con la app cerrada, entrá a Ajustes → '
                  'Aplicaciones → esta app → Batería y elegí "Sin restricciones": '
                  'algunos celulares frenan las tareas en segundo plano.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
    );
  }
}
