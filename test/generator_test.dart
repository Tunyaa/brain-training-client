import 'dart:math';

import 'package:brain_training/hundred/generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rules = <Level, Rule>{
    for (final level in Level.values)
      level: (rng, i) => Exercise(level.index, Operation.add, i),
  };
  final generator = Generator(rules);

  for (final level in Level.values) {
    test('100 заданий по выбранному правилу ${level.name}', () {
      final set = generator.generate(level);
      expect(set, hasLength(100));
      expect(set.map((e) => e.left), everyElement(level.index));
      expect(set.map((e) => e.right), List.generate(100, (i) => i));
      expect(set.clear, throwsUnsupportedError);
    });
  }

  test('отсутствие правила обнаруживается при создании', () {
    expect(() => Generator({...rules}..remove(Level.two)), throwsArgumentError);
  });

  test('одинаковый seed воспроизводит серию', () {
    final g = Generator({
      ...rules,
      Level.one: (rng, i) => Exercise(rng.nextInt(100), Operation.add, i),
    });
    Iterable<int> run(int seed) =>
        g.generate(Level.one, random: Random(seed)).map((e) => e.answer);
    expect(run(42), orderedEquals(run(42)));
    expect(run(43), isNot(orderedEquals(run(42))));
  });

  test('арифметика и порядок операндов', () {
    expect(Exercise(12, Operation.add, 3).answer, 15);
    expect(Exercise(12, Operation.subtract, 3).answer, 9);
    expect(Exercise(12, Operation.multiply, 3).answer, 36);
    expect(Exercise(12, Operation.divide, 3).answer, 4);
    expect(() => Exercise(1, Operation.divide, 0), throwsArgumentError);
    expect(() => Exercise(5, Operation.divide, 2), throwsArgumentError);
  });
}
