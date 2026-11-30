import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:al_wahat_farm_flutter/core/database/app_database.dart';
import 'package:al_wahat_farm_flutter/core/errors/operation_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory dir;
  late String path;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    dir = Directory.systemTemp.createTempSync('awf_db_repair');
    path = p.join(dir.path, 'test.db');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> seed({int outboxRows = 3, int cacheRows = 3}) async {
    final database = await AppDatabase.open(filePath: path);
    final db = database.db;
    for (var i = 1; i <= outboxRows; i++) {
      final marker = 'OUTBOX-ROW-${i.toString().padLeft(4, '0')}';
      await db.insert(AppDatabase.outboxTable, <String, Object?>{
        'op_id': 'op-$i',
        'kind': 'inspection_station',
        // Big enough that a large queue spans several pages.
        'payload': jsonEncode(<String, Object?>{
          'marker': marker,
          'pad': 'x' * 900,
        }),
        'status': 'pending',
        'attempts': 0,
        'created_at': i,
      });
    }
    await db.insert(AppDatabase.pendingPhotosTable, <String, Object?>{
      'op_id': 'op-1',
      'task_id': 't',
      'user_id': 'u',
      'farm_id': 'f',
      'photo_type': 'issue',
      'filename': 'a.jpg',
      'content_type': 'image/jpeg',
      'bytes': Uint8List.fromList(<int>[1, 2, 3]),
      'created_at': 1,
    });
    for (var i = 1; i <= cacheRows; i++) {
      await db.insert(AppDatabase.cacheTable, <String, Object?>{
        'key': 'awf_private:inspection_task:$i',
        'value': 'CACHE-VALUE-$i-${'y' * 900}',
      });
    }
    await db.insert(AppDatabase.cacheTable, <String, Object?>{
      'key': 'awf_private:hierarchy_sha256:farm',
      'value': 'abc',
    });
    await database.close();
  }

  Future<int> pageSize() async {
    final db = await openDatabase(path);
    final size = (await db.rawQuery('PRAGMA page_size')).first.values.first;
    await db.close();
    return size! as int;
  }

  Future<int> rootPage(String table) async {
    final db = await openDatabase(path);
    final rows = await db.rawQuery(
      'SELECT rootpage FROM sqlite_master WHERE name = ?',
      <Object?>[table],
    );
    await db.close();
    return rows.first['rootpage']! as int;
  }

  /// Overwrites a page's b-tree header, as a half-saved web file does.
  Future<void> breakPage(int page, int size) async {
    final bytes = File(path).readAsBytesSync();
    final start = (page - 1) * size;
    for (var i = 0; i < 16; i++) {
      bytes[start + i] = 0xEE;
    }
    File(path).writeAsBytesSync(bytes, flush: true);
  }

  /// The page holding [marker] in the file.
  int pageOf(String marker, int size) {
    final bytes = File(path).readAsBytesSync();
    final needle = utf8.encode(marker);
    outer:
    for (var i = 0; i <= bytes.length - needle.length; i++) {
      for (var j = 0; j < needle.length; j++) {
        if (bytes[i + j] != needle[j]) continue outer;
      }
      return i ~/ size + 1;
    }
    throw StateError('$marker not found');
  }

  test('a sound database opens without a repair', () async {
    await seed();
    final database = await AppDatabase.open(filePath: path);
    expect(database.repair, isNull);
    await database.close();
  });

  test('a damaged cache table is rebuilt and the unsent work is kept',
      () async {
    await seed(cacheRows: 40);
    final size = await pageSize();
    await breakPage(await rootPage(AppDatabase.cacheTable), size);

    final database = await AppDatabase.open(filePath: path);
    final repair = database.repair!;
    expect(repair.outboxKept, 3);
    expect(repair.outboxComplete, isTrue);
    expect(repair.photosKept, 1);

    final db = database.db;
    final check = await db.rawQuery('PRAGMA integrity_check');
    expect(check.first.values.first, 'ok');
    final outbox = await db.query(AppDatabase.outboxTable, orderBy: 'seq');
    expect(outbox.map((row) => row['op_id']), <String>['op-1', 'op-2', 'op-3']);
    expect(outbox.map((row) => row['seq']), <int>[1, 2, 3]);
    final photo = await db.query(AppDatabase.pendingPhotosTable);
    expect(photo.single['bytes'], <int>[1, 2, 3]);
    // The cache table itself is readable again.
    await db.query(AppDatabase.cacheTable);
    final fingerprint = await db.query(
      AppDatabase.cacheTable,
      where: 'key = ?',
      whereArgs: <Object?>['awf_private:hierarchy_sha256:farm'],
    );
    expect(fingerprint, isEmpty);

    // New work queues after the kept rows.
    await db.insert(AppDatabase.outboxTable, <String, Object?>{
      'op_id': 'op-new',
      'kind': 'k',
      'payload': '{}',
      'status': 'pending',
      'attempts': 0,
      'created_at': 9,
    });
    final last = await db.query(AppDatabase.outboxTable,
        orderBy: 'seq DESC', limit: 1);
    expect(last.single['seq'], 4);
    await database.close();

    // The repaired file stays sound across restarts.
    final reopened = await AppDatabase.open(filePath: path);
    expect(reopened.repair, isNull);
    await reopened.close();
  });

  test('clean cache rows survive a repair', () async {
    await seed(outboxRows: 60, cacheRows: 2);
    final size = await pageSize();
    await breakPage(pageOf('OUTBOX-ROW-0030', size), size);

    final database = await AppDatabase.open(filePath: path);
    expect(database.repair!.cacheKept, 2);
    final kept = await database.db.query(AppDatabase.cacheTable);
    expect(kept.map((row) => row['key']), containsAll(<String>[
      'awf_private:inspection_task:1',
      'awf_private:inspection_task:2',
    ]));
    await database.close();
  });

  test('a damaged outbox page loses only the rows on that page', () async {
    await seed(outboxRows: 60);
    final size = await pageSize();
    await breakPage(pageOf('OUTBOX-ROW-0030', size), size);

    final database = await AppDatabase.open(filePath: path);
    final repair = database.repair!;
    expect(repair.outboxComplete, isFalse);
    final ops = (await database.db.query(AppDatabase.outboxTable,
            orderBy: 'seq'))
        .map((row) => row['op_id'])
        .toList();
    expect(ops, isNot(contains('op-30')));
    expect(ops, containsAll(<String>['op-1', 'op-60']));
    // At most a few rows share a page with row 30.
    expect(ops.length, greaterThan(50));
    expect(repair.outboxKept, ops.length);
    await database.close();
  });

  test('a file too damaged to open is replaced with an empty one', () async {
    await seed();
    final bytes = File(path).readAsBytesSync();
    for (var i = 0; i < 100; i++) {
      bytes[i] = 0x42;
    }
    File(path).writeAsBytesSync(bytes, flush: true);

    final database = await AppDatabase.open(filePath: path);
    expect(database.repair, isNotNull);
    expect(await database.db.query(AppDatabase.outboxTable), isEmpty);
    await database.close();
  });

  test('isDatabaseCorruption recognises damage, also when wrapped', () async {
    await seed(cacheRows: 40);
    final size = await pageSize();
    await breakPage(await rootPage(AppDatabase.cacheTable), size);

    final db = await openDatabase(path);
    Object? damaged;
    try {
      await db.query(AppDatabase.cacheTable);
    } catch (error) {
      damaged = error;
    }
    expect(damaged, isNotNull);
    expect(isDatabaseCorruption(damaged), isTrue);
    expect(
      isDatabaseCorruption(OperationFailure(
        OperationFailureKind.unexpected,
        'save failed',
        cause: damaged,
      )),
      isTrue,
    );

    Object? duplicate;
    try {
      await db.insert(AppDatabase.outboxTable, <String, Object?>{
        'op_id': 'op-1',
        'kind': 'k',
        'payload': '{}',
        'status': 'pending',
        'attempts': 0,
        'created_at': 1,
      });
    } catch (error) {
      duplicate = error;
    }
    expect(duplicate, isNotNull);
    expect(isDatabaseCorruption(duplicate), isFalse);
    expect(isDatabaseCorruption(StateError('nope')), isFalse);
    await db.close();
  });
}
