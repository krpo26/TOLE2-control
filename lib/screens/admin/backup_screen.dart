import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:convert';

import '../../providers/appearance_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/tuc_provider.dart';
import '../../services/backup_service.dart';
import '../../services/drive_backup_service.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';

/// Respaldo en Google Drive y exportación. Solo para el administrador.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _drive = DriveBackupService.instance;
  String? _email;
  DateTime? _lastUpload;
  DateTime? _lastPull;
  bool _busy = false;
  String _busyText = '';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final email = await _drive.adminEmail();
    final up = await _drive.lastUploadAt();
    final down = await _drive.lastPullAt();
    if (!mounted) return;
    setState(() {
      _email = email;
      _lastUpload = up;
      _lastPull = down;
    });
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Traduce los errores típicos de Google a un mensaje entendible.
  String _friendly(Object e) {
    final t = e.toString();
    if (t.contains('ApiException: 10') || t.contains('DEVELOPER_ERROR')) {
      return 'Google no reconoce esta app: falta registrar la huella SHA-1 '
          '(ver DRIVE.md, paso 2).';
    }
    if (t.contains('12500') || t.contains('sign_in_failed')) {
      return 'No se pudo iniciar sesión en Google: revisá la pantalla de '
          'consentimiento y los usuarios de prueba (ver DRIVE.md, paso 4).';
    }
    if (t.contains('accessNotConfigured') || t.contains('403')) {
      return 'La API de Google Drive no está habilitada (ver DRIVE.md, paso 3).';
    }
    if (t.contains('SocketException') || t.contains('ClientException')) {
      return 'Sin conexión a internet. Probá de nuevo cuando tengas señal.';
    }
    return 'Error: $t';
  }

  Future<void> _run(String text, Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _busyText = text;
    });
    try {
      await job();
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack(_friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
      await _refresh();
    }
  }

  Future<void> _chooseAccount() => _run('Abriendo cuentas de Google…', () async {
        final email = await _drive.chooseAccount();
        if (email == null) return;
        _snack('Cuenta conectada: $email');
        // Primer respaldo apenas se conecta.
        final ok = await BackupService.instance.backupToDrive();
        if (ok) _snack('Primer respaldo subido a $email');
      });

  Future<void> _uploadNow() => _run('Subiendo respaldo a Drive…', () async {
        final ok = await BackupService.instance.backupToDrive();
        _snack(ok
            ? 'Respaldo subido a Drive'
            : 'No se pudo subir. Probá elegir la cuenta de nuevo.');
      });

  Future<void> _disconnect() async {
    final ok = await confirmDialog(context,
        title: 'Desconectar Drive',
        message: 'La app deja de respaldar en $_email. No se borra nada de '
            'tu Drive.',
        confirmLabel: 'Desconectar');
    if (!ok) return;
    await _drive.disconnect();
    await _refresh();
  }

  Future<bool> _confirmReplace(String origin) => confirmDialog(
        context,
        title: 'Restaurar $origin',
        message: 'Se van a REEMPLAZAR todos los datos de este celular '
            '(TUC, cargas, novedades y usuarios) por los del respaldo. '
            'Después tenés que volver a ingresar.',
        confirmLabel: 'Restaurar',
        destructive: true,
      );

  /// Después de restaurar: vuelve al inicio y cierra la sesión, porque
  /// los usuarios pueden haber cambiado.
  Future<void> _afterRestore() async {
    final auth = context.read<AuthProvider>();
    final tp = context.read<TucProvider>();
    final appearance = context.read<AppearanceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((r) => r.isFirst);
    await tp.load();
    await appearance.load();
    await auth.logout();
    messenger.showSnackBar(const SnackBar(
        content: Text('Respaldo restaurado. Ingresá de nuevo.')));
  }

  Future<void> _restoreFromDrive() async {
    if (!await _confirmReplace('desde Drive')) return;
    await _run('Bajando respaldo de Drive…', () async {
      final r = await _drive.pullLatest();
      switch (r) {
        case DrivePullResult.updated:
          await _afterRestore();
          break;
        case DrivePullResult.notFound:
          _snack('No hay ningún respaldo en ese Drive todavía.');
          break;
        case DrivePullResult.notConfigured:
          _snack('Primero elegí la cuenta de Google Drive.');
          break;
        case DrivePullResult.failed:
          _snack('No se pudo conectar con Drive.');
          break;
      }
    });
  }

  Future<void> _restoreFromFile() async {
    final picked = await FilePicker.platform
        .pickFiles(type: FileType.any, withData: true);
    final bytes = picked?.files.single.bytes;
    if (bytes == null) return;
    if (!mounted) return;
    if (!await _confirmReplace('desde un archivo')) return;
    await _run('Restaurando…', () async {
      await BackupService.instance.restoreFromJsonString(utf8.decode(bytes));
      await _afterRestore();
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Respaldo y exportación')),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ---------------- Google Drive ----------------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const Icon(Icons.cloud_outlined),
                        const SizedBox(width: 10),
                        Text('Respaldo en Google Drive',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ]),
                      const SizedBox(height: 8),
                      Text(
                        'Elegí la cuenta de Google donde se guarda el respaldo. '
                        'Queda en una carpeta privada ("Relevamiento TUC - '
                        'Respaldo") que solo vos ves; la app no comparte nada '
                        'y solo accede a los archivos que ella misma crea. '
                        'Mientras abras la app como administrador, se sube '
                        'solo cada 15 minutos.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      if (_email != null) ...[
                        Text('Cuenta: $_email',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                            'Último respaldo subido: '
                            '${_lastUpload == null ? 'todavía no' : fmtDateTime(_lastUpload!)}',
                            style: Theme.of(context).textTheme.bodySmall),
                        if (_lastPull != null)
                          Text('Última restauración: ${fmtDateTime(_lastPull!)}',
                              style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 12),
                      ] else ...[
                        Text('Todavía no hay una cuenta conectada.',
                            style: TextStyle(color: scheme.outline)),
                        const SizedBox(height: 12),
                      ],
                      FilledButton.icon(
                        onPressed: _busy ? null : _chooseAccount,
                        icon: const Icon(Icons.account_circle_outlined),
                        label: Text(_email == null
                            ? 'Elegir cuenta de Google Drive'
                            : 'Cambiar cuenta de Google Drive'),
                      ),
                      if (_email != null) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _uploadNow,
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: const Text('Respaldar ahora'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _restoreFromDrive,
                          icon: const Icon(Icons.cloud_download_outlined),
                          label: const Text('Restaurar desde Drive'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _busy ? null : _disconnect,
                          child: const Text('Desconectar cuenta'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // ---------------- Exportación ----------------
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        const Icon(Icons.ios_share),
                        const SizedBox(width: 10),
                        Text('Exportar',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold)),
                      ]),
                      const SizedBox(height: 8),
                      Text(
                        'Se abre el menú "Compartir" del celular: ahí elegís '
                        'Drive, WhatsApp, mail o guardar en el celular.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _run('Armando planilla…',
                                BackupService.instance.shareCsv),
                        icon: const Icon(Icons.table_chart_outlined),
                        label: const Text('Exportar planilla (Excel / CSV)'),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: _busy
                            ? null
                            : () => _run('Armando respaldo…',
                                BackupService.instance.shareBackup),
                        icon: const Icon(Icons.save_alt),
                        label: const Text('Exportar respaldo (archivo)'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _restoreFromFile,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Restaurar desde un archivo'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black38,
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 16),
                          Text(_busyText),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
