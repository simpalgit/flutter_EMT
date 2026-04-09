import 'dart:convert';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class LocalDatabaseService {
  static Database? _db;

  static Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  static Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'emtrack.db');

    return await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await _createAllTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS vehicles (
              vehicleId       INTEGER PRIMARY KEY,
              vehicleNumber   TEXT,
              vehicleType     TEXT,
              locationId      INTEGER,
              parentAccountId INTEGER,
              data            TEXT,
              updatedAt       TEXT
            )
          ''');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS pending_operations (
              id          INTEGER PRIMARY KEY AUTOINCREMENT,
              opType      TEXT NOT NULL,
              payload     TEXT NOT NULL,
              endpoint    TEXT NOT NULL,
              createdAt   TEXT NOT NULL,
              syncStatus  TEXT DEFAULT 'pending',
              retryCount  INTEGER DEFAULT 0
            )
          ''');
        }
      },
    );
  }

  static Future<void> _createAllTables(Database db) async {
    // ── TIRES ──────────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE tires (
        tireId            INTEGER PRIMARY KEY,
        tireSerialNo      TEXT,
        sizeName          TEXT,
        typeName          TEXT,
        manufacturerName  TEXT,
        dispositionId     INTEGER,
        dispositionName   TEXT,
        vehicleNumber     TEXT,
        wheelPosition     TEXT,
        currentTreadDepth REAL,
        outsideTread      REAL,
        insideTread       REAL,
        currentPressure   REAL,
        currentHours      REAL,
        currentMiles      REAL,
        originalTread     REAL,
        removeAt          REAL,
        locationId        INTEGER,
        parentAccountId   INTEGER,
        tireStatusName    TEXT,
        percentageWorn    REAL,
        updatedAt         TEXT
      )
    ''');

    // ── VEHICLES ───────────────────────────────────────────────────────────────
    await db.execute('''
      CREATE TABLE vehicles (
        vehicleId       INTEGER PRIMARY KEY,
        vehicleNumber   TEXT,
        vehicleType     TEXT,
        locationId      INTEGER,
        parentAccountId INTEGER,
        data            TEXT,
        updatedAt       TEXT
      )
    ''');

    // ── PENDING INSTALLS (existing — touch nahi karo) ─────────────────────────
    await db.execute('''
      CREATE TABLE pending_installs (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        payload      TEXT NOT NULL,
        tireId       INTEGER,
        vehicleId    INTEGER,
        wheelPosition TEXT,
        tireSerialNo  TEXT,
        createdAt    TEXT NOT NULL,
        syncStatus   TEXT DEFAULT 'pending'
      )
    ''');

    // ── PENDING OPERATIONS (generic — remove/inspection/etc) ──────────────────
    await db.execute('''
      CREATE TABLE pending_operations (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        opType      TEXT NOT NULL,
        payload     TEXT NOT NULL,
        endpoint    TEXT NOT NULL,
        createdAt   TEXT NOT NULL,
        syncStatus  TEXT DEFAULT 'pending',
        retryCount  INTEGER DEFAULT 0
      )
    ''');
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔵 TIRES
  // ════════════════════════════════════════════════════════════════════════════

  static Future<void> saveTires(List<Map<String, dynamic>> tires) async {
    final db = await database;
    final batch = db.batch();

    for (final t in tires) {
      batch.insert('tires', {
        'tireId': t['tireId'],
        'tireSerialNo': t['tireSerialNo'],
        'sizeName': t['sizeName'],
        'typeName': t['typeName'],
        'manufacturerName': t['manufacturerName'],
        'dispositionId': t['dispositionId'],
        'dispositionName': t['dispositionName'],
        'vehicleNumber': t['vehicleNumber'],
        'wheelPosition': t['wheelPosition'],
        'currentTreadDepth': t['currentTreadDepth'],
        'outsideTread': t['outsideTread'],
        'insideTread': t['insideTread'],
        'currentPressure': t['currentPressure'],
        'currentHours': t['currentHours'],
        'currentMiles': t['currentMiles'],
        'originalTread': t['originalTread'],
        'removeAt': t['removeAt'],
        'locationId': t['locationId'],
        'parentAccountId': t['parentAccountId'],
        'tireStatusName': t['tireStatusName'],
        'percentageWorn': t['percentageWorn'],
        'updatedAt': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await batch.commit(noResult: true);
    print("✅ LocalDB: ${tires.length} tires saved");
  }

  static Future<List<Map<String, dynamic>>> getAllTires({
    int? parentAccountId,
    int? locationId,
  }) async {
    final db = await database;
    String? where;
    List<dynamic> args = [];

    if (parentAccountId != null) {
      where = 'parentAccountId = ?';
      args.add(parentAccountId);
    }
    if (locationId != null) {
      where = (where != null ? '$where AND ' : '') + 'locationId = ?';
      args.add(locationId);
    }

    return await db.query(
      'tires',
      where: where,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'tireSerialNo ASC',
    );
  }

  static Future<List<Map<String, dynamic>>> getInventoryTires({
    int? parentAccountId,
    int? locationId,
  }) async {
    final db = await database;

    String where =
        "(dispositionId = 8 OR LOWER(dispositionName) = 'inventory')";
    List<dynamic> args = [];

    if (parentAccountId != null) {
      where += " AND parentAccountId = ?";
      args.add(parentAccountId);
    }
    if (locationId != null) {
      where += " AND locationId = ?";
      args.add(locationId);
    }

    final result = await db.query(
      'tires',
      where: where,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'tireSerialNo ASC',
    );

    print("✅ LocalDB Inventory Tires: ${result.length}");
    return result;
  }

  static Future<List<Map<String, dynamic>>> searchInventoryTires({
    required String query,
    int? parentAccountId,
    int? locationId,
  }) async {
    final db = await database;
    final q = '%${query.toLowerCase()}%';

    String where =
        "(dispositionId = 8 OR LOWER(dispositionName) = 'inventory')"
        " AND (LOWER(tireSerialNo) LIKE ? OR LOWER(sizeName) LIKE ?"
        " OR LOWER(manufacturerName) LIKE ? OR LOWER(vehicleNumber) LIKE ?)";
    List<dynamic> args = [q, q, q, q];

    if (parentAccountId != null) {
      where += " AND parentAccountId = ?";
      args.add(parentAccountId);
    }
    if (locationId != null) {
      where += " AND locationId = ?";
      args.add(locationId);
    }

    final result = await db.query(
      'tires',
      where: where,
      whereArgs: args,
      orderBy: 'tireSerialNo ASC',
    );

    print("🔎 LocalDB Search '$query': ${result.length} results");
    return result;
  }

  static Future<void> updateTireDisposition({
    required int tireId,
    required int dispositionId,
    required String dispositionName,
    String? wheelPosition,
    int? vehicleId,
  }) async {
    final db = await database;
    final updateData = <String, dynamic>{
      'dispositionId': dispositionId,
      'dispositionName': dispositionName,
      'updatedAt': DateTime.now().toIso8601String(),
    };
    if (wheelPosition != null) updateData['wheelPosition'] = wheelPosition;

    await db.update(
      'tires',
      updateData,
      where: 'tireId = ?',
      whereArgs: [tireId],
    );
    print("✅ LocalDB: tireId=$tireId disposition updated to $dispositionName");
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🚗 VEHICLES
  // ════════════════════════════════════════════════════════════════════════════

  static Future<void> saveVehicles(List<Map<String, dynamic>> vehicles) async {
    final db = await database;
    final batch = db.batch();

    for (final v in vehicles) {
      batch.insert('vehicles', {
        'vehicleId': v['vehicleId'] ?? v['id'],
        'vehicleNumber': v['vehicleNumber'] ?? v['number'] ?? '',
        'vehicleType': v['vehicleType'] ?? v['type'] ?? '',
        'locationId': v['locationId'],
        'parentAccountId': v['parentAccountId'],
        'data': jsonEncode(v),
        'updatedAt': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await batch.commit(noResult: true);
    print("✅ LocalDB: ${vehicles.length} vehicles saved");
  }

  static Future<List<Map<String, dynamic>>> getVehicles({
    int? parentAccountId,
    int? locationId,
  }) async {
    final db = await database;
    String? where;
    List<dynamic> args = [];

    if (parentAccountId != null) {
      where = 'parentAccountId = ?';
      args.add(parentAccountId);
    }
    if (locationId != null) {
      where = (where != null ? '$where AND ' : '') + 'locationId = ?';
      args.add(locationId);
    }

    final rows = await db.query(
      'vehicles',
      where: where,
      whereArgs: args.isNotEmpty ? args : null,
      orderBy: 'vehicleNumber ASC',
    );

    print("✅ LocalDB Vehicles: ${rows.length}");
    return rows;
  }

  static Future<List<Map<String, dynamic>>> searchVehicles({
    required String query,
    int? parentAccountId,
    int? locationId,
  }) async {
    final db = await database;
    final q = '%${query.toLowerCase()}%';

    String where = "(LOWER(vehicleNumber) LIKE ? OR LOWER(vehicleType) LIKE ?)";
    List<dynamic> args = [q, q];

    if (parentAccountId != null) {
      where += " AND parentAccountId = ?";
      args.add(parentAccountId);
    }
    if (locationId != null) {
      where += " AND locationId = ?";
      args.add(locationId);
    }

    return await db.query(
      'vehicles',
      where: where,
      whereArgs: args,
      orderBy: 'vehicleNumber ASC',
    );
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🟡 PENDING INSTALLS — existing offline queue (touch nahi kiya)
  // ════════════════════════════════════════════════════════════════════════════

  static Future<void> addPendingInstall(Map<String, dynamic> payload) async {
    final db = await database;
    await db.insert('pending_installs', {
      'payload': jsonEncode(payload),
      'tireId': payload['tireId'],
      'vehicleId': payload['vehicleId'],
      'wheelPosition': payload['wheelPosition'],
      'tireSerialNo': payload['tireSerialNo'],
      'createdAt': DateTime.now().toIso8601String(),
      'syncStatus': 'pending',
    });
    print("✅ LocalDB: Pending install added for tire ${payload['tireId']}");
  }

  static Future<List<Map<String, dynamic>>> getPendingInstalls() async {
    final db = await database;
    return await db.query(
      'pending_installs',
      where: "syncStatus = 'pending'",
      orderBy: 'createdAt ASC',
    );
  }

  static Future<void> markInstallSynced(int id) async {
    final db = await database;
    await db.update(
      'pending_installs',
      {'syncStatus': 'synced'},
      where: 'id = ?',
      whereArgs: [id],
    );
    print("✅ LocalDB: pending_install id=$id marked synced");
  }

  static Future<int> getPendingInstallsCount() async {
    final db = await database;
    final result = await db.rawQuery(
      "SELECT COUNT(*) as count FROM pending_installs WHERE syncStatus = 'pending'",
    );
    return (result.first['count'] as int?) ?? 0;
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🟠 PENDING OPERATIONS — generic queue (remove/inspection/etc)
  // ════════════════════════════════════════════════════════════════════════════

  static Future<void> addPendingOperation({
    required String opType,
    required Map<String, dynamic> payload,
    required String endpoint,
  }) async {
    await _ensurePendingOperationsTableExists();
    final db = await database;
    await db.insert('pending_operations', {
      'opType': opType,
      'payload': jsonEncode(payload),
      'endpoint': endpoint,
      'createdAt': DateTime.now().toIso8601String(),
      'syncStatus': 'pending',
      'retryCount': 0,
    });
    print("✅ LocalDB: Pending operation added — $opType");
  }

  static Future<List<Map<String, dynamic>>> getPendingOperations() async {
    await _ensurePendingOperationsTableExists();
    final db = await database;
    return await db.query(
      'pending_operations',
      where: "syncStatus = 'pending'",
      orderBy: 'createdAt ASC',
    );
  }

  static Future<void> markOperationSynced(int id) async {
    await _ensurePendingOperationsTableExists();
    final db = await database;
    await db.update(
      'pending_operations',
      {'syncStatus': 'synced'},
      where: 'id = ?',
      whereArgs: [id],
    );
    print("✅ LocalDB: pending_operation id=$id marked synced");
  }

  static Future<void> incrementRetryCount(int id) async {
    await _ensurePendingOperationsTableExists();
    final db = await database;
    await db.rawUpdate(
      "UPDATE pending_operations SET retryCount = retryCount + 1 WHERE id = ?",
      [id],
    );
  }

  static Future<void> _ensurePendingOperationsTableExists() async {
    final db = await database;

    // Check if table exists, create if it doesn't
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='pending_operations'",
    );

    if (tables.isEmpty) {
      // Create the table if it doesn't exist
      await db.execute('''
        CREATE TABLE pending_operations (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          opType      TEXT NOT NULL,
          payload     TEXT NOT NULL,
          endpoint    TEXT NOT NULL,
          createdAt   TEXT NOT NULL,
          syncStatus  TEXT DEFAULT 'pending',
          retryCount  INTEGER DEFAULT 0
        )
      ''');
    }
  }

  static Future<int> getPendingOperationsCount() async {
    await _ensurePendingOperationsTableExists();
    final db = await database;

    final result = await db.rawQuery(
      "SELECT COUNT(*) as count FROM pending_operations WHERE syncStatus = 'pending'",
    );
    return (result.first['count'] as int?) ?? 0;
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🔢 TOTAL PENDING COUNT (installs + operations)
  // ════════════════════════════════════════════════════════════════════════════

  static Future<int> getTotalPendingCount() async {
    final installs = await getPendingInstallsCount();
    final operations = await getPendingOperationsCount();
    return installs + operations;
  }

  // ════════════════════════════════════════════════════════════════════════════
  // 🗑️ CLEAR ALL
  // ════════════════════════════════════════════════════════════════════════════

  static Future<void> clearAll() async {
    final db = await database;
    await db.delete('tires');
    await db.delete('vehicles');
    print("✅ LocalDB: tires + vehicles cleared");
  }

  static Future<int> getTiresCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM tires');
    return (result.first['count'] as int?) ?? 0;
  }

  static Future<int> getVehiclesCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM vehicles');
    return (result.first['count'] as int?) ?? 0;
  }

  static Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
  }
}
