import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../config/env.dart';

/// Disposable JSON data. Only a digest of the session identifier reaches SQLite.
class SessionCache {
  SessionCache(String token)
    : _scope = sha256.convert(utf8.encode('${Env.apiUrl}\n$token')).toString();

  final String _scope;
  bool _closed = false;
  static int get _now => DateTime.now().millisecondsSinceEpoch;
  static Future<Database?>? _opening;
  static Future<Database?> get _database async {
    final pending = _opening ??= _open();
    final db = await pending;
    if (db == null && identical(_opening, pending)) _opening = null;
    return db;
  }

  static Future<Database?> _open() async {
    if (kIsWeb ||
        !const {
          TargetPlatform.android,
          TargetPlatform.iOS,
          TargetPlatform.macOS,
        }.contains(defaultTargetPlatform)) {
      return null;
    }
    try {
      final directory = await getTemporaryDirectory();
      return await openDatabase(
        '${directory.path}/music_cache.db',
        version: 1,
        onCreate: (db, _) => db.execute('''
          CREATE TABLE entries (
            scope TEXT NOT NULL, name TEXT NOT NULL, value TEXT NOT NULL,
            expires INTEGER NOT NULL, PRIMARY KEY (scope, name)
          )
        '''),
        onOpen: (db) async {
          await db.delete('entries', where: 'expires <= ?', whereArgs: [_now]);
        },
      );
    } catch (_) {
      return null; // Missing plugins or unavailable disk must not block login.
    }
  }

  Future<T?> read<T>(String name, T Function(dynamic) decode) async {
    try {
      final db = await _database;
      if (db == null || _closed) return null;
      final rows = await db.query(
        'entries',
        columns: ['value'],
        where: 'scope = ? AND name = ? AND expires > ?',
        whereArgs: [_scope, name, _now],
      );
      if (rows.isEmpty || _closed) return null;
      return decode(jsonDecode(rows.single['value'] as String));
    } catch (_) {
      return null; // Incompatible or damaged data is a cache miss.
    }
  }

  Future<void> write(String name, Object data, Duration ttl) async {
    try {
      final db = await _database;
      if (db == null || _closed) return;
      final encoded = jsonEncode(data);
      if (utf8.encode(encoded).length > 2 * 1024 * 1024) {
        await remove(name);
        return;
      }
      await db.transaction((tx) async {
        await tx.insert('entries', {
          'scope': _scope,
          'name': name,
          'value': encoded,
          'expires': _now + ttl.inMilliseconds,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await tx.delete('entries', where: 'expires <= ?', whereArgs: [_now]);
        // Bound the total JSON payload across sessions, retaining newest writes.
        final sizes = await tx.rawQuery(
          'SELECT rowid, length(CAST(value AS BLOB)) AS bytes FROM entries ORDER BY rowid DESC',
        );
        var total = 0;
        for (final (index, row) in sizes.indexed) {
          total += row['bytes'] as int;
          if (index >= 1024 || total > 16 * 1024 * 1024) {
            await tx.delete(
              'entries',
              where: 'rowid <= ?',
              whereArgs: [row['rowid']],
            );
            break;
          }
        }
      });
    } catch (_) {
      // The network result remains usable if the disk is full.
    }
  }

  Future<void> remove(String name) async {
    try {
      final db = await _database;
      await db?.delete(
        'entries',
        where: 'scope = ? AND name = ?',
        whereArgs: [_scope, name],
      );
    } catch (_) {}
  }

  Future<void> clear() async {
    _closed = true;
    try {
      final db = await _database;
      await db?.delete('entries', where: 'scope = ?', whereArgs: [_scope]);
    } catch (_) {}
  }
}
