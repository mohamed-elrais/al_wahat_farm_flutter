// Crash-safety check for the web database (web/sqflite_sw.js).
//
// ?mode=write&db=<name> runs write transactions until the page or worker is killed;
// ?mode=check reports PRAGMA integrity_check in document.title. Driven by
// tool/web_harness/db_crash.js, which kills the worker mid-write over and
// over. Build: dart compile js -o <site>/main.dart.js tool/web_harness/db_crash.dart
// A plain Dart web page compiled with dart compile js, not a Flutter app, so
// it uses dart:html and sqflite_common (sqflite's own API) directly.
// ignore_for_file: avoid_web_libraries_in_flutter, depend_on_referenced_packages
import 'dart:html';
import 'dart:math';

import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

Future<void> main() async {
  final mode = Uri.base.queryParameters['mode'];
  Database db;
  try {
    db = await databaseFactoryFfiWeb.openDatabase(
      Uri.base.queryParameters['db'] ?? 'crash.db',
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, _) => db.execute(
            'CREATE TABLE t(id INTEGER PRIMARY KEY, k TEXT UNIQUE, v TEXT)'),
      ),
    );
  } catch (error) {
    document.title = 'CHECK open-failed $error';
    return;
  }
  if (mode == 'check') {
    try {
      final check = await db.rawQuery('PRAGMA integrity_check');
      final count = await db.rawQuery('SELECT count(*) AS c FROM t');
      document.title = 'CHECK ${check.first.values.first} ${count.first['c']}';
    } catch (error) {
      document.title = 'CHECK error $error';
    }
    return;
  }
  // ?big=1 writes values the size of the farm hierarchy cache, so saves
  // back up the way they do on a phone.
  final big = Uri.base.queryParameters['big'] == '1';
  final random = Random();
  var done = 0;
  document.title = 'WRITING 0';
  while (true) {
    await db.transaction((txn) async {
      for (var i = 0; i < 20; i++) {
        final id = random.nextInt(3000);
        await txn.insert(
          't',
          <String, Object?>{
            'id': id,
            'k': 'k$id',
            'v': 'v' * (big ? 20000 + random.nextInt(200000) : 200 + random.nextInt(6000)),
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.delete('t',
          where: 'id % 53 = ?', whereArgs: <Object?>[random.nextInt(53)]);
    });
    done++;
    document.title = 'WRITING $done';
  }
}
