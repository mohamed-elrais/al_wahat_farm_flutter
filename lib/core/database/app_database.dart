import 'package:al_wahat_farm_flutter/core/database/database_platform.dart';
import 'package:al_wahat_farm_flutter/core/database/database_repair.dart';

export 'package:al_wahat_farm_flutter/core/database/database_repair.dart'
    show DatabaseRepairReport, isDatabaseCorruption;
import 'package:sqflite/sqflite.dart';

/// The on-device SQLite database backing offline caches and (from O1) the
/// mutation outbox. Opened once at startup and shared process-wide.
///
/// Tests set the global `databaseFactory` to `databaseFactoryFfi` and open with
/// `filePath: inMemoryDatabasePath`, so the schema is exercised in `flutter
/// test` without a device.
class AppDatabase {
  AppDatabase._(this.db);

  static const fileName = 'al_wahat_farm.db';
  static const schemaVersion = 3;

  /// Generic key/value cache table. It backs [LocalCacheStore], so every Phase 7
  /// read cache (farm hierarchy, task list/detail) persists here.
  static const cacheTable = 'cache_entries';

  /// Durable, ordered queue of mutations awaiting sync (offline outbox).
  static const outboxTable = 'outbox';

  /// Photo bytes captured offline, awaiting upload+register on sync. Keyed by
  /// the outbox op id so the executor can pair a queued photo op with its blob.
  static const pendingPhotosTable = 'pending_photos';

  final Database db;

  /// Set when [open] found the file damaged and rebuilt it.
  DatabaseRepairReport? repair;

  /// Opens the database, checking its structure first. A damaged file (on
  /// the web, a page killed mid-save can leave one) is rebuilt: unsent work
  /// (outbox, pending photos) and cleanly readable cache rows are copied
  /// into a fresh file. Without this, every later read of a damaged page
  /// fails with "database disk image is malformed" until the site's data is
  /// cleared, which would also lose the unsent work.
  static Future<AppDatabase> open({String? filePath}) async {
    final path = filePath ?? await defaultDatabasePath(fileName);
    Database db;
    try {
      db = await _openFile(path);
    } catch (error) {
      if (!isDatabaseCorruption(error)) rethrow;
      // Too damaged to open: nothing can be read back.
      await deleteDatabase(path);
      return AppDatabase._(await _openFile(path))
        ..repair = DatabaseRepairReport(problem: '$error');
    }
    final damage = await findDatabaseDamage(db);
    if (damage == null) return AppDatabase._(db);

    final salvage = await DatabaseSalvage.collect(
      db,
      problem: damage,
      outboxTable: outboxTable,
      pendingPhotosTable: pendingPhotosTable,
      cacheTable: cacheTable,
    );
    try {
      await db.close();
    } catch (_) {}
    await deleteDatabase(path);
    final fresh = await _openFile(path);
    final report = await salvage.restoreInto(
      fresh,
      outboxTable: outboxTable,
      pendingPhotosTable: pendingPhotosTable,
      cacheTable: cacheTable,
    );
    return AppDatabase._(fresh)..repair = report;
  }

  static Future<Database> _openFile(String path) => openDatabase(
        path,
        version: schemaVersion,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      );

  static Future<void> _onCreate(Database db, int version) async {
    await _createCacheTable(db);
    await _createOutboxTable(db);
    await _createPendingPhotosTable(db);
  }

  static Future<void> _onUpgrade(Database db, int from, int to) async {
    if (from < 2) await _createOutboxTable(db);
    if (from < 3) await _createPendingPhotosTable(db);
  }

  static Future<void> _createCacheTable(Database db) => db.execute('''
      CREATE TABLE $cacheTable (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

  static Future<void> _createOutboxTable(Database db) => db.execute('''
      CREATE TABLE $outboxTable (
        seq INTEGER PRIMARY KEY AUTOINCREMENT,
        op_id TEXT NOT NULL UNIQUE,
        kind TEXT NOT NULL,
        payload TEXT NOT NULL,
        status TEXT NOT NULL,
        attempts INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

  static Future<void> _createPendingPhotosTable(Database db) => db.execute('''
      CREATE TABLE $pendingPhotosTable (
        op_id TEXT PRIMARY KEY,
        task_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        farm_id TEXT NOT NULL,
        photo_type TEXT NOT NULL,
        caption TEXT,
        filename TEXT NOT NULL,
        content_type TEXT NOT NULL,
        bytes BLOB NOT NULL,
        uploaded_path TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

  Future<void> close() => db.close();
}
