import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/fuel_log.dart';
import '../models/mileage_log.dart';
import '../models/novelty.dart';
import '../models/tuc.dart';
import '../services/audit_service.dart';
import '../services/database_helper.dart';
import '../services/notification_service.dart';
import '../utils/formatters.dart';

/// Estado de los TUC y de sus cargas de combustible, kilometrajes y
/// novedades. Todo se guarda en SQLite; los permisos se validan en la
/// pantalla (botones) con AuthProvider.can().
class TucProvider extends ChangeNotifier {
  final _db = DatabaseHelper.instance;
  static const _uuid = Uuid();

  List<Tuc> _tucs = [];
  bool _loaded = false;
  String? _selectedId;

  final Map<String, List<FuelLog>> _fuel = {};
  final Map<String, List<MileageLog>> _mileage = {};
  final Map<String, List<Novelty>> _novelties = {};

  List<Tuc> get tucs => _tucs;
  bool get loaded => _loaded;
  String? get selectedId => _selectedId;

  Tuc? get selected {
    for (final t in _tucs) {
      if (t.id == _selectedId) return t;
    }
    return null;
  }

  List<FuelLog> fuelOf(String tucId) => _fuel[tucId] ?? const [];
  List<MileageLog> mileageOf(String tucId) => _mileage[tucId] ?? const [];
  List<Novelty> noveltiesOf(String tucId) => _novelties[tucId] ?? const [];

  void selectTuc(String? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    notifyListeners();
  }

