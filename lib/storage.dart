import 'best_buy.dart';
import 'dart:convert';
import 'digits.dart';
import 'package:sqflite/sqflite.dart';

import 'hundred/attempt.dart';
import 'hundred/generator.dart';

abstract interface class Storage {
  Future<void> save(
    Level level,
    Attempt? attempt, {
    Json? result,
    AnswerMode mode = AnswerMode.keyboard,
    DisplayMode display = DisplayMode.single,
    int count = 100,
  });
}

class LocalData implements Storage {
  LocalData(this.db);
  final Database db;
  bool temporaryDrafts = false;
  late final buy = BuyData(db);
  late final search = SearchData(db);
  Level level = Level.one;
  AnswerMode mode = AnswerMode.keyboard;
  DisplayMode display = DisplayMode.single;
  int count = 100;
  Attempt? draft;
  final List<Json> history = [];

  static Future<LocalData> open({String path = 'training.db'}) async {
    const searchSchema =
        'CREATE TABLE digit_search (id TEXT PRIMARY KEY, data TEXT NOT NULL)';
    final db = await openDatabase(
      path,
      version: 5,

      onUpgrade: (db, old, _) async {
        await db.execute(searchSchema);
        if (old < 4)
          await db.execute(
            "ALTER TABLE state ADD COLUMN count INTEGER NOT NULL DEFAULT 100",
          );
        if (old < 3) {
          await db.execute(
            "ALTER TABLE state ADD COLUMN display TEXT NOT NULL DEFAULT 'single'",
          );
        }
        if (old < 2)
          await db.execute(
            "ALTER TABLE state ADD COLUMN mode TEXT NOT NULL DEFAULT 'keyboard'",
          );
      },
      onCreate: (db, version) async {
        await db.execute(searchSchema);
        await db.execute(
          "CREATE TABLE state (id INTEGER PRIMARY KEY, level INTEGER, count INTEGER NOT NULL DEFAULT 100, draft TEXT, mode TEXT NOT NULL DEFAULT 'keyboard', display TEXT NOT NULL DEFAULT 'single')",
        );
        await db.execute(
          'CREATE TABLE history (id TEXT PRIMARY KEY, result TEXT)',
        );
      },
    );
    final data = LocalData(db);
    await data.search.load();
    await data.buy.load();
    final state = await db.query('state');
    if (state.isNotEmpty) {
      data.count = state.single["count"] as int;
      data.level = Level.values[state.single['level'] as int];
      data.mode = AnswerMode.values.byName(state.single['mode'] as String);
      data.display = DisplayMode.values.byName(
        state.single['display'] as String,
      );
      final raw = state.single['draft'] as String?;
      if (raw != null) data.draft = Attempt.restore(jsonDecode(raw));
    }
    for (final row in await db.query('history', orderBy: 'id DESC')) {
      final Json result = jsonDecode(row['result'] as String);
      // Earlier builds included a penalty in total. Keep the original raw time.
      result['total'] = result['elapsed'] ?? result['total'];
      data.history.add(result);
    }
    return data;
  }

  // Snapshot before scheduling I/O. One transaction replaces the draft with
  // the result, so a restart never restores a finished attempt.
  @override
  Future<void> save(
    Level level,
    Attempt? attempt, {
    Json? result,
    AnswerMode mode = AnswerMode.keyboard,
    DisplayMode display = DisplayMode.single,
    int count = 100,
  }) {
    this.level = level;
    this.mode = mode;
    this.display = display;
    this.count = count;
    this.draft = attempt;
    final draft = temporaryDrafts || attempt == null
        ? null
        : jsonEncode(attempt.toJson());
    return db.transaction((tx) async {
      await tx.insert('state', {
        'id': 1,
        'level': level.index,
        'mode': mode.name,
        'display': display.name,
        'count': count,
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
