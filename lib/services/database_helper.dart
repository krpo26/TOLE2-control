import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/audit_log.dart';
import '../models/base_check.dart';
import '../models/fuel_log.dart';
import '../models/handover.dart';
import '../models/mileage_log.dart';
import '../models/novelty.dart';
import '../models/tuc.dart';
import '../models/user_account.dart';

/// Capa de persistencia local (SQLite). Funciona 100% offline.
class DatabaseHelper {
  /// La nube se engancha acá para subir los cambios apenas se guardan.
  static void Function()? onLocalChange;

  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Future<Database>? _opening;

  Future<Database> get database => _opening ??= _initDb();

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'relevamiento_tuc.db');
    return openDatabase(
      path,
      version: 6,
      onConfigure: (db) async {
        // Para que al borrar un TUC se borren también sus cargas,
        // kilometrajes y novedades (ON DELETE CASCADE).
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        username TEXT NOT NULL UNIQUE COLLATE NOCASE,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL,
        permissions TEXT NOT NULL DEFAULT '',
        active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE tucs (
        id TEXT PRIMARY KEY,
        number TEXT NOT NULL UNIQUE COLLATE NOCASE,
        brand TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        created_by TEXT,
        monthly_limit REAL
      )
    ''');
    await db.execute('''
      CREATE TABLE fuel_logs (
        id TEXT PRIMARY KEY,
        tuc_id TEXT NOT NULL,
        date TEXT NOT NULL,
        liters REAL NOT NULL,
        km INTEGER,
        station TEXT NOT NULL DEFAULT '',
        surveyor TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        created_by TEXT,
        created_at TEXT NOT NULL,
        updated_by TEXT,
        updated_at TEXT,
        FOREIGN KEY (tuc_id) REFERENCES tucs (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE mileage_logs (
        id TEXT PRIMARY KEY,
        tuc_id TEXT NOT NULL,
        date TEXT NOT NULL,
        km INTEGER NOT NULL,
        surveyor TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        created_by TEXT,
        created_at TEXT NOT NULL,
        updated_by TEXT,
        updated_at TEXT,
        FOREIGN KEY (tuc_id) REFERENCES tucs (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE novelties (
        id TEXT PRIMARY KEY,
        tuc_id TEXT NOT NULL,
        date TEXT NOT NULL,
        detail TEXT NOT NULL,
        surveyor TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        is_repeat INTEGER NOT NULL DEFAULT 0,
        first_id TEXT,
        created_by TEXT,
        created_at TEXT NOT NULL,
        updated_by TEXT,
        updated_at TEXT,
        FOREIGN KEY (tuc_id) REFERENCES tucs (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE audit_logs (
        id TEXT PRIMARY KEY,
        date TEXT NOT NULL,
        username TEXT NOT NULL,
        action TEXT NOT NULL,
        entity_type TEXT NOT NULL,
        entity_label TEXT NOT NULL
      )
    ''');
    await _createHandovers(db);
    await _createSyncQueue(db);
    await _createBaseChecks(db);
    await db.execute('CREATE INDEX idx_fuel_tuc ON fuel_logs (tuc_id, date)');
    await db.execute('CREATE INDEX idx_km_tuc ON mileage_logs (tuc_id, date)');
    await db.execute('CREATE INDEX idx_nov_tuc ON novelties (tuc_id, date)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) await _createHandovers(db);
    if (oldVersion < 3) {
      await _createSyncQueue(db);
      // Los usuarios ahora viven en la nube: las cuentas locales viejas
      // ya no sirven (el admin se crea de nuevo, con el código).
      await db.delete('users');
    }
    if (oldVersion < 4) {
      // Combustible y kilometraje en una sola carga.
      await db.execute('ALTER TABLE fuel_logs ADD COLUMN km INTEGER');
      await db.execute(
          "ALTER TABLE fuel_logs ADD COLUMN station TEXT NOT NULL DEFAULT ''");
    }
    if (oldVersion < 5) {
      // Tope mensual de combustible por TUC.
      await db.execute('ALTER TABLE tucs ADD COLUMN monthly_limit REAL');
    }
    if (oldVersion < 6) await _createBaseChecks(db);
  }

  /// Controles de TUC en base (km, aceite, combustible, novedad).
  Future<void> _createBaseChecks(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS base_checks (
        id TEXT PRIMARY KEY,
        tuc_id TEXT NOT NULL,
        date TEXT NOT NULL,
        km INTEGER NOT NULL,
        oil TEXT NOT NULL DEFAULT '',
        fuel TEXT NOT NULL DEFAULT '',
        novelty TEXT NOT NULL DEFAULT '',
        created_by TEXT,
        created_at TEXT NOT NULL,
        updated_by TEXT,
        updated_at TEXT,
        FOREIGN KEY (tuc_id) REFERENCES tucs (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_base_tuc ON base_checks (tuc_id, date)');
  }

  /// Cola de cambios locales pendientes de subir a la nube.
  Future<void> _createSyncQueue(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tbl TEXT NOT NULL,
        rid TEXT NOT NULL,
        op TEXT NOT NULL
      )
    ''');
  }

  /// Relevos (ingreso / egreso de TUC).
  Future<void> _createHandovers(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS handovers (
        id TEXT PRIMARY KEY,
        tuc_id TEXT NOT NULL,
        taken_at TEXT NOT NULL,
        surveyor TEXT NOT NULL DEFAULT '',
        relieved_person TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        start_km INTEGER,
        start_fuel_level TEXT,
        start_fuel_liters REAL,
        left_at TEXT,
        end_km INTEGER,
        end_fuel_level TEXT,
        end_fuel_liters REAL,
        created_by TEXT,
        closed_by TEXT,
        FOREIGN KEY (tuc_id) REFERENCES tucs (id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_handover_tuc ON handovers (tuc_id, taken_at)');
  }

  // ------------------------------ Usuarios ------------------------------

  Future<void> insertUser(UserAccount u) async {
    final db = await database;
    await db.insert('users', u.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort);
  }

  Future<void> updateUser(UserAccount u) async {
    final db = await database;
    await db.update('users', u.toMap(), where: 'id = ?', whereArgs: [u.id]);
  }

  Future<void> deleteUser(String id) async {
    final db = await database;
    await db.delete('users', where: 'id = ?', whereArgs: [id]);
  }

  Future<UserAccount?> getUserById(String id) async {
    final db = await database;
    final rows = await db.query('users', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : UserAccount.fromMap(rows.first);
  }

  Future<UserAccount?> getUserByUsername(String username) async {
    final db = await database;
    final rows = await db.query('users',
        where: 'username = ? COLLATE NOCASE', whereArgs: [username]);
    return rows.isEmpty ? null : UserAccount.fromMap(rows.first);
  }

  Future<UserAccount?> getAdminUser() async {
    final db = await database;
    final rows = await db.query('users',
        where: 'role = ?', whereArgs: [UserRole.admin.value], limit: 1);
    return rows.isEmpty ? null : UserAccount.fromMap(rows.first);
  }

  Future<List<UserAccount>> getRegularUsers() async {
    final db = await database;
    final rows = await db.query('users',
        where: 'role = ?',
        whereArgs: [UserRole.user.value],
        orderBy: 'username COLLATE NOCASE ASC');
    return rows.map(UserAccount.fromMap).toList();
  }

  // -------------------------------- TUC ---------------------------------

  Future<List<Tuc>> getTucs() async {
    final db = await database;
    final rows = await db.query('tucs', orderBy: 'created_at ASC');
    return rows.map(Tuc.fromMap).toList();
  }

  Future<Tuc?> getTucByNumber(String number) async {
    final db = await database;
    final rows = await db.query('tucs',
        where: 'number = ? COLLATE NOCASE', whereArgs: [number], limit: 1);
    return rows.isEmpty ? null : Tuc.fromMap(rows.first);
  }

  Future<void> insertTuc(Tuc t) async {
    final db = await database;
    await db.insert('tucs', t.toMap());
    await _enqueue('tucs', t.id, 'up');
  }

  Future<void> updateTuc(Tuc t) async {
    final db = await database;
    await db.update('tucs', t.toMap(), where: 'id = ?', whereArgs: [t.id]);
    await _enqueue('tucs', t.id, 'up');
  }

  Future<void> deleteTuc(String id) async {
    final db = await database;
    // Las filas hijas se borran en cascada: se avisa a la nube de cada una.
    for (final t in const [
      'handovers',
      'fuel_logs',
      'mileage_logs',
      'novelties',
      'base_checks'
    ]) {
      final rows = await db.query(t,
          columns: ['id'], where: 'tuc_id = ?', whereArgs: [id]);
      for (final r in rows) {
        await _enqueue(t, r['id'] as String, 'del');
      }
    }
    await db.delete('tucs', where: 'id = ?', whereArgs: [id]);
    await _enqueue('tucs', id, 'del');
  }

  // ----------------------------- Combustible ----------------------------

  Future<List<FuelLog>> getFuel(String tucId) async {
    final db = await database;
    final rows = await db.query('fuel_logs',
        where: 'tuc_id = ?', whereArgs: [tucId], orderBy: 'date DESC');
    return rows.map(FuelLog.fromMap).toList();
  }

  Future<void> insertFuel(FuelLog l) async {
    final db = await database;
    await db.insert('fuel_logs', l.toMap());
    await _enqueue('fuel_logs', l.id, 'up');
  }

  Future<void> updateFuel(FuelLog l) async {
    final db = await database;
    await db.update('fuel_logs', l.toMap(), where: 'id = ?', whereArgs: [l.id]);
    await _enqueue('fuel_logs', l.id, 'up');
  }

  Future<void> deleteFuel(String id) async {
    final db = await database;
    await db.delete('fuel_logs', where: 'id = ?', whereArgs: [id]);
    await _enqueue('fuel_logs', id, 'del');
  }

  // ----------------------------- Kilometraje ----------------------------

  Future<List<MileageLog>> getMileage(String tucId) async {
    final db = await database;
    final rows = await db.query('mileage_logs',
        where: 'tuc_id = ?', whereArgs: [tucId], orderBy: 'date DESC');
    return rows.map(MileageLog.fromMap).toList();
  }

  Future<void> insertMileage(MileageLog l) async {
    final db = await database;
    await db.insert('mileage_logs', l.toMap());
    await _enqueue('mileage_logs', l.id, 'up');
  }

  Future<void> updateMileage(MileageLog l) async {
    final db = await database;
    await db
        .update('mileage_logs', l.toMap(), where: 'id = ?', whereArgs: [l.id]);
    await _enqueue('mileage_logs', l.id, 'up');
  }

  Future<void> deleteMileage(String id) async {
    final db = await database;
    await db.delete('mileage_logs', where: 'id = ?', whereArgs: [id]);
    await _enqueue('mileage_logs', id, 'del');
  }

  // ------------------------------ Novedades -----------------------------

  Future<List<Novelty>> getNovelties(String tucId) async {
    final db = await database;
    final rows = await db.query('novelties',
        where: 'tuc_id = ?', whereArgs: [tucId], orderBy: 'date DESC');
    return rows.map(Novelty.fromMap).toList();
  }

  Future<void> insertNovelty(Novelty n) async {
    final db = await database;
    await db.insert('novelties', n.toMap());
    await _enqueue('novelties', n.id, 'up');
  }

  Future<void> updateNovelty(Novelty n) async {
    final db = await database;
    await db.update('novelties', n.toMap(), where: 'id = ?', whereArgs: [n.id]);
    await _enqueue('novelties', n.id, 'up');
  }

  Future<void> deleteNovelty(String id) async {
    final db = await database;
    await db.delete('novelties', where: 'id = ?', whereArgs: [id]);
    await _enqueue('novelties', id, 'del');
  }

  // ------------------------- Control en base --------------------------

  Future<List<BaseCheck>> getBaseChecks(String tucId) async {
    final db = await database;
    final rows = await db.query('base_checks',
        where: 'tuc_id = ?', whereArgs: [tucId], orderBy: 'date DESC');
    return rows.map(BaseCheck.fromMap).toList();
  }

  Future<void> insertBaseCheck(BaseCheck c) async {
    final db = await database;
    await db.insert('base_checks', c.toMap());
    await _enqueue('base_checks', c.id, 'up');
  }

  Future<void> updateBaseCheck(BaseCheck c) async {
    final db = await database;
    await db.update('base_checks', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
    await _enqueue('base_checks', c.id, 'up');
  }

  Future<void> deleteBaseCheck(String id) async {
    final db = await database;
    await db.delete('base_checks', where: 'id = ?', whereArgs: [id]);
    await _enqueue('base_checks', id, 'del');
  }

  // -------------------------- Relevos (ingreso/egreso) --------------------

  Future<List<Handover>> getHandovers(String tucId) async {
    final db = await database;
    final rows = await db.query('handovers',
        where: 'tuc_id = ?', whereArgs: [tucId], orderBy: 'taken_at DESC');
    return rows.map(Handover.fromMap).toList();
  }

  Future<List<Handover>> getOpenHandovers() async {
    final db = await database;
    final rows = await db.query('handovers',
        where: 'left_at IS NULL', orderBy: 'taken_at DESC');
    return rows.map(Handover.fromMap).toList();
  }

  Future<void> insertHandover(Handover h) async {
    final db = await database;
    await db.insert('handovers', h.toMap());
    await _enqueue('handovers', h.id, 'up');
  }

  Future<void> updateHandover(Handover h) async {
    final db = await database;
    await db
        .update('handovers', h.toMap(), where: 'id = ?', whereArgs: [h.id]);
    await _enqueue('handovers', h.id, 'up');
  }

  // ------------------------- Sincronización con la nube ------------------

  /// Tablas de datos que se sincronizan con la nube.
  static const List<String> syncTables = [
    'tucs',
    'handovers',
    'fuel_logs',
    'mileage_logs',
    'novelties',
    'base_checks',
    'audit_logs',
  ];

  Future<void> _enqueue(String table, String id, String op) async {
    final db = await database;
    await db.insert('sync_queue', {'tbl': table, 'rid': id, 'op': op});
    onLocalChange?.call();
  }

  Future<List<Map<String, Object?>>> pendingQueue() async {
    final db = await database;
    return db.query('sync_queue', orderBy: 'id ASC');
  }

  Future<int> pendingCount() async {
    final db = await database;
    return Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM sync_queue')) ??
        0;
  }

  Future<void> deleteQueueUpTo(int id) async {
    final db = await database;
    await db.delete('sync_queue', where: 'id <= ?', whereArgs: [id]);
  }

  /// Ids con cambios locales todavía sin subir (no se pisan con lo de la nube).
  Future<Set<String>> pendingIds(String table) async {
    final db = await database;
    final rows = await db.query('sync_queue',
        columns: ['rid'], where: 'tbl = ?', whereArgs: [table]);
    return rows.map((r) => r['rid'] as String).toSet();
  }

  Future<Map<String, Object?>?> getRow(String table, String id) async {
    final db = await database;
    final rows = await db.query(table, where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Map<String, Object?>.from(rows.first);
  }

  final Map<String, Set<String>> _columns = {};

  Future<Set<String>> _tableColumns(String table) async {
    final cached = _columns[table];
    if (cached != null) return cached;
    final db = await database;
    final rows = await db.rawQuery('PRAGMA table_info($table)');
    final cols = rows.map((r) => r['name'] as String).toSet();
    _columns[table] = cols;
    return cols;
  }

  /// Aplica un dato que llegó de la nube SIN volver a subirlo. Devuelve
  /// false si no se pudo (ej.: todavía no llegó el TUC al que pertenece).
  Future<bool> applyRemoteUpsert(
      String table, Map<String, Object?> data) async {
    final db = await database;
    final cols = await _tableColumns(table);
    final row = <String, Object?>{
      for (final e in data.entries)
        if (cols.contains(e.key)) e.key: e.value,
    };
    final id = row['id'];
    if (id == null) return true;
    try {
      // update + insert (y no "replace") para no disparar el borrado en
      // cascada de las filas hijas.
      final n = await db.update(table, row, where: 'id = ?', whereArgs: [id]);
      if (n == 0) await db.insert(table, row);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> applyRemoteDelete(String table, String id) async {
    final db = await database;
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  /// Marca TODO lo local para subirlo (primer uso de la nube en el
  /// celular del admin, o después de restaurar un respaldo).
  Future<int> enqueueAllLocal() async {
    final db = await database;
    var n = 0;
    for (final t in syncTables) {
      if (t == 'audit_logs') continue;
      final rows = await db.query(t, columns: ['id']);
      for (final r in rows) {
        await db.insert(
            'sync_queue', {'tbl': t, 'rid': r['id'] as String, 'op': 'up'});
        n++;
      }
    }
    if (n > 0) onLocalChange?.call();
    return n;
  }

  /// Borra los datos locales de relevamiento (un celular de usuario que
  /// se conecta por primera vez parte de lo que hay en la nube).
  Future<void> clearBusinessData() async {
    final db = await database;
    for (final t in backupTables.reversed) {
      if (t == 'users') continue;
      await db.delete(t);
    }
    await db.delete('sync_queue');
  }

  /// Guarda/actualiza el perfil de un usuario traído de la nube.
  Future<void> upsertUserCache(UserAccount u) async {
    final db = await database;
    final n =
        await db.update('users', u.toMap(), where: 'id = ?', whereArgs: [u.id]);
    if (n == 0) {
      // Si hubiera otro usuario con ese nombre (cuenta vieja), se reemplaza.
      await db.delete('users',
          where: 'username = ? COLLATE NOCASE', whereArgs: [u.username]);
      await db.insert('users', u.toMap());
    }
  }

  // ---------------------- Lugares usados anteriormente --------------------

  /// Últimos lugares de relevamiento usados (para sugerirlos al cargar).
  Future<List<String>> getRecentLocations({int limit = 6}) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT location, MAX(d) AS last_used FROM (
        SELECT location, date AS d FROM fuel_logs
        UNION ALL SELECT location, date AS d FROM mileage_logs
        UNION ALL SELECT location, date AS d FROM novelties
        UNION ALL SELECT location, taken_at AS d FROM handovers
      )
      WHERE TRIM(location) <> ''
      GROUP BY location
      ORDER BY last_used DESC
      LIMIT ?
    ''', [limit]);
    return rows.map((r) => r['location'] as String).toList();
  }

  // ------------------------------ Auditoría -----------------------------

  Future<void> insertAudit(AuditLog a) async {
    final db = await database;
    await db.insert('audit_logs', a.toMap());
    await _enqueue('audit_logs', a.id, 'up');
  }

  Future<List<AuditLog>> getAudit({int limit = 300}) async {
    final db = await database;
    final rows =
        await db.query('audit_logs', orderBy: 'date DESC', limit: limit);
    return rows.map(AuditLog.fromMap).toList();
  }

  // ------------------------- Respaldo / restauración -----------------------

  /// Tablas que forman parte del respaldo, en orden de inserción
  /// (primero las "padre").
  static const List<String> backupTables = [
    'users',
    'tucs',
    'handovers',
    'fuel_logs',
    'mileage_logs',
    'novelties',
    'base_checks',
    'audit_logs',
  ];

  Future<Map<String, List<Map<String, Object?>>>> exportAllTables() async {
    final db = await database;
    final out = <String, List<Map<String, Object?>>>{};
    for (final t in backupTables) {
      final rows = await db.query(t);
      out[t] = rows.map((r) => Map<String, Object?>.from(r)).toList();
    }
    return out;
  }

  /// Reemplaza TODOS los datos por los del respaldo, dentro de una
  /// transacción: si algo falla, no se pierde nada.
  Future<void> replaceAllTables(Map<String, dynamic> tables) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final t in backupTables.reversed) {
        await txn.delete(t);
      }
      for (final t in backupTables) {
        final rows = tables[t];
        if (rows is! List) continue;
        for (final row in rows) {
          await txn.insert(t, Map<String, Object?>.from(row as Map));
        }
      }
    });
  }
}
