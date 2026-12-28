import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'hundred/attempt.dart' show Json, day;

class SearchAttempt {
  SearchAttempt(this.level, this.target, this.cells, this.start, this.free);

  static const pairs = ['69', '38', '56', '17', '08', '25', '35', '89'];
  factory SearchAttempt.generate(int level, bool free, Random rng) {
    final pair = pairs[rng.nextInt(8)];
    final side = rng.nextInt(2);
    final target = int.parse(pair[side]);
    final other = int.parse(pair[1 - side]);
    final extras = List.generate(10, (i) => i)
      ..remove(target)
      ..remove(other)
      ..shuffle(rng);
    final cells = [
      ...List.filled(level * 3, target),
      ...List.filled([27, 47, 63][level - 1], other),
      for (final digit in extras.take([0, 1, 3][level - 1]))
        ...List.filled(level == 2 ? 10 : 8, digit),
    ]..shuffle(rng);
    return SearchAttempt(level, target, cells, DateTime.now(), free);
  }

  final int level, target;
  final List<int> cells;
  final DateTime start;
  final bool free;
  int get columns => [5, 7, 8][level - 1];
  int elapsed = 0, errors = 0;
  final found = <int>{};
  final redUntil = <int, int>{};
  bool get done => found.length == level * 3;
  bool tap(int index, int ms) {
    if (done || found.contains(index) || (redUntil[index] ?? 0) > ms)
      return false;
    elapsed = ms;
    if (cells[index] == target) {
      found.add(index);
    } else {
      errors++;
      redUntil[index] = ms + 500;
    }
    return true;
  }

  Json get summary => {
    'start': start.toIso8601String(),
    'level': level,
    'free': free,
    'elapsed': elapsed,
    'errors': errors,
  };
  Json get snapshot => {
    ...summary,
    'target': target,
    'cells': cells,
    'found': found.toList(),
  };
  factory SearchAttempt.restore(Json j) =>
      SearchAttempt(
          j['level'],
          j['target'],
          List<int>.from(j['cells']),
          DateTime.parse(j['start']),
          j['free'],
        )
        ..elapsed = j['elapsed']
        ..errors = j['errors']
        ..found.addAll(List<int>.from(j['found']));
}

class SearchData {
  SearchData(this.db);
  final Database db;
  bool temporaryDrafts = false;
  int level = 1;
  SearchAttempt? draft;
  final history = <Json>[];
  bool get free =>
      history.any((r) => r['start'].startsWith(day(DateTime.now())));
  int? get best {
    final times = history
        .where((r) => r['level'] == level && !r['free'] && r['errors'] == 0)
        .map((r) => r['elapsed'] as int);
    return times.isEmpty ? null : times.reduce(min);
  }

  Future<void> load() async {
    for (final row in await db.query('digit_search', orderBy: 'id DESC')) {
      final Json data = jsonDecode(row['data'] as String);
      if (row['id'] == 'settings') {
        level = data['level'];
        if (data['draft'] != null) draft = SearchAttempt.restore(data['draft']);
      } else {
        history.add(data);
      }
    }
  }

  Future<void> save([Json? result]) {
    final state = jsonEncode({
      'level': level,
      'draft': temporaryDrafts ? null : draft?.snapshot,
    });
    return db.transaction((tx) async {
      await tx.insert('digit_search', {
        'id': 'settings',
        'data': state,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (result != null)
        await tx.insert('digit_search', {
          'id': result['start'],
          'data': jsonEncode(result),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
}
