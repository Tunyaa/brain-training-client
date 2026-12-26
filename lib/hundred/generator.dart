import 'dart:math';

enum Level { one, two, three, four, five }

typedef Expression = ({String text, int answer});
typedef Task = ({int number, Expression expression});

const _ops = '+−×÷';

int? _apply(int a, String op, int b) => switch (op) {
  '+' => a + b,
  '−' => a - b,
  '×' => a * b,
  '÷' => b != 0 && a % b == 0 ? a ~/ b : null,
  _ => throw ArgumentError(op),
};

String _number(int n) => n.toString().replaceFirst('-', '−');

Iterable<int> _range(int low, int high) sync* {
  for (var n = low; n <= high; n++) {
    yield n;
  }
}

Iterable<Expression> _catalog(Level level) sync* {
  if (level == Level.one || level == Level.two) {
    for (final a in level == Level.one ? _range(1, 9) : _range(10, 20)) {
      for (final b in _range(1, 9)) {
        yield (text: '$a + $b', answer: a + b);
        if (level == Level.two) yield (text: '$b + $a', answer: a + b);
        if (a >= b) yield (text: '$a − $b', answer: a - b);
      }
    }
    return;
  }
  if (level == Level.three) {
    for (final a in _range(1, 20)) {
      for (final b in _range(1, 20)) {
        for (final op in const ['+', '−']) {
          final first = _apply(a, op, b)!;
          if (first < 0) continue;
          for (final c in _range(1, 20)) {
            yield (text: '$a $op $b + $c', answer: first + c);
            if (first >= c) {
              yield (text: '$a $op $b − $c', answer: first - c);
            }
          }
        }
      }
    }
    return;
  }
  if (level != Level.four) throw ArgumentError(level);
  for (final sign in const [1, -1]) {
    for (final a in _range(2, 9)) {
      for (final b in _range(2, 9)) {
        final x = _number(sign * a);
        final dividend = _number(sign * a * b);
        for (final c in _range(1, 20)) {
          final z = _number(sign * c);
          for (final op in const ['+', '−']) {
            yield (
              text: '$x × $b $op $c',
              answer: _apply(sign * a * b, op, c)!,
            );
            yield (
              text: '$z $op $a × $b',
              answer: _apply(sign * c, op, a * b)!,
            );
            yield (
              text: '$dividend ÷ $b $op $c',
              answer: _apply(sign * a, op, c)!,
            );
            yield (
              text: '$z $op ${a * b} ÷ $b',
              answer: _apply(sign * c, op, a)!,
            );
          }
          if (c < 2 || c > 9) continue;
          final product = sign * a * b * c;
          yield (text: '$x × $b × $c', answer: product);
          yield (text: '${_number(product)} ÷ $b ÷ $c', answer: sign * a);
          yield (text: '$dividend ÷ $b × $c', answer: sign * a * c);
          final q = _apply(sign * a * b, '÷', c);
          if (q != null && q.abs() >= 2 && q.abs() <= 9) {
            yield (text: '$x × $b ÷ $c', answer: q);
          }
        }
      }
    }
  }
}

final _catalogs = <Level, List<Expression>>{};
List<Expression> catalog(Level level) =>
    _catalogs.putIfAbsent(level, () => List.unmodifiable(_catalog(level)));

// Each node counts spellings by result. Equal results retain their multiplicity.
final class _Node {
  final counts = <int, int>{};
  final String? op;
  final _Node? left, right;

  _Node.literal(int index, String parent, bool rhs)
    : op = null,
      left = null,
      right = null {
    final (min, max) = switch (parent) {
      '×' => (2, 12),
      '÷' => rhs ? (2, 12) : (1, 144),
      _ => (1, 50),
    };
    for (var i = min; i <= max; i++) {
      counts[i] = 1;
      if (index == 0) counts[-i] = 1;
    }
  }

  _Node.join(String operator, _Node a, _Node b)
    : op = operator,
      left = a,
      right = b {
    for (final x in a.counts.entries) {
      for (final y in b.counts.entries) {
        final v = _apply(x.key, operator, y.key);
        if (v != null) counts[v] = (counts[v] ?? 0) + x.value * y.value;
      }
    }
  }

  // Decode a uniform rank without constructing millions of expressions.
  void decode(int value, int rank, List<int> out) {
    if (op == null) {
      out.add(value);
      return;
    }
    for (final x in left!.counts.entries) {
      for (final y in right!.counts.entries) {
        if (_apply(x.key, op!, y.key) != value) continue;
        final size = x.value * y.value;
        if (rank < size) {
          left!.decode(x.key, rank ~/ y.value, out);
          right!.decode(y.key, rank % y.value, out);
          return;
        }
        rank -= size;
      }
    }
    throw StateError('Invalid expression rank');
  }
}

final class Scheme {
  static const brackets = [(0, 1), (1, 2), (2, 3), (0, 2), (1, 3)];
  final String signs;
  final (int, int) group;
  late final _Node _root = _build(0, 3, '', false);
  late final int count = _root.counts.values.reduce((a, b) => a + b);

  Scheme(int sequence, int position)
    : signs =
          _ops[RangeError.checkValueInInterval(sequence, 0, 63) ~/ 16] +
          _ops[sequence ~/ 4 % 4] +
          _ops[sequence % 4],
      group = brackets[position];

  // Split at the rightmost weakest operator, treating brackets as one term.
  _Node _build(int start, int end, String parent, bool rhs) {
    if (start == end) return _Node.literal(start, parent, rhs);
    var split = start;
    var lowest = 10;
    for (var i = start; i < end; i++) {
      final inside = i >= group.$1 && i < group.$2;
      final priority = (inside ? 2 : 0) + ('×÷'.contains(signs[i]) ? 1 : 0);
      if (priority <= lowest) {
        lowest = priority;
        split = i;
      }
    }
    final op = signs[split];
    return _Node.join(
      op,
      _build(start, split, op, false),
      _build(split + 1, end, op, true),
    );
  }

  Expression at(int rank) {
    RangeError.checkValueInInterval(rank, 0, count - 1);
    for (final entry in _root.counts.entries) {
      if (rank >= entry.value) {
        rank -= entry.value;
        continue;
      }
      final values = <int>[];
      _root.decode(entry.key, rank, values);
      final text = StringBuffer();
      for (var i = 0; i < 4; i++) {
        if (i > 0) text.write(' ${signs[i - 1]} ');
        if (group.$1 == i) text.write('(');
        text.write(_number(values[i]));
        if (group.$2 == i) text.write(')');
      }
      return (text: text.toString(), answer: entry.key);
    }
    throw StateError('Invalid rank');
  }
}

List<Task> generate(Level level, {Random? random, int count = 100}) {
  if (!const [25, 50, 100].contains(count))
    throw ArgumentError.value(count, "count");
  final rng = random ?? Random();
  Expression draw() {
    if (level == Level.five) {
      final scheme = Scheme(rng.nextInt(64), rng.nextInt(5));
      return scheme.at(rng.nextInt(scheme.count));
    }
    final pool = catalog(level);
    return pool[rng.nextInt(pool.length)];
  }

  return List.unmodifiable(
    List.generate(count, (i) => (number: i + 1, expression: draw())),
  );
}
