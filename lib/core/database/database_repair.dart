import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:sqflite/sqflite.dart';

/// SQLite's "database disk image is malformed" and "file is not a database".
const int _sqliteCorrupt = 11;
const int _sqliteNotADatabase = 26;

/// Whether [error] (or the error it wraps) says the database file itself is
/// damaged, as opposed to a failed statement.
///
/// The web database is the usual source: its IndexedDB storage saves changes
/// in the background, so a phone browser that kills the page mid-save can
/// leave the stored file half-written.
bool isDatabaseCorruption(Object? error) {
  for (var depth = 0; error != null && depth < 4; depth++) {
    if (error is DatabaseException) {
      final code = error.getResultCode();
      // Extended codes keep the primary code in the low byte.
      if (code != null) {
        final primary = code & 0xff;
        if (primary == _sqliteCorrupt || primary == _sqliteNotADatabase) {
          return true;
        }
      }
    }
    final text = '$error'.toLowerCase();
    if (text.contains('database disk image is malformed') ||
        text.contains('file is not a database')) {
      return true;
    }
    error = _causeOf(error);
  }
  return false;
}

Object? _causeOf(Object error) =>
    error is OperationFailure ? error.cause : null;

/// Runs SQLite's structural check. Returns null when the file is sound, or
/// the first problem found.
Future<String?> findDatabaseDamage(Database db) async {
  try {
    final rows = await db.rawQuery('PRAGMA quick_check(1)');
    final first = rows.isEmpty ? null : rows.first.values.first;
    return first == 'ok' ? null : '$first';
  } catch (error) {
    if (isDatabaseCorruption(error)) return '$error';
    rethrow;
  }
}

/// What a repair kept from a damaged database and what it had to drop.
class DatabaseRepairReport {
  const DatabaseRepairReport({
    required this.problem,
    this.outboxKept = 0,
    this.outboxComplete = false,
    this.photosKept = 0,
    this.photosComplete = false,
    this.cacheKept = 0,
    this.cacheDropped = 0,
  });

  /// The check's finding (or the open error) that triggered the repair.
  final String problem;

  final int outboxKept;

  /// False when the outbox could only be read row by row, so some queued
  /// changes may have been unreadable.
  final bool outboxComplete;

  final int photosKept;
  final bool photosComplete;
  final int cacheKept;
  final int cacheDropped;

  Map<String, Object?> toLog() => <String, Object?>{
        'outbox_kept': outboxKept,
        'outbox_complete': outboxComplete,
        'photos_kept': photosKept,
        'photos_complete': photosComplete,
        'cache_kept': cacheKept,
        'cache_dropped': cacheDropped,
        'problem': problem.length > 200 ? problem.substring(0, 200) : problem,
      };
}

/// Rows read out of a damaged database, to be written into a fresh one.
///
/// The outbox and pending photos are the user's unsent work, so every
/// readable row is kept. The cache only saves a download, so a value that
/// does not read cleanly (or is large) is dropped and fetched again.
class DatabaseSalvage {
  DatabaseSalvage._(this.problem);

  final String problem;
  final List<Map<String, Object?>> _outbox = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _photos = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _cache = <Map<String, Object?>>[];
  var _outboxComplete = true;
  var _photosComplete = true;
  var _cacheDropped = 0;

  /// How far back the row-by-row outbox fallback looks. Synced operations
  /// are deleted, so the live queue sits at the end of the sequence.
  static const outboxLookback = 2000;

  /// Larger cache values (the ~2.6 MB farm hierarchy) are fetched again
  /// rather than copied; this also keeps each read under Android's cursor
  /// limit (see SqfliteCacheStore.readChunkChars).
  static const maxCacheValueChars = 256 * 1024;

  static Future<DatabaseSalvage> collect(
    Database db, {
    required String problem,
    required String outboxTable,
    required String pendingPhotosTable,
    required String cacheTable,
  }) async {
    final salvage = DatabaseSalvage._(problem);
    await salvage._readOutbox(db, outboxTable);
    await salvage._readPhotos(db, pendingPhotosTable);
    await salvage._readCache(db, cacheTable);
    return salvage;
  }

  Future<void> _readOutbox(Database db, String table) async {
    try {
      _outbox.addAll(await db.rawQuery('SELECT * FROM $table ORDER BY seq'));
      return;
    } catch (_) {
      _outboxComplete = false;
    }
    // The table could not be scanned; look each recent row up by its key, so
    // only rows on a damaged page are lost.
    int? last;
    try {
      final rows = await db.rawQuery(
        'SELECT seq FROM sqlite_sequence WHERE name = ?',
        <Object?>[table],
      );
      last = rows.isEmpty ? null : rows.first['seq'] as int?;
    } catch (_) {}
    if (last == null) return;
    final first = last - outboxLookback + 1 < 1 ? 1 : last - outboxLookback + 1;
    for (var seq = first; seq <= last; seq++) {
      try {
        _outbox.addAll(await db.rawQuery(
          'SELECT * FROM $table WHERE seq = ?',
          <Object?>[seq],
        ));
      } catch (_) {}
    }
  }

  Future<void> _readPhotos(Database db, String table) async {
    try {
      _photos.addAll(await db.rawQuery('SELECT * FROM $table'));
      return;
    } catch (_) {
      _photosComplete = false;
    }
    // Photos are keyed by the op id of the queued operation they belong to.
    for (final row in _outbox) {
      try {
        _photos.addAll(await db.rawQuery(
          'SELECT * FROM $table WHERE op_id = ?',
          <Object?>[row['op_id']],
        ));
      } catch (_) {}
    }
  }

  Future<void> _readCache(Database db, String table) async {
    List<Map<String, Object?>> keys;
    try {
      keys = await db.rawQuery('SELECT key FROM $table');
    } catch (_) {
      return;
    }
    for (final row in keys) {
      final key = row['key'];
      // A fingerprint vouches that another entry is stored and current
      // (FarmHierarchyRepository.fingerprintKeyFor). That entry may not
      // survive, so the fingerprint never does.
      if (key is! String || key.contains('_sha256:')) {
        _cacheDropped++;
        continue;
      }
      try {
        final values = await db.rawQuery(
          'SELECT value FROM $table WHERE key = ? AND length(value) <= ?',
          <Object?>[key, maxCacheValueChars],
        );
        if (values.isEmpty) {
          _cacheDropped++;
        } else {
          _cache.add(<String, Object?>{'key': key, 'value': values.first['value']});
        }
      } catch (_) {
        _cacheDropped++;
      }
    }
  }

  /// Writes the kept rows into the fresh database in one transaction.
  Future<DatabaseRepairReport> restoreInto(
    Database db, {
    required String outboxTable,
    required String pendingPhotosTable,
    required String cacheTable,
  }) async {
    await db.transaction((txn) async {
      // Original seq values keep the queue in its original order.
      for (final row in _outbox) {
        await txn.insert(outboxTable, row,
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final row in _photos) {
        await txn.insert(pendingPhotosTable, row,
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final row in _cache) {
        await txn.insert(cacheTable, row,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return DatabaseRepairReport(
      problem: problem,
      outboxKept: _outbox.length,
      outboxComplete: _outboxComplete,
      photosKept: _photos.length,
      photosComplete: _photosComplete,
      cacheKept: _cache.length,
      cacheDropped: _cacheDropped,
    );
  }
}
