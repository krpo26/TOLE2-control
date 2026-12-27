import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_account.dart';
import 'database_helper.dart';

/// Estado de la sincronización, para mostrar en pantalla.
class SyncInfo {
  final int pending;
  final String? error;
  final DateTime? lastOk;
  final bool running;
  final bool active;

  const SyncInfo({
    this.pending = 0,
    this.error,
    this.lastOk,
    this.running = false,
    this.active = false,
  });

  String get label {
    if (!active) return 'Nube sin conectar';
    if (error != null) return error!;
    if (running) return 'Sincronizando…';
    if (pending > 0) return '$pending cambio(s) esperando conexión';
    return 'Todo sincronizado';
  }
}

class _Failed {
  final String table;
  final Map<String, Object?> data;
  _Failed(this.table, this.data);
}

/// Sincroniza la base local (SQLite) con la nube (Firestore).
///
/// - Lo que se carga en el celular se guarda primero en SQLite (funciona
///   sin señal) y se sube apenas hay conexión.
/// - Lo que cargan los demás celulares (y el admin) llega en vivo y se
///   guarda en SQLite; la app se actualiza sola.
/// - Cada fila tiene su id: si dos celulares cambian lo mismo, queda lo
///   último que se subió.
class SyncService {
  SyncService._() {
    DatabaseHelper.onLocalChange = kick;
  }
  static final SyncService instance = SyncService._();

  final _db = DatabaseHelper.instance;

  /// Sube cada vez que llegaron datos nuevos de la nube.
  final ValueNotifier<int> changeTick = ValueNotifier<int>(0);

  /// Sube cada vez que cambió el perfil de un usuario (permisos, baja).
  final ValueNotifier<int> profileTick = ValueNotifier<int>(0);

  final ValueNotifier<SyncInfo> info = ValueNotifier<SyncInfo>(const SyncInfo());

  static const _timeout = Duration(seconds: 12);
  static const _dataTables = [
    'tucs',
    'handovers',
    'fuel_logs',
    'mileage_logs',
    'novelties',
    'base_checks',
  ];

  FirebaseFirestore get _fs => FirebaseFirestore.instance;

  final List<StreamSubscription<dynamic>> _subs = [];
  final Map<String, _Failed> _failed = {};
  Future<void> _chain = Future<void>.value();
  Timer? _debounce;
  Timer? _periodic;
  bool _pushing = false;
  String? _uid;
  DateTime? _lastOk;

  bool get isActive => _uid != null;

  // ------------------------------ Ciclo de vida --------------------------

  Future<void> start(UserAccount me) async {
    if (_uid == me.id) return;
    await stop();
    if (FirebaseAuth.instance.currentUser == null) {
      _publish(
          active: false,
          error: 'La sesión de la nube venció: cerrá sesión y volvé a ingresar.');
      return;
    }
    _uid = me.id;
    for (final t in _dataTables) {
      _subs.add(_fs.collection(t).snapshots().listen(
            (snap) => _work(() => _applyChanges(t, snap)),
            onError: _onError,
          ));
    }
    if (me.isAdmin) {
      _subs.add(_fs.collection('users').snapshots().listen(
            (snap) => _work(() => _applyUsers(snap)),
            onError: _onError,
          ));
      _subs.add(_fs
          .collection('audit_logs')
          .orderBy('date', descending: true)
          .limit(500)
          .snapshots()
          .listen(
            (snap) => _work(() => _applyChanges('audit_logs', snap,
                allowDelete: false)),
            onError: _onError,
          ));
    } else {
      _subs.add(_fs.collection('users').doc(me.id).snapshots().listen(
            (doc) => _work(() => _applyOwnProfile(me.id, doc)),
            onError: _onError,
          ));
    }
    _periodic = Timer.periodic(const Duration(seconds: 45), (_) => push());
    await _publish(active: true);
    unawaited(push());
  }

  Future<void> stop() async {
    _debounce?.cancel();
    _periodic?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _failed.clear();
    _uid = null;
    info.value = const SyncInfo();
  }

  /// Marca todo lo local para subirlo a la nube (primer uso del admin o
  /// después de restaurar un respaldo). Devuelve cuántos registros.
  Future<int> uploadAllLocal() async {
    final n = await _db.enqueueAllLocal();
    kick();
    return n;
  }

