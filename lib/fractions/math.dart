import 'dart:math';
import '../hundred/attempt.dart';

abstract interface class ExerciseKind {
  String get title;
  String get id;
}

enum Kind implements ExerciseKind {
  reduce('Сокращение дробей'),
  add('Сложение и вычитание дробей'),
  product('Умножение и деление дробей'),
  compare('Сравнение дробей');

  const Kind(this.title);
  @override
  final String title;
  @override
  String get id => 'fraction-$name';
}

class Ratio {
  const Ratio(this.n, this.d);
  final int n, d;
  int compare(Ratio b) => (n * b.d).compareTo(b.n * d);
  Ratio get simple {
    final g = n.gcd(d);
    return Ratio(n ~/ g, d ~/ g);
  }

  @override
  String toString() => d == 1 ? '$n' : '$n/$d';
}

enum Verdict {
  correct('Верно'),
  wrong('Ошибка'),
  missing('Допишите знаменатель'),
  zero('Замените нулевой знаменатель'),
  reduce('Сократите дробь'),
  integer('Запишите ответ целым числом'),
  unknown('Не удалось прочитать'),
  precision('Слишком много знаков после запятой'),
  incomplete('Допишите ответ'),
  mixed('Дробная часть должна быть правильной');

  const Verdict(this.label);
  final String label;
  bool get retryWithoutError => this != correct && this != wrong;
}

// Preserve the submitted form until after the exact value check.
String? mixedForm(String answer) {
  final pair = answer.split('/');
  if (pair.length != 2) return null;
  final n = int.parse(pair.first), d = int.parse(pair.last);
  if (n <= d || n % d == 0) return null;
  return '${n ~/ d} ${n % d}/$d';
}

String normalizeReading(String s) => s
    .trim()
    .replaceAll(RegExp(r'[\s\u00a0\u202f]+'), ' ')
    .replaceAll(RegExp(r' */ *'), '/');

Verdict check(String answer, String raw) {
  if (answer == '<' || answer == '>')
    return raw == answer ? Verdict.correct : Verdict.wrong;
  if (raw == '?') return Verdict.unknown;
  if (raw.endsWith('/')) return Verdict.missing;
  if (!RegExp(r'^(?:[0-9]+ )?[0-9]+/[0-9]+$|^[0-9]+$').hasMatch(raw))
    return Verdict.incomplete;
  final parts = raw.split(RegExp('[ /]')).map(BigInt.parse).toList();
  final d = parts.length == 1 ? BigInt.one : parts.last;
  if (d == BigInt.zero) return Verdict.zero;
  final n = parts.length == 3 ? parts[1] : parts.first;
  final total = n + (parts.length == 3 ? parts.first * d : BigInt.zero);
  final target = answer.split('/').map(BigInt.parse).toList();
  if (total * (target.length == 1 ? BigInt.one : target.last) !=
      target.first * d)
    return Verdict.wrong;
  if (parts.length > 1) {
    if (d == BigInt.one) return Verdict.integer;
    if (n.gcd(d) != BigInt.one) return Verdict.reduce;
    if (parts.length == 3 && n >= d) return Verdict.mixed;
  }
  return Verdict.correct;
}

typedef Pair = (Ratio, Ratio?);
Ratio compute(Ratio a, String op, Ratio? b) {
  if (b == null) return a.simple;
  return switch (op) {
    '+' => Ratio(a.n * b.d + b.n * a.d, a.d * b.d),
    '−' => Ratio(a.n * b.d - b.n * a.d, a.d * b.d),
    '×' => Ratio(a.n * b.n, a.d * b.d),
    '÷' => Ratio(a.n * b.d, a.d * b.n),
    _ => throw ArgumentError(op),
  }.simple;
}

Iterable<Pair> candidates(Kind k, int level, String op) sync* {
  final i = level - 1;
  if (k == Kind.reduce) {
    final limit = [30, 100, 250][i];
    for (int n = 2; n <= limit; n++) {
      for (int d = 2; d <= limit; d++) {
        final g = n.gcd(d);
        if (i == 0
            ? const {2, 3, 5}.contains(g)
            : g >= 2 && g <= [5, 12, 50][i])
          yield (Ratio(n, d), null);
      }
    }
    return;
  }
  final limit = k == Kind.add ? [10, 12, 20][i] : [10, 15, 25][i];
  final fractions = [
    for (int d = 2; d <= limit; d++)
      for (int n = 1; n < d; n++)
        if (k == Kind.compare || n.gcd(d) == 1) Ratio(n, d),
  ];
  for (final a in fractions) {
    for (final b in fractions) {
      final multiple = max(a.d, b.d) % min(a.d, b.d) == 0;
      final cmp = a.compare(b);
      if (k == Kind.compare) {
        if (i > 0 && (a.n == b.n || a.d == b.d || multiple != (i == 1)))
          continue;
        if (cmp == 0 || op != (cmp < 0 ? '<' : '>')) continue;
      } else if (k == Kind.add) {
        if (a.n == b.n || a.d == b.d) continue;
        if (i == 1 && !multiple) continue;
        if (i == 2 && (multiple || a.d * b.d ~/ a.d.gcd(b.d) > 100)) continue;
        if (op == '+' ? cmp > 0 : cmp <= 0) continue;
      } else {
        if (op == '×' && cmp > 0) continue;
        if (compute(a, op, b).d > [50, 100, 250][i]) continue;
      }
      yield (a, b);
    }
  }
}

List<Json> generate(
  Kind kind,
  int level,
  int count,
  Random rng, {
  String? force,
}) {
  final pools = <String, List<Pair>>{};
  return List.generate(count, (_) {
    final op =
        force ??
        switch (kind) {
          Kind.reduce => '',
          Kind.add => rng.nextBool() ? '+' : '−',
          Kind.product => rng.nextBool() ? '×' : '÷',
          Kind.compare => rng.nextBool() ? '<' : '>',
        };
    final pool = pools.putIfAbsent(
      op,
      () => candidates(kind, level, op).toList(),
    );
    if (pool.isEmpty) throw ArgumentError('No valid tasks for $op');
    final index = rng.nextInt(pool.length);
    var (a, b) = pool[index];
    if (kind == Kind.add || kind == Kind.product) {
      pool[index] = pool.last;
      pool.removeLast();
      if ((op == '+' || op == '×') && rng.nextBool()) {
        final temp = a;
        a = b!;
        b = temp;
      }
    }
    final compare = kind == Kind.compare;
    final value = compare ? null : compute(a, op, b);
    final choices = <String>{};
    if (value != null) {
      choices.add(value.toString());
      for (int step = 1; choices.length < 3; step++) {
        for (final delta in [-step, step]) {
          if (value.n + delta > 0 && choices.length < 3)
            choices.add(Ratio(value.n + delta, value.d).simple.toString());
        }
      }
    }
    return <String, dynamic>{
      'left': a.toString(),
      'right': b?.toString(),
      'op': compare ? '□' : op,
      'answer': value?.toString() ?? op,
      'choices': choices.toList()..shuffle(rng),
    };
  });
}