  Future<void> load() async {
    _tucs = await _db.getTucs();
    if (_selectedId == null || !_tucs.any((t) => t.id == _selectedId)) {
      _selectedId = _tucs.isEmpty ? null : _tucs.first.id;
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> loadTuc(String tucId) async {
    _fuel[tucId] = await _db.getFuel(tucId);
    _mileage[tucId] = await _db.getMileage(tucId);
    _novelties[tucId] = await _db.getNovelties(tucId);
    notifyListeners();
  }

  // -------------------------------- TUC ---------------------------------

  /// Devuelve null si se guardó bien, o un mensaje de error.
  Future<String?> saveTuc({
    Tuc? existing,
    required String number,
    required String brand,
    required String actor,
  }) async {
    final n = number.trim();
    final b = brand.trim().toUpperCase();
    final dup = await _db.getTucByNumber(n);
    if (dup != null && dup.id != existing?.id) {
      return 'Ya existe el TUC $n';
    }
    if (existing == null) {
      final tuc = Tuc(
          id: _uuid.v4(), number: n, brand: b, createdBy: actor);
      await _db.insertTuc(tuc);
      await AuditService.log(
          actor: actor,
          action: 'agregó',
          entityType: 'TUC',
          entityLabel: tuc.label);
      _tucs = await _db.getTucs();
      _selectedId = tuc.id;
    } else {
      final updated = Tuc(
        id: existing.id,
        number: n,
        brand: b,
        createdAt: existing.createdAt,
        createdBy: existing.createdBy,
      );
      await _db.updateTuc(updated);
      await AuditService.log(
          actor: actor,
          action: 'editó',
          entityType: 'TUC',
          entityLabel: updated.label);
      _tucs = await _db.getTucs();
    }
    notifyListeners();
    return null;
  }

  Future<void> deleteTuc(Tuc tuc, {required String actor}) async {
    await _db.deleteTuc(tuc.id);
    _fuel.remove(tuc.id);
    _mileage.remove(tuc.id);
    _novelties.remove(tuc.id);
    await AuditService.log(
        actor: actor,
        action: 'eliminó (con todos sus datos)',
        entityType: 'TUC',
        entityLabel: tuc.label);
    await load();
  }

  String _labelOf(String tucId) {
    for (final t in _tucs) {
      if (t.id == tucId) return t.label;
    }
    return 'TUC';
  }

  // ----------------------------- Combustible ----------------------------

  Future<void> saveFuel({
    FuelLog? existing,
    required String tucId,
    required DateTime date,
    required double liters,
    required String surveyor,
    required String location,
    required String actor,
  }) async {
    final now = DateTime.now();
    if (existing == null) {
      await _db.insertFuel(FuelLog(
        id: _uuid.v4(),
        tucId: tucId,
        date: date,
        liters: liters,
        surveyor: surveyor.trim(),
        location: location.trim(),
        createdBy: actor,
        createdAt: now,
      ));
    } else {
      await _db.updateFuel(FuelLog(
        id: existing.id,
        tucId: tucId,
        date: date,
        liters: liters,
        surveyor: surveyor.trim(),
        location: location.trim(),
        createdBy: existing.createdBy,
        createdAt: existing.createdAt,
        updatedBy: actor,
        updatedAt: now,
      ));
    }
    await AuditService.log(
        actor: actor,
        action: existing == null ? 'cargó' : 'modificó',
        entityType: 'Combustible',
        entityLabel: '${_labelOf(tucId)} · ${fmtLiters(liters)}');
    await loadTuc(tucId);
  }

  Future<void> deleteFuel(FuelLog log, {required String actor}) async {
    await _db.deleteFuel(log.id);
    await AuditService.log(
        actor: actor,
        action: 'eliminó',
        entityType: 'Combustible',
        entityLabel: '${_labelOf(log.tucId)} · ${fmtLiters(log.liters)}');
    await loadTuc(log.tucId);
  }

  // ----------------------------- Kilometraje ----------------------------

  Future<void> saveMileage({
    MileageLog? existing,
    required String tucId,
    required DateTime date,
    required int km,
    required String surveyor,
    required String location,
    required String actor,
  }) async {
    final now = DateTime.now();
    if (existing == null) {
      await _db.insertMileage(MileageLog(
        id: _uuid.v4(),
        tucId: tucId,
        date: date,
        km: km,
        surveyor: surveyor.trim(),
        location: location.trim(),
        createdBy: actor,
        createdAt: now,
      ));
    } else {
      await _db.updateMileage(MileageLog(
        id: existing.id,
        tucId: tucId,
        date: date,
        km: km,
        surveyor: surveyor.trim(),
        location: location.trim(),
        createdBy: existing.createdBy,
        createdAt: existing.createdAt,
        updatedBy: actor,
        updatedAt: now,
      ));
    }
    await AuditService.log(
        actor: actor,
        action: existing == null ? 'cargó' : 'modificó',
        entityType: 'Kilometraje',
        entityLabel: '${_labelOf(tucId)} · ${fmtKm(km)}');
    await loadTuc(tucId);
  }

  Future<void> deleteMileage(MileageLog log, {required String actor}) async {
    await _db.deleteMileage(log.id);
    await AuditService.log(
        actor: actor,
        action: 'eliminó',
        entityType: 'Kilometraje',
        entityLabel: '${_labelOf(log.tucId)} · ${fmtKm(log.km)}');
    await loadTuc(log.tucId);
  }

  // ------------------------------ Novedades -----------------------------

  /// Guarda la novedad y devuelve lo que quedó registrado, para poder
  /// mostrar si el detalle resultó NUEVO o VIEJO.
  Future<Novelty> saveNovelty({
    Novelty? existing,
    required String tucId,
    required DateTime date,
    required String detail,
    required String surveyor,
    required String location,
    required String actor,
  }) async {
    final now = DateTime.now();
    final text = detail.trim();
    final others = await _db.getNovelties(tucId);
    final match = NoveltyMatcher.findSimilar(
      text,
      others,
      excludeId: existing?.id,
      before: existing?.createdAt,
    );
    final isRepeat = match != null;
    final firstId = match == null ? null : (match.firstId ?? match.id);

    final Novelty saved;
    if (existing == null) {
      saved = Novelty(
        id: _uuid.v4(),
        tucId: tucId,
        date: date,
        detail: text,
        surveyor: surveyor.trim(),
        location: location.trim(),
        isRepeat: isRepeat,
        firstId: firstId,
        createdBy: actor,
        createdAt: now,
      );
      await _db.insertNovelty(saved);
    } else {
      saved = Novelty(
        id: existing.id,
        tucId: tucId,
        date: date,
        detail: text,
        surveyor: surveyor.trim(),
        location: location.trim(),
        isRepeat: isRepeat,
        firstId: firstId,
        createdBy: existing.createdBy,
        createdAt: existing.createdAt,
        updatedBy: actor,
        updatedAt: now,
      );
      await _db.updateNovelty(saved);
    }
    await AuditService.log(
        actor: actor,
        action: existing == null ? 'registró novedad en' : 'modificó novedad de',
        entityType: 'Novedad',
        entityLabel: _labelOf(tucId));
    await loadTuc(tucId);
    if (existing == null) {
      unawaited(NotificationService.instance.notifyNoveltySaved(
        tucLabel: _labelOf(tucId),
        isRepeat: saved.isRepeat,
        detail: saved.detail,
      ));
    }
    return saved;
  }

  Future<void> deleteNovelty(Novelty n, {required String actor}) async {
    await _db.deleteNovelty(n.id);
    await AuditService.log(
        actor: actor,
        action: 'eliminó novedad de',
        entityType: 'Novedad',
        entityLabel: _labelOf(n.tucId));
    await loadTuc(n.tucId);
  }
}
