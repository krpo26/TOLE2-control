import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/audit_log.dart';
import '../models/fuel_log.dart';
import '../models/mileage_log.dart';
import '../models/novelty.dart';
import '../models/tuc.dart';
import '../models/user_account.dart';

/// Capa de persistencia local (SQLite). Funciona 100% offline.
class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Future<Database>? _opening;

  Future<Database> get database => _opening ??= _initDb();

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'relevamiento_tuc.db');
    return openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        // Para que al borrar un TUC se borren también sus cargas,
        // kilometrajes y novedades (ON DELETE CASCADE).
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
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
        created_by TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE fuel_logs (
        id TEXT PRIMARY KEY,
        tuc_id TEXT NOT NULL,
        date TEXT NOT NULL,
        liters REAL NOT NULL,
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
    await db.execute('CREATE INDEX idx_fuel_tuc ON fuel_logs (tuc_id, date)');
    await db.execute('CREATE INDEX idx_km_tuc ON mileage_logs (tuc_id, date)');
    await db.execute('CREATE INDEX idx_nov_tuc ON novelties (tuc_id, date)');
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
  }

  Future<void> updateTuc(Tuc t) async {
    final db = await database;
    await db.update('tucs', t.toMap(), where: 'id = ?', whereArgs: [t.id]);
  }

  Future<void> deleteTuc(String id) async {
    final db = await database;
    await db.delete('tucs', where: 'id = ?', whereArgs: [id]);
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
  }

  Future<void> updateFuel(FuelLog l) async {
    final db = await database;
    await db.update('fuel_logs', l.toMap(), where: 'id = ?', whereArgs: [l.id]);
  }

  Future<void> deleteFuel(String id) async {
    final db = await database;
    await db.delete('fuel_logs', where: 'id = ?', whereArgs: [id]);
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
  }

  Future<void> updateMileage(MileageLog l) async {
    final db = await database;
    await db
        .update('mileage_logs', l.toMap(), where: 'id = ?', whereArgs: [l.id]);
  }

  Future<void> deleteMileage(String id) async {
    final db = await database;
    await db.delete('mileage_logs', where: 'id = ?', whereArgs: [id]);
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
  }

  Future<void> updateNovelty(Novelty n) async {
    final db = await database;
    await db.update('novelties', n.toMap(), where: 'id = ?', whereArgs: [n.id]);
  }

  Future<void> deleteNovelty(String id) async {
    final db = await database;
    await db.delete('novelties', where: 'id = ?', whereArgs: [id]);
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
    'fuel_logs',
    'mileage_logs',
    'novelties',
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
