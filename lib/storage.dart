import 'dart:convert';
import 'package:sqflite/sqflite.dart';

import 'hundred/attempt.dart';
import 'hundred/generator.dart';

abstract interface class Storage {
  Future<void> save(Level level, Attempt? attempt, {Json? result});
}

class LocalData implements Storage {
  LocalData(this.db);
  final Database db;
  Level level = Level.one;
  Attempt? draft;
  final List<Json> history = [];

  static Future<LocalData> open({String path = 'training.db'}) async {
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE state (id INTEGER PRIMARY KEY, level INTEGER, draft TEXT)',
        );
        await db.execute(
          'CREATE TABLE history (id TEXT PRIMARY KEY, result TEXT)',
        );
      },
    );
    final data = LocalData(db);
    final state = await db.query('state');
    if (state.isNotEmpty) {
      data.level = Level.values[state.single['level'] as int];
      final raw = state.single['draft'] as String?;
      if (raw != null) data.draft = Attempt.restore(jsonDecode(raw));
    }
    for (final row in await db.query('history', orderBy: 'id DESC')) {
      data.history.add(jsonDecode(row['result'] as String));
    }
    return data;
  }

  // Snapshot before scheduling I/O. One transaction replaces the draft with
  // the result, so a restart never restores a finished attempt.
  @override
  Future<void> save(Level level, Attempt? attempt, {Json? result}) {
    final draft = attempt == null ? null : jsonEncode(attempt.toJson());
    return db.transaction((tx) async {
      await tx.insert('state', {
        'id': 1,
        'level': level.index,
        'draft': draft,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (result != null) {
        await tx.insert('history', {
          'id': result['start'],
          'result': jsonEncode(result),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }
}
