import 'dart:math';

enum Level { one, two, three, four, five }

enum Operation { add, subtract, multiply, divide }

final class Exercise {
  final int left;
  final Operation operation;
  final int right;

  Exercise(this.left, this.operation, this.right) {
    if (operation == Operation.divide && (right == 0 || left % right != 0)) {
      throw ArgumentError('Для целого ответа нужно деление без остатка');
    }
  }

  int get answer => switch (operation) {
    Operation.add => left + right,
    Operation.subtract => left - right,
    Operation.multiply => left * right,
    Operation.divide => left ~/ right,
  };
}

typedef Rule = Exercise Function(Random random, int index);

final class Generator {
  final Map<Level, Rule> _rules;

  Generator(Map<Level, Rule> rules) : _rules = Map.unmodifiable(rules) {
    for (final level in Level.values) {
      if (!_rules.containsKey(level)) {
        throw ArgumentError('Отсутствует правило для ${level.name}');
      }
    }
  }

  List<Exercise> generate(Level level, {Random? random}) {
    final source = random ?? Random();
    final rule = _rules[level]!;
    return List.unmodifiable(List.generate(100, (i) => rule(source, i)));
  }
}
