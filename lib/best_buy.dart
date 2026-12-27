import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import 'hundred/attempt.dart' show Json, day;
import 'shopping.dart';

bool validComparison(int level, List<Offer> offers) {
  if (offers.length != level + 1) return false;
  for (final o in offers) {
    if (o.grams < 50 ||
        o.grams > 2000 ||
        o.grams == 1000 ||
        level == 1 && !easyWeights.contains(o.grams) ||
        level == 2 && o.grams % 10 != 0 ||
        o.price * 20 < o.grams ||
        o.price > 5 * o.grams)
      return false;
  }
  final sorted = [...offers]..sort();
  final a = sorted.first.price * sorted[1].grams,
      b = sorted[1].price * sorted.first.grams;
  final (low, high) = ranges[level - 1];
  return low * a <= 100 * (b - a) && 100 * (b - a) <= high * a;
}

const ranges = [(20, 30), (10, 15), (3, 5)];
List<Offer> comparison(int level, Random rng) {
  for (int trial = 0; trial < 32; trial++) {
    final (low, high) = ranges[level - 1];
    final grams = packageWeight(level, rng);
    final minPrice = (grams + 19) ~/ 20;
    final first = Offer(
      minPrice + rng.nextInt(grams * 500 ~/ (100 + low) - minPrice + 1),
      grams,
    );
    final offers = [first];
    // Bound whole-ruble prices using the exact unit cost of the cheapest pack.
    for (int i = 1; i <= level; i++) {
      final weight = packageWeight(level, rng);
      final numerator = first.price * weight;
      final denominator = 100 * grams;
      final lower = (numerator * (100 + low) + denominator - 1) ~/ denominator;
      final upper = i == 1
          ? min(5 * weight, numerator * (100 + high) ~/ denominator)
          : 5 * weight;
      if (upper < lower) break;
      final offer = Offer(lower + rng.nextInt(upper - lower + 1), weight);
      if (offers.any((o) => o.compareTo(offer) == 0)) break;
      offers.add(offer);
    }
    if (validComparison(level, offers)) return offers..shuffle(rng);
  }
  return [
    for (final p in [
      [200, 250],
      [200, 224, 260],
      [200, 208, 220, 240],
    ][level - 1])
      Offer(p, 500),
  ]..shuffle(rng);
}

class BuyAttempt {
  BuyAttempt(this.level, this.free, this.rounds, this.start);
  final int level;
  final bool free;
  final List<List<Offer>> rounds;
  final DateTime start;
  int done = 0, errors = 0, elapsed = 0;
  List<Offer> get current => rounds[done];
  bool choose(int index) {
    final right = current.every((o) => current[index].compareTo(o) <= 0);
    if (!right) errors++;
    done++;
    return right;
  }

  Json get summary => {
    'start': start.toIso8601String(),
    'level': level,
    'free': free,
    'count': rounds.length,
    'errors': errors,
    'elapsed': elapsed,
  };
  Json get snapshot => {...summary, 'done': done, 'rounds': rounds};
  factory BuyAttempt.restore(Json j) =>
      BuyAttempt(j['level'], j['free'], [
          for (final row in j['rounds'])
            [for (final p in row) Offer(p[0], p[1])],
        ], DateTime.parse(j['start']))
        ..done = j['done']
        ..errors = j['errors']
        ..elapsed = j['elapsed'];
}

class BuyData {
  BuyData(this.db);
  final Database db;
  int dailyLevel = 1, freeLevel = 1, length = 10;
  bool free = false;
  int get level => free ? freeLevel : dailyLevel;
  set level(int value) {
    if (free) {
      freeLevel = value;
    } else {
      dailyLevel = value;
    }
  }

  BuyAttempt? dailyDraft, practice;
  BuyAttempt? get draft => free ? practice : dailyDraft;
  set draft(BuyAttempt? value) {
    if (free) {
      practice = value;
    } else {
      dailyDraft = value;
    }
  }

  final history = <Json>[];
  bool get completed => history.any(
    (r) => !r['free'] && r['start'].startsWith(day(DateTime.now())),
  );
  int? get best {
    final times = history
        .where(
          (r) =>
              r['level'] == level &&
              r['free'] == free &&
              r['count'] == (free ? length : 10) &&
              r['errors'] == 0,
        )
        .map((r) => r['elapsed'] as int);
    return times.isEmpty ? null : times.reduce(min);
  }

  BuyAttempt begin() {
    final rng = Random();
    return draft ??= BuyAttempt(
      level,
      free,
      List.generate(free ? length : 10, (_) => comparison(level, rng)),
      DateTime.now(),
    );
  }

  Future<void> load() async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS best_buy (id TEXT PRIMARY KEY, data TEXT NOT NULL)',
    );
    for (final row in await db.query('best_buy', orderBy: 'id DESC')) {
      final Json j = jsonDecode(row['data'] as String);
      if (row['id'] == 'settings') {
        dailyLevel = j['daily'];
        freeLevel = j['practice'];
        length = j['length'];
        if (j['draft'] != null) {
          draft = BuyAttempt.restore(j['draft']);
          free = draft!.free;
        }
      } else {
        history.add(j);
      }
    }
  }

  Future<void> save([Json? result]) {
    final state = jsonEncode({
      'daily': dailyLevel,
      'practice': freeLevel,
      'length': length,
      'draft': dailyDraft?.snapshot,
    });
    return db.transaction((tx) async {
      await tx.insert('best_buy', {
        'id': 'settings',
        'data': state,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (result != null)
        await tx.insert('best_buy', {
          'id': result['start'],
          'data': jsonEncode(result),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }
}