  void kick() {
    if (_uid == null) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), () => push());
  }

  // --------------------------------- Subida ------------------------------

  Future<void> push() async {
    if (_uid == null || _pushing) return;
    if (FirebaseAuth.instance.currentUser == null) return;
    _pushing = true;
    String? error;
    try {
      final queue = await _db.pendingQueue();
      if (queue.isEmpty) return;
      await _publish(running: true);
      // Solo importa el último movimiento de cada fila.
      final last = <String, Map<String, Object?>>{};
      for (final q in queue) {
        last['${q['tbl']}|${q['rid']}'] = q;
      }
      final entries = last.values.toList()
        ..sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
      var done = 0;
      for (final q in entries) {
        final id = q['id'] as int;
        final tbl = q['tbl'] as String;
        final rid = q['rid'] as String;
        final ref = _fs.collection(tbl).doc(rid);
        try {
          if (q['op'] == 'del') {
            await ref.delete().timeout(_timeout);
          } else {
            final row = await _db.getRow(tbl, rid);
            if (row != null) {
              await ref
                  .set(<String, Object?>{
                    ...row,
                    '_ts': FieldValue.serverTimestamp(),
                  })
                  .timeout(_timeout);
            }
          }
          done = id;
        } on TimeoutException {
          error = null; // sin conexión: queda en cola
          break;
        } on FirebaseException catch (e) {
          if (e.code == 'permission-denied') {
            // Sin permiso para ese cambio: se descarta para no trabar la cola.
            error = 'Algunos cambios no se guardaron en la nube: sin permiso.';
            done = id;
            continue;
          }
          if (e.code != 'unavailable') error = _message(e);
          break;
        }
      }
      if (done > 0) await _db.deleteQueueUpTo(done);
      if (error == null && done > 0) _lastOk = DateTime.now();
    } catch (e) {
      error = _message(e);
    } finally {
      _pushing = false;
      await _publish(error: error);
    }
  }

  // --------------------------------- Bajada ------------------------------

  void _work(Future<void> Function() f) {
    _chain = _chain.then((_) => f()).catchError((Object _) {});
  }

  void _onError(Object e) {
    _publish(error: _message(e));
  }

  Map<String, Object?> _clean(Map<String, dynamic> raw, String id) {
    final data = Map<String, Object?>.from(raw);
    data.remove('_ts');
    data['id'] = id;
    return data;
  }

  Future<void> _applyChanges(
    String table,
    QuerySnapshot<Map<String, dynamic>> snap, {
    bool allowDelete = true,
  }) async {
    final pending = await _db.pendingIds(table);
    var changed = false;
    for (final c in snap.docChanges) {
      final id = c.doc.id;
      if (pending.contains(id)) continue; // lo local sin subir manda
      if (c.type == DocumentChangeType.removed) {
        if (allowDelete) {
          await _db.applyRemoteDelete(table, id);
          changed = true;
        }
        continue;
      }
      if (c.doc.metadata.hasPendingWrites) continue; // eco de lo propio
      final data = _clean(c.doc.data() ?? const {}, id);
      if (await _db.applyRemoteUpsert(table, data)) {
        changed = true;
        _failed.remove('$table|$id');
      } else if (_failed.length < 500) {
        _failed['$table|$id'] = _Failed(table, data);
      }
    }
    // Lo que no entró porque faltaba el TUC se reintenta.
    if (_failed.isNotEmpty) {
      final retry = _failed.values.toList();
      for (final f in retry) {
        if (await _db.applyRemoteUpsert(f.table, f.data)) {
          _failed.remove('${f.table}|${f.data['id']}');
          changed = true;
        }
      }
    }
    if (changed) changeTick.value++;
    if (!snap.metadata.isFromCache) {
      _lastOk = DateTime.now();
      await _publish();
    }
  }

  Future<void> _applyUsers(QuerySnapshot<Map<String, dynamic>> snap) async {
    for (final c in snap.docChanges) {
      if (c.type == DocumentChangeType.removed) {
        await _db.deleteUser(c.doc.id);
      } else {
        final data = c.doc.data();
        if (data != null) {
          await _db.upsertUserCache(profileFromCloud(c.doc.id, data));
        }
      }
    }
    profileTick.value++;
  }

  Future<void> _applyOwnProfile(
      String id, DocumentSnapshot<Map<String, dynamic>> doc) async {
    if (!doc.exists) {
      // Sin conexión y sin copia: no se sabe nada todavía.
      if (doc.metadata.isFromCache) return;
      await _db.deleteUser(id);
    } else {
      await _db.upsertUserCache(profileFromCloud(doc.id, doc.data()!));
    }
    profileTick.value++;
  }

  /// Perfil de la nube -> usuario local (sin contraseña: ésa vive en
  /// Firebase Authentication).
  static UserAccount profileFromCloud(String id, Map<String, dynamic> d) =>
      UserAccount(
        id: id,
        username: (d['username'] as String?) ?? '',
        passwordHash: 'firebase',
        role: UserRoleX.fromValue(d['role'] as String?),
        permissions: [
          for (final p in (d['permissions'] as List<dynamic>? ?? const []))
            p.toString(),
        ],
        active: d['active'] != false,
        createdAt: DateTime.tryParse((d['created_at'] as String?) ?? ''),
      );

  // ---------------------------------- Estado -----------------------------

  Future<void> _publish({bool? running, String? error, bool? active}) async {
    final pending = await _db.pendingCount();
    info.value = SyncInfo(
      pending: pending,
      error: error,
      lastOk: _lastOk,
      running: running ?? false,
      active: active ?? (_uid != null),
    );
  }

  String _message(Object e) {
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'La nube rechazó la operación (sin permiso).';
        case 'unavailable':
          return 'Sin conexión: se sincroniza cuando vuelva la señal.';
        default:
          return 'Error de la nube (${e.code}).';
      }
    }
    return 'No se pudo sincronizar.';
  }
}
