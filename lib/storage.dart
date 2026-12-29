import 'percentages.dart';
import 'fractions/state.dart';
import 'fractions/math.dart';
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

class LocalData extends TrainingData {
  LocalData(Database db) : super(db, 1, 100);
  late final fractions = {for (final k in Kind.values) k: FractionData(db, k)};
  late final percentages = {
    for (final k in Percent.values) k: FractionData(db, k),
  };
  late final kg = TrainingData(db, 2, 10);
  late final buy = BuyData(db);
  late final search = SearchData(db);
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
    await db.execute(
      'CREATE TABLE IF NOT EXISTS fraction_data (exercise TEXT, slot TEXT, data TEXT NOT NULL, PRIMARY KEY(exercise,slot))',
    );
    for (final d in [...data.fractions.values, ...data.percentages.values]) {
      await d.load();
    }
    await data.search.load();
    await data.buy.load();
    for (final row in await db.query('state')) {
      if (row['id'] != 1 && row['id'] != 2) continue;
      final target = row['id'] == 2 ? data.kg : data;
      target.count = row["count"] as int;
      target.level = Level.values[row['level'] as int];
      target.mode = AnswerMode.values.byName(row['mode'] as String);
      target.display = DisplayMode.values.byName(row['display'] as String);
      final raw = row['draft'] as String?;
      if (raw != null) target.draft = Attempt.restore(jsonDecode(raw));
    }
    for (final row in await db.query('history', orderBy: 'id DESC')) {
      final Json result = jsonDecode(row['result'] as String);
      // Earlier builds included a penalty in total. Keep the original raw time.
      result['total'] = result['elapsed'] ?? result['total'];
      (result['kg'] == true ? data.kg : data).history.add(result);
    }
    return data;
  }
}

class TrainingData implements Storage {
  TrainingData(this.db, this.stateId, this.count);
  final Database db;
  final int stateId;
  bool temporaryDrafts = false;
  Level level = Level.one;
  AnswerMode mode = AnswerMode.keyboard;
  DisplayMode display = DisplayMode.single;
  int count;
  Attempt? draft;
  final List<Json> history = [];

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
        'id': stateId,
        'level': level.index,
        'mode': mode.name,
        'display': display.name,
        'count': count,
        'draft': draft,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (result != null) {
        await tx.insert('history', {
          'id': stateId == 1 ? result['start'] : 'kg-${result["start"]}',
          'result': jsonEncode(result),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }
}
