import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/fuel_log.dart';
import '../models/base_check.dart';
import '../models/handover.dart';
import '../services/sync_service.dart';
import '../utils/quota.dart';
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

  TucProvider() {
    SyncService.instance.changeTick.addListener(_onCloudChange);
  }

  List<Tuc> _tucs = [];
  bool _loaded = false;
  String? _selectedId;

  final Map<String, List<FuelLog>> _fuel = {};
  final Map<String, List<MileageLog>> _mileage = {};
  final Map<String, List<Novelty>> _novelties = {};
  final Map<String, List<Handover>> _handovers = {};
  final Map<String, List<BaseCheck>> _baseChecks = {};
  List<Handover> _openHandovers = [];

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

  List<BaseCheck> baseChecksOf(String tucId) => _baseChecks[tucId] ?? const [];

  /// Un TUC está en base cuando nadie se hizo cargo de él (sin relevo abierto).
  bool isInBase(String tucId) => openHandoverOf(tucId) == null;

  List<Handover> handoversOf(String tucId) => _handovers[tucId] ?? const [];

  /// Último relevo del TUC (el abierto, o el más reciente si ya se dejó).
  /// De ahí salen el kilometraje y el combustible de inicio.
  Handover? latestHandoverOf(String tucId) {
    final list = handoversOf(tucId);
    return list.isEmpty ? null : list.first;
  }

  /// Relevo abierto de ese TUC (alguien está a cargo), si hay.
  Handover? openHandoverOf(String tucId) {
    for (final h in _openHandovers) {
      if (h.tucId == tucId) return h;
    }
    return null;
  }

  /// TUC del que está a cargo [username] ahora mismo, si hay alguno.
  Handover? myOpenHandover(String username) {
    for (final h in _openHandovers) {
      if (h.createdBy == username) return h;
    }
    return null;
  }

  /// ¿Está bloqueada la carga en [tucId]? Pasa cuando el usuario está a
  /// cargo de OTRO TUC: hasta que lo deje solo puede ver este. El
  /// administrador no tiene este bloqueo.
  bool isLockedFor(String tucId,
      {required String username, required bool isAdmin}) {
    if (isAdmin) return false;
    final mine = myOpenHandover(username);
    return mine != null && mine.tucId != tucId;
  }

  String labelOfTuc(String tucId) => _labelOf(tucId);

  /// Llegaron datos nuevos de la nube: se recargan las listas.
  Future<void> _onCloudChange() async {
    final ids = {
      ..._fuel.keys,
      ..._mileage.keys,
      ..._novelties.keys,
      ..._handovers.keys,
      ..._baseChecks.keys,
    };
    await load();
    for (final id in ids) {
      if (_tucs.any((t) => t.id == id)) await loadTuc(id);
    }
  }

  void selectTuc(String? id) {
    if (_selectedId == id) return;
    _selectedId = id;
    notifyListeners();
  }

  Future<void> load() async {
    _tucs = await _db.getTucs();
    _openHandovers = await _db.getOpenHandovers();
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
    _handovers[tucId] = await _db.getHandovers(tucId);
    _baseChecks[tucId] = await _db.getBaseChecks(tucId);
    _openHandovers = await _db.getOpenHandovers();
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
        monthlyLimit: existing.monthlyLimit,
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

  // ---------------------------- Control en base --------------------------

  /// Guarda un control en base. El kilometraje también queda como registro
  /// de kilometraje (mismo id). Las novedades se guardan siempre: sirven
  /// para ver si se repiten.
  Future<void> saveBaseCheck({
    BaseCheck? existing,
    required String tucId,
    required DateTime date,
    required int km,
    required String oil,
    required String fuel,
    required String novelty,
    required String actor,
  }) async {
    final now = DateTime.now();
    final id = existing?.id ?? _uuid.v4();
    final check = BaseCheck(
      id: id,
      tucId: tucId,
      date: date,
      km: km,
      oil: oil,
      fuel: fuel,
      novelty: novelty.trim(),
      createdBy: existing?.createdBy ?? actor,
      createdAt: existing?.createdAt ?? now,
      updatedBy: existing == null ? null : actor,
      updatedAt: existing == null ? null : now,
    );
    if (existing == null) {
      await _db.insertBaseCheck(check);
    } else {
      await _db.updateBaseCheck(check);
    }
    final twinExists = (await _db.getMileage(tucId)).any((m) => m.id == id);
    final m = MileageLog(
      id: id,
      tucId: tucId,
      date: date,
      km: km,
      surveyor: actor,
      location: 'Base',
      createdBy: existing?.createdBy ?? actor,
      createdAt: existing?.createdAt ?? now,
      updatedBy: existing == null ? null : actor,
      updatedAt: existing == null ? null : now,
    );
    if (twinExists) {
      await _db.updateMileage(m);
    } else {
      await _db.insertMileage(m);
    }
    await AuditService.log(
        actor: actor,
        action: existing == null ? 'controló en base' : 'modificó control en base de',
        entityType: 'Control en base',
        entityLabel: '${_labelOf(tucId)} · ${fmtKm(km)}');
    await loadTuc(tucId);
  }

  Future<void> deleteBaseCheck(BaseCheck c, {required String actor}) async {
    await _db.deleteBaseCheck(c.id);
    if ((await _db.getMileage(c.tucId)).any((m) => m.id == c.id)) {
      await _db.deleteMileage(c.id);
    }
    await AuditService.log(
        actor: actor,
        action: 'eliminó control en base de',
        entityType: 'Control en base',
        entityLabel: _labelOf(c.tucId));
    await loadTuc(c.tucId);
  }

  /// Tope mensual de litros del TUC (null = sin tope).
  double? monthlyLimitOf(String tucId) {
    for (final t in _tucs) {
      if (t.id == tucId) return t.monthlyLimit;
    }
    return null;
  }

  /// Litros cargados en el mes de [month] a ese TUC.
  double fuelMonthTotal(String tucId, DateTime month, {String? excludeId}) =>
      monthTotal(fuelOf(tucId), month, excludeId: excludeId);

  /// El administrador define el tope mensual ([limit] null = sin tope),
  /// para este TUC o para todos.
  Future<void> setMonthlyLimit({
    required Tuc tuc,
    required double? limit,
    bool applyToAll = false,
    required String actor,
  }) async {
    final targets = applyToAll ? List<Tuc>.of(_tucs) : [tuc];
    for (final t in targets) {
      await _db.updateTuc(t.withLimit(limit));
    }
    await AuditService.log(
        actor: actor,
        action: limit == null
            ? 'quitó el tope mensual de'
            : 'fijó el tope mensual (${fmtLiters(limit)}) de',
        entityType: 'TUC',
        entityLabel: applyToAll ? 'todos los TUC' : tuc.label);
    _tucs = await _db.getTucs();
    notifyListeners();
  }

  Future<void> deleteTuc(Tuc tuc, {required String actor}) async {
    await _db.deleteTuc(tuc.id);
    _fuel.remove(tuc.id);
    _mileage.remove(tuc.id);
    _novelties.remove(tuc.id);
    _handovers.remove(tuc.id);
    _baseChecks.remove(tuc.id);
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

  // ------------------------- Relevo (ingreso / egreso) ------------------

  /// Ingreso: [actor] se hace cargo del TUC y releva a [relievedPerson].
  /// Si estabas a cargo de otro TUC, se deja solo. Si el TUC tenía un
  /// relevo abierto de otra persona, queda cerrado.
  /// Devuelve null si salió bien, o un mensaje de error.
  Future<String?> takeCharge({
    required String tucId,
    required String actor,
    required String surveyor,
    required String relievedPerson,
    required String location,
    required int startKm,
    String? fuelLevel,
    double? fuelLiters,
  }) async {
    _openHandovers = await _db.getOpenHandovers();
    final mine = myOpenHandover(actor);
    if (mine != null && mine.tucId == tucId) {
      return 'Ya estás a cargo de este TUC.';
    }
    final now = DateTime.now();
    // Al pasar a otro TUC se deja automáticamente el anterior.
    if (mine != null) {
      await _db.updateHandover(mine.closed(at: now, by: actor));
      await AuditService.log(
          actor: actor,
          action: 'dejó (al pasar a otro TUC)',
          entityType: 'Relevo',
          entityLabel: _labelOf(mine.tucId));
    }
    final prev = openHandoverOf(tucId);
    if (prev != null) {
      await _db.updateHandover(prev.closed(at: now, by: actor));
    }
    await _db.insertHandover(Handover(
      id: _uuid.v4(),
      tucId: tucId,
      takenAt: now,
      surveyor: surveyor.trim(),
      relievedPerson: relievedPerson.trim(),
      location: location.trim(),
      startKm: startKm,
      startFuelLevel: fuelLevel,
      startFuelLiters: fuelLiters,
      createdBy: actor,
    ));
    await AuditService.log(
        actor: actor,
        action: 'se hizo cargo de (relevó a ${relievedPerson.trim()})',
        entityType: 'Relevo',
        entityLabel: '${_labelOf(tucId)} · ${fmtKm(startKm)}');
    if (mine != null) await loadTuc(mine.tucId);
    await loadTuc(tucId);
    return null;
  }

  /// Egreso: se deja el TUC. Desde ahí se puede ver, controlar o hacerse
  /// cargo de otro.
  Future<void> leaveCharge(
    Handover h, {
    required String actor,
    int? endKm,
    String? fuelLevel,
    double? fuelLiters,
  }) async {
    await _db.updateHandover(h.closed(
      at: DateTime.now(),
      by: actor,
      endKm: endKm,
      endFuelLevel: fuelLevel,
      endFuelLiters: fuelLiters,
    ));
    await AuditService.log(
        actor: actor,
        action: 'dejó',
        entityType: 'Relevo',
        entityLabel: _labelOf(h.tucId) +
            (endKm == null ? '' : ' · ${fmtKm(endKm)}'));
    await loadTuc(h.tucId);
  }

  // ----------------------------- Combustible ----------------------------

  /// Nombre de quien está a cargo del TUC (a quien queda registrada la
  /// carga). Si nadie se hizo cargo, [fallback].
  String responsibleFor(String tucId, {String fallback = ''}) {
    final open = openHandoverOf(tucId);
    if (open != null && open.surveyor.trim().isNotEmpty) return open.surveyor;
    return fallback;
  }

  String locationFor(String tucId, {String fallback = ''}) {
    final open = openHandoverOf(tucId);
    if (open != null && open.location.trim().isNotEmpty) return open.location;
    return fallback;
  }

  /// Carga de combustible con kilometraje y estación. El kilometraje
  /// también queda como registro de kilometraje (mismo id) para que las
  /// alertas y el recorrido sigan funcionando.
  Future<void> saveFuel({
    FuelLog? existing,
    required String tucId,
    required DateTime date,
    required double liters,
    int? km,
    String station = '',
    required String surveyor,
    required String location,
    required String actor,
  }) async {
    final now = DateTime.now();
    final id = existing?.id ?? _uuid.v4();
    final log = FuelLog(
      id: id,
      tucId: tucId,
      date: date,
      liters: liters,
      km: km,
      station: station.trim(),
      surveyor: surveyor.trim(),
      location: location.trim(),
      createdBy: existing?.createdBy ?? actor,
      createdAt: existing?.createdAt ?? now,
      updatedBy: existing == null ? null : actor,
      updatedAt: existing == null ? null : now,
    );
    if (existing == null) {
      await _db.insertFuel(log);
    } else {
      await _db.updateFuel(log);
    }
    final twinExists = (await _db.getMileage(tucId)).any((m) => m.id == id);
    if (km != null) {
      final m = MileageLog(
        id: id,
        tucId: tucId,
        date: date,
        km: km,
        surveyor: surveyor.trim(),
        location: location.trim(),
        createdBy: existing?.createdBy ?? actor,
        createdAt: existing?.createdAt ?? now,
        updatedBy: existing == null ? null : actor,
        updatedAt: existing == null ? null : now,
      );
      if (twinExists) {
        await _db.updateMileage(m);
      } else {
        await _db.insertMileage(m);
      }
    } else if (twinExists) {
      await _db.deleteMileage(id);
    }
    await AuditService.log(
        actor: actor,
        action: existing == null ? 'cargó' : 'modificó',
        entityType: 'Combustible',
        entityLabel: '${_labelOf(tucId)} · ${fmtLiters(liters)}'
            '${km == null ? '' : ' · ${fmtKm(km)}'}');
    await loadTuc(tucId);
  }

  Future<void> deleteFuel(FuelLog log, {required String actor}) async {
    await _db.deleteFuel(log.id);
    if ((await _db.getMileage(log.tucId)).any((m) => m.id == log.id)) {
      await _db.deleteMileage(log.id);
    }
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

  /// Guarda la novedad y devuelve lo que quedó registrado. Si ya existe un
  /// detalle igual o muy parecido en ese TUC NO se guarda (no se permiten
  /// repetidos) y devuelve null.
  Future<Novelty?> saveNovelty({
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
    final dup = NoveltyMatcher.findDuplicate(text, others, editing: existing);
    if (dup != null) return null;

    final Novelty saved;
    if (existing == null) {
      saved = Novelty(
        id: _uuid.v4(),
        tucId: tucId,
        date: date,
        detail: text,
        surveyor: surveyor.trim(),
        location: location.trim(),
        createdBy: actor,
        createdAt: now,
      );
      await _db.insertNovelty(saved);
    } else {
      // Las novedades viejas ya marcadas como repetidas conservan su marca.
      saved = Novelty(
        id: existing.id,
        tucId: tucId,
        date: date,
        detail: text,
        surveyor: surveyor.trim(),
        location: location.trim(),
        isRepeat: existing.isRepeat,
        firstId: existing.firstId,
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
        isRepeat: false,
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
