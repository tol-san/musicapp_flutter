import 'dart:convert';

import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../config/env.dart';

// User choices survive cache eviction and token rotation.
class ListenerLibrary {
  ListenerLibrary(int userId) : scope = '${Env.apiUrl}/$userId';
  final String scope;
  static Future<void> _writes = Future.value();

  Future<Database> _open() async {
    final directory = await getApplicationSupportDirectory();
    return openDatabase(
      '${directory.path}/listener.db',
      version: 1,
      onCreate: (db, _) => db.execute(
        'CREATE TABLE library(scope TEXT PRIMARY KEY, data TEXT NOT NULL)',
      ),
    );
  }

  Future<Map<String, dynamic>?> read() async {
    try {
      await _writes;
      final db = await _open();
      final rows = await db.query(
        'library',
        where: 'scope=?',
        whereArgs: [scope],
      );
      if (rows.isNotEmpty) {
        return jsonDecode(rows.first['data'] as String) as Map<String, dynamic>;
      }
    } catch (_) {}
    return null;
  }

  Future<void> save(Map<String, dynamic> data) {
    final snapshot = jsonEncode(data);
    return _writes = _writes
        .then((_) async {
          final db = await _open();
          await db.insert('library', {
            'scope': scope,
            'data': snapshot,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        })
        .catchError((Object _) {});
  }
}
