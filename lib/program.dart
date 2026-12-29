import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'hundred/attempt.dart';

const anyExercise = '?';
const arithmetic = 'hundred';
const digits = 'digits';
const coded = 'coded-arithmetic';
const price = 'price-per-kg';

int totalTime(Iterable<Json> rows) =>
    rows.fold(0, (sum, r) => sum + (r['elapsed'] as int));

class Catalog {
  Catalog(this.categories);
  final Map<String, String> categories;
  List<String> get standard => [
    arithmetic,
    digits,
    if (categories.containsKey(price))
      price
    else if (categories.containsKey(coded))
      coded,
  ];

  bool valid(List<String> rules) {
    if (rules.isEmpty || rules.length > min(categories.length, 15))
      return false;
    final left = Map.of(categories);
    for (final r in rules.where((r) => !r.startsWith('?'))) {
      if (left.remove(r) == null) return false;
    }
    for (final c in categories.values.toSet()) {
      if (rules.where((r) => r == '?$c').length >
          left.values.where((v) => v == c).length)
        return false;
    }
    return rules.every(
      (r) =>
          !r.startsWith('?') ||
          r == '?' ||
          categories.containsValue(r.substring(1)),
    );
  }

  List<String> resolve(List<String> rules, Random random) {
    if (!valid(rules)) throw ArgumentError.value(rules);
    final remaining =
        categories.keys.where((id) => !rules.contains(id)).toList()
          ..shuffle(random);
    final ids = List.of(rules);
    // Reserve category slots before unrestricted slots, preserving display order.
    for (final unrestricted in [false, true]) {
      for (var i = 0; i < ids.length; i++) {
        final r = ids[i];
        if (!r.startsWith('?') || (r == '?') != unrestricted) continue;
        ids[i] = remaining.firstWhere(
          (id) => unrestricted || categories[id] == r.substring(1),
        );
        remaining.remove(ids[i]);
      }
    }
    return ids;
  }
}

class Program {
  Program(this.db, this.catalog);
  final Database db;
  final Catalog catalog;
  String date = '';
  List<String>? custom, order;
  late List<String> rules;
  List<String> get future => custom ?? catalog.standard;
  int shown = 0;
  bool get started => order != null;

  final plans = <String, List<String>>{};
  bool yearly = false;

  Future<void> setYearly(bool value) async {
    await db.insert('stats_preferences', {
      'id': 1,
      'yearly': value ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    yearly = value;
  }

  Future<void> load(DateTime now, {List<String> legacy = const []}) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS shell (id INTEGER PRIMARY KEY, data TEXT NOT NULL)',
    );
    final rows = await db.query('shell');
    final Json j = rows.isEmpty
        ? {}
        : jsonDecode(rows.single['data'] as String);
    await db.execute(
      'CREATE TABLE IF NOT EXISTS daily_plans (date TEXT PRIMARY KEY, ids TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE IF NOT EXISTS stats_preferences (id INTEGER PRIMARY KEY, yearly INTEGER NOT NULL)',
    );
    yearly = (await db.query('stats_preferences')).firstOrNull?['yearly'] == 1;
    // Archive the last pre-upgrade assignment before rolling over the shell.
    if (j['order'] != null) {
      await db.insert('daily_plans', {
        'date': j['date'],
        'ids': jsonEncode(j['order']),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    for (final row in await db.query('daily_plans')) {
      plans[row['date'] as String] = List<String>.from(
        jsonDecode(row['ids'] as String),
      );
    }
    date = day(now);
    custom = (j['custom'] as List?)?.cast<String>();
    final same = j['date'] == date;
    rules = same ? List<String>.from(j['rules']) : List.of(future);
    shown = same ? j['shown'] : 0;
    order = same ? (j['order'] as List?)?.cast<String>() : null;
    if (rows.isEmpty && legacy.isNotEmpty) {
      rules = [...legacy, ...rules.where((id) => !legacy.contains(id))];
      order = List.of(rules);
    }
    await save();
  }

  Future<void> edit(List<String>? next) async {
    if (!catalog.valid(next ?? catalog.standard)) throw ArgumentError();
    custom = next;
    if (!started) rules = List.of(future);
    await save();
  }

  Future<void> start() async {
    order ??= catalog.resolve(rules, Random());
    await save();
  }

  Future<void> save() async {
    final assigned = order;
    final key = date;
    final row = {
      'id': 1,
      'data': jsonEncode({
        'date': date,
        'rules': rules,
        'custom': custom,
        'order': order,
        'shown': shown,
      }),
    };
    await db.transaction((tx) async {
      await tx.insert(
        'shell',
        row,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (assigned != null) {
        await tx.insert('daily_plans', {
          'date': key,
          'ids': jsonEncode(assigned),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    if (assigned != null) plans[key] = assigned;
  }
}
