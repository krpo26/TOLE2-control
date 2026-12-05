import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../utils/formatters.dart';
import 'database_helper.dart';
import 'drive_backup_service.dart';
import 'logo_store.dart';

const String _kBackupApp = 'relevamiento_tuc';

/// Nombre con fecha y hora: "respaldo TUC 2026-12-05 09-41.json".
String backupFileName([DateTime? when]) {
  final d = when ?? DateTime.now();
  return 'respaldo TUC ${DateFormat('yyyy-MM-dd HH-mm').format(d)}.json';
}

/// Respaldo completo de la base (JSON) y exportación a planilla (CSV,
/// se abre con Excel o Google Sheets). Solo el admin llega a estas
/// funciones desde la app.
class BackupService {
  BackupService._internal();
  static final BackupService instance = BackupService._internal();

  // ------------------------------- JSON --------------------------------

  Future<String> buildBackupJson() async {
    final tables = await DatabaseHelper.instance.exportAllTables();
    return const JsonEncoder.withIndent(' ').convert({
      'app': _kBackupApp,
      'version': 1,
      'created_at': DateTime.now().toIso8601String(),
      'tables': tables,
      'logos': await LogoStore.exportBase64(),
    });
  }

  /// Valida y aplica un respaldo, reemplazando todos los datos.
  /// Lanza [FormatException] con un mensaje claro si no sirve.
  Future<void> restoreFromJsonString(String source) async {
    final dynamic decoded;
    try {
      decoded = jsonDecode(source);
    } catch (_) {
      throw const FormatException('El archivo no es un respaldo válido.');
    }
    if (decoded is! Map || decoded['app'] != _kBackupApp) {
      throw const FormatException(
          'El archivo no es un respaldo de Relevamiento TUC.');
    }
    final tables = decoded['tables'];
    if (tables is! Map) {
      throw const FormatException('El respaldo está incompleto.');
    }
    final users = tables['users'];
    final hasAdmin = users is List &&
        users.any((u) => u is Map && u['role'] == 'admin');
    if (!hasAdmin) {
      throw const FormatException(
          'El respaldo no tiene un administrador; no se puede restaurar.');
    }
    try {
      await DatabaseHelper.instance
          .replaceAllTables(Map<String, dynamic>.from(tables));
    } catch (_) {
      throw const FormatException(
          'No se pudo restaurar: el respaldo está dañado. No se cambió nada.');
    }
    final logos = decoded['logos'];
    if (logos is Map) await LogoStore.importBase64(logos);
  }

  /// Sube un respaldo nuevo al Drive del admin.
  Future<bool> backupToDrive() async =>
      DriveBackupService.instance.uploadBackup(await buildBackupJson());

  // -------------------------------- CSV --------------------------------

  String _cell(Object? v) {
    final s = (v ?? '').toString();
    if (s.contains(';') ||
        s.contains('"') ||
        s.contains('\n') ||
        s.contains('\r')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  String _num(num n) => n.toString().replaceAll('.', ',');

  /// Planilla con TODO (combustible, kilometraje y novedades de todos
  /// los TUC). Separador ";" y coma decimal, para Excel en español.
  Future<String> buildCsv() async {
    final db = DatabaseHelper.instance;
    final sb = StringBuffer('\uFEFF'); // para que Excel lea las tildes
    sb.writeln([
      'TUC',
      'Tipo',
      'Fecha',
      'Relevó',
      'Dónde',
      'Litros',
      'Kilometraje',
      'Detalle',
      'Estado',
      'Cargado por',
    ].join(';'));

    for (final t in await db.getTucs()) {
      final label = t.label;
      for (final l in await db.getFuel(t.id)) {
        sb.writeln([
          label, 'Combustible', fmtDateTime(l.date), l.surveyor, l.location,
          _num(l.liters), '', '', '', l.createdBy,
        ].map(_cell).join(';'));
      }
      for (final l in await db.getMileage(t.id)) {
        sb.writeln([
          label, 'Kilometraje', fmtDateTime(l.date), l.surveyor, l.location,
          '', l.km, '', '', l.createdBy,
        ].map(_cell).join(';'));
      }
      final novelties = await db.getNovelties(t.id);
      for (final n in novelties) {
        sb.writeln([
          label, 'Novedad', fmtDateTime(n.date), n.surveyor, n.location,
          '', '', n.detail, n.isRepeat ? 'VIEJO' : 'NUEVO', n.createdBy,
        ].map(_cell).join(';'));
      }
    }
    return sb.toString();
  }

  // ----------------------------- Compartir -----------------------------

  Future<void> _shareText(String fileName, String content, String mime) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(content, flush: true);
    await Share.shareXFiles([XFile(file.path, mimeType: mime)],
        subject: fileName);
  }

  /// Abre el menú "Compartir" (Drive, WhatsApp, mail, etc.) con el respaldo.
  Future<void> shareBackup() async => _shareText(
      backupFileName(), await buildBackupJson(), 'application/json');

  /// Abre el menú "Compartir" con la planilla.
  Future<void> shareCsv() async {
    final name =
        'planilla TUC ${DateFormat('yyyy-MM-dd HH-mm').format(DateTime.now())}.csv';
    await _shareText(name, await buildCsv(), 'text/csv');
  }
}
