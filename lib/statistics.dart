import 'dart:math';
import 'hundred/attempt.dart';
import 'program.dart';

// UTC midnight represents a calendar label, never a converted instant.
DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);
DateTime civil(String date) => dateOnly(DateTime.parse(date));

class Score {
  Score(this.exercise, this.raw, {int offset = 0})
    : free = raw['practice'] ?? raw['free'] ?? false,
      level = raw['level'] + offset,
      count = exercise == digits
          ? 0
          : raw['count'] ?? (exercise == arithmetic ? 100 : 0),
      elapsed = raw['elapsed'] ?? raw['total'],
      errors = raw['errors'] ?? 0,
      time = DateTime.parse(raw['finished'] ?? raw['end'] ?? raw['start']);
  final Json raw;
  final String exercise;
  final int level, count, elapsed, errors;
  final DateTime time;
  final bool free;
  bool get legacyTime => raw['finished'] == null && raw['end'] == null;
  late final date = free
      ? dateOnly(time)
      : civil(raw['program'] ?? raw['start']);
  String get id => '$free/$exercise/${raw["start"]}';
  (bool, String, int, int) get group => (free, exercise, level, count);
  String get settings =>
      'Уровень $level${count == 0 ? "" : " · $count примеров"}';
}

int intensity(int amount, bool volume) {
  if (amount <= 0) return 0;
  final limits = volume
      ? const [50, 100, 150]
      : const [300000, 600000, 1200000];
  return 1 + limits.where((n) => amount >= n).length;
}

class DayStats {
  DayStats(this.plan);
  final List<String>? plan;
  final rows = <Score>[];
  int elapsed = 0, count = 0;
  bool protected = false;
  bool get complete =>
      plan != null &&
      plan!.isNotEmpty &&
      plan!.every((id) => rows.any((s) => s.exercise == id));
  bool get unknown => plan == null && rows.isNotEmpty;
  void add(Score s) {
    rows.add(s);
    elapsed += s.elapsed;
    count += s.count;
  }
}

class History {
  History(
    Iterable<Score> input,
    this.free,
    this.today,
    Map<String, List<String>> plans,
  ) {
    if (!free) {
      for (final e in plans.entries) {
        days[civil(e.key)] = DayStats(e.value);
      }
    }
    final sorted = input.where((s) => s.free == free).toList()
      ..sort((a, b) {
        final c = a.time.compareTo(b.time);
        return c == 0 ? a.id.compareTo(b.id) : c;
      });
    final seen = <String>{};
    for (final s in sorted) {
      if (!seen.add(s.id)) continue;
      (days[s.date] ??= DayStats(null)).add(s);
      (byExercise[s.exercise] ??= []).add(s);
      total += s.elapsed;
      solved += s.count;
      attempts++;
      final previous = records[s.group];
      before[s.id] = previous;
      if (s.errors == 0 && (previous == null || s.elapsed < previous)) {
        records[s.group] = s.elapsed;
        gold.add(s.id);
      }
    }
    if (free || days.isEmpty) return;
    first = days.keys.reduce((a, b) => a.isBefore(b) ? a : b);
    for (
      var d = first!;
      !d.isAfter(today);
      d = d.add(const Duration(days: 1))
    ) {
      final data = days[d];
      if (data?.complete == true) {
        full++;
        fullTime += data!.elapsed;
        best = max(best, ++streak);
      } else if (data?.unknown == true) {
        // A missing historical assignment cannot establish a full program.
        streak = 0;
        recharge = null;
      } else if (d != today) {
        if (available(d)) {
          (days[d] ??= DayStats(null)).protected = true;
          recharge = d.add(const Duration(days: 7));
        } else {
          streak = 0;
          recharge = null;
        }
      }
    }
  }
  final bool free;
  final DateTime today;
  DateTime? first, recharge;
  final days = <DateTime, DayStats>{};
  final byExercise = <String, List<Score>>{};
  final records = <(bool, String, int, int), int>{};
  final before = <String, int?>{};
  final gold = <String>{};
  int total = 0,
      solved = 0,
      attempts = 0,
      full = 0,
      fullTime = 0,
      streak = 0,
      best = 0;
  int? get average => full == 0 ? null : (fullTime / full).round();
  bool available(DateTime date) =>
      streak >= 7 && (recharge == null || !date.isBefore(recharge!));
  List<Score> points(String exercise, int count, int? level, int period) {
    final from = today.subtract(Duration(days: period - 1));
    return (byExercise[exercise] ?? <Score>[])
        .where(
          (s) =>
              s.count == count &&
              (level == null || s.level == level) &&
              (period == 0 || !s.date.isBefore(from)) &&
              !s.date.isAfter(today),
        )
        .toList();
  }

  String impact(Score s) {
    final old = before[s.id];
    if (s.errors > 0)
      return old == null
          ? 'Для первого рекорда пройди упражнение без ошибок'
          : 'Были ошибки · Рекорд ${clock(old)}';
    if (old == null) return 'Первый рекорд';
    final delta = old - s.elapsed;
    if (delta == 0) return 'Рекорд повторён';
    final seconds = (delta.abs() / 1000)
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), '')
        .replaceAll('.', ',');
    return delta > 0
        ? 'Новый рекорд · быстрее на $seconds с'
        : 'Рекорд ${clock(old)} · до него $seconds с';
  }
}
