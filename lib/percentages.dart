import 'dart:math';
import 'hundred/attempt.dart';
import 'fractions/math.dart' show ExerciseKind, Verdict;

enum Percent implements ExerciseKind {
  part('Процент от числа'),
  whole('Число по проценту'),
  ratio('Процентное соотношение'),
  adjust('Увеличение и уменьшение числа на процент'),
  change('Процентное изменение');

  const Percent(this.title);
  @override
  final String title;
  @override
  String get id => 'percent-$name';
  String get unit => this == ratio || this == change ? '%' : '';
}

const rates = [1, 5, 10, 20, 25, 30, 40, 50, 60, 70, 75, 80, 90];
const limits = [0, 500, 1000, 5000];

String normalizeDecimal(String value) =>
    value.trim().replaceAll(RegExp('[−–—‐‑﹣－]'), '-').replaceAll('.', ',');

// Bounds and nearest answer are integer ticks at the level's precision.
class AnswerRange {
  const AnswerRange(this.scale, this.low, this.high, this.best, this.exact);
  final int scale, low, high, best;
  final bool exact;

  static AnswerRange? solve(
    int n,
    int d,
    int level, {
    bool integerOnly = false,
  }) {
    final scale = const [0, 1, 10, 100][level];
    final m = n.abs() * scale;
    if (m % d == 0) {
      final v = n * scale ~/ d;
      return AnswerRange(scale, v, v, v, true);
    }
    if (integerOnly) return null;
    final p = const [0, 5, 3, 1][level];
    // Round inward on the magnitude, then reflect the entire interval.
    final lo = (m * (100 - p) + 100 * d - 1) ~/ (100 * d);
    final hi = m * (100 + p) ~/ (100 * d);
    if (lo > hi) return null;
    final near = (2 * m + d) ~/ (2 * d);
    return n < 0
        ? AnswerRange(scale, -hi, -lo, -near, false)
        : AnswerRange(scale, lo, hi, near, false);
  }

  String format(int ticks) {
    final v = ticks.abs();
    final remainder = v % scale;
    final decimals = remainder
        .toString()
        .padLeft(scale.toString().length - 1, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return '${ticks < 0 ? "−" : ""}${v ~/ scale}${remainder == 0 ? "" : ",$decimals"}';
  }

  Verdict check(String raw, {required bool signed}) {
    final s = normalizeDecimal(raw);
    final match = RegExp(r'^([+-]?)([0-9]{1,9})(?:,([0-9]+))?$').firstMatch(s);
    if (match == null || (!signed && match[1]!.isNotEmpty))
      return Verdict.incomplete;
    final fraction = match[3] ?? '';
    final places = scale.toString().length - 1;
    if (fraction.length > places) return Verdict.precision;
    final v =
        int.parse(match[2]! + fraction.padRight(places, '0')) *
        (match[1] == '-' ? -1 : 1);
    return v >= low && v <= high ? Verdict.correct : Verdict.wrong;
  }

  List<String> options(Random rng) {
    final step = max(1, best.abs() ~/ 20);
    final left = low - step;
    final right = high + step;
    final other = best >= 0 && left <= 0 ? right + step : left;
    return [format(best), format(other), format(right)]..shuffle(rng);
  }
}

// For part and whole, a is the rate. For adjust, b is the signed rate.
AnswerRange? solvePercent(Percent kind, int level, int a, int b) {
  final limit = limits[level], cap = level == 3 ? 200 : 100;
  bool rate(int v) => level == 1 ? rates.contains(v) : v >= 1 && v <= cap;
  bool base(int v) => v >= 10 && v <= limit && (level != 1 || v % 10 == 0);
  bool valid(int v) => v >= 1 && v <= limit;
  switch (kind) {
    case Percent.part:
      if (!rate(a) || !base(b)) return null;
      return AnswerRange.solve(a * b, 100, level);
    case Percent.whole:
      if (!rate(a) || !valid(b) || 100 * b > limit * a) return null;
      return AnswerRange.solve(100 * b, a, level, integerOnly: level == 1);
    case Percent.ratio:
      if (!valid(a) || !valid(b) || 100 * a < b || 100 * a > cap * b)
        return null;
      return AnswerRange.solve(100 * a, b, level, integerOnly: level == 1);
    case Percent.adjust:
      if (!base(a) || !rate(b.abs()) || b < -99) return null;
      return AnswerRange.solve(a * (100 + b), 100, level);
    case Percent.change:
      final n = 100 * (b - a);
      if (a < 10 ||
          b < 10 ||
          a > limit ||
          b > limit ||
          n.abs() < a ||
          n < -99 * a ||
          n > cap * a)
        return null;
      return AnswerRange.solve(n, a, level, integerOnly: level == 1);
  }
}

String expression(Percent k, int a, int b, [String? answer]) {
  final x = answer ?? '□';
  return switch (k) {
    Percent.part => '$a% от $b${answer == null ? "" : " = $x"}',
    Percent.whole => '$a% от $x = $b',
    Percent.ratio => '$a = $x% от $b',
    Percent.adjust => '$a ${b < 0 ? "−" : "+"} ${b.abs()}% = $x',
    Percent.change =>
      '$a ${answer == null
          ? "±"
          : normalizeDecimal(x).startsWith("-")
          ? "−"
          : "+"} ${x.replaceFirst(RegExp(r"^[+−-]"), "")}% = $b',
  };
}

List<Json> generatePercent(Percent kind, int level, int count, Random rng) {
  final limit = limits[level], cap = level == 3 ? 200 : 100;
  final seen = <(int, int)>{};
  final tasks = <Json>[];
  int rate() =>
      level == 1 ? rates[rng.nextInt(rates.length)] : 1 + rng.nextInt(cap);
  int base() =>
      level == 1 ? 10 * (1 + rng.nextInt(50)) : 10 + rng.nextInt(limit - 9);
  int any() => 1 + rng.nextInt(limit);
  int signedRate() {
    if (level == 1) return rate() * (rng.nextBool() ? 1 : -1);
    final index = rng.nextInt(cap + 99);
    return index < 99 ? index - 99 : index - 98;
  }

  // Uniform rejection sampling keeps memory proportional to the session.
  while (tasks.length < count) {
    final (a, b) = switch (kind) {
      Percent.part => (rate(), base()),
      Percent.whole => (rate(), any()),
      Percent.ratio => (any(), any()),
      Percent.adjust => (base(), signedRate()),
      Percent.change => (
        10 + rng.nextInt(limit - 9),
        10 + rng.nextInt(limit - 9),
      ),
    };
    final r = solvePercent(kind, level, a, b);
    if (r == null || !seen.add((a, b))) continue;
    final answer = r.format(r.best), unit = kind.unit;
    tasks.add({
      'a': a,
      'b': b,
      'prompt': expression(kind, a, b),
      'answer': answer,
      'solution': expression(kind, a, b, answer),
      if (!r.exact)
        'range':
            '≈ $answer$unit · от ${r.format(r.low)}$unit до ${r.format(r.high)}$unit',
      'choices': r.options(rng),
    });
  }
  return tasks;
}
