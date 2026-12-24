import 'dart:math';

import 'package:brain_training/hundred/generator.dart';
import 'package:flutter_test/flutter_test.dart';

// Independent recursive-descent evaluator for the printed task.
int evaluate(String text) {
  final tokens = text.replaceAll('(', '( ').replaceAll(')', ' )').split(' ');
  var i = 0;
  late int Function() sum;
  int atom() {
    final token = tokens[i++];
    if (token != '(') return int.parse(token.replaceAll('−', '-'));
    final value = sum();
    if (tokens[i++] != ')') throw FormatException(text);
    return value;
  }

  int product() {
    var value = atom();
    while (i < tokens.length && ['×', '÷'].contains(tokens[i])) {
      final op = tokens[i++];
      final b = atom();
      if (op == '÷' && (b == 0 || value % b != 0)) throw FormatException(text);
      value = op == '×' ? value * b : value ~/ b;
    }
    return value;
  }

  sum = () {
    var value = product();
    while (i < tokens.length && tokens[i] != ')') {
      final op = tokens[i++];
      value += (op == '+' ? 1 : -1) * product();
    }
    return value;
  };
  final result = sum();
  if (i != tokens.length) throw FormatException(text);
  return result;
}

void main() {
  const expected = [
    {'+': 81, '−': 45},
    {'+': 198, '−': 99},
    {'++': 8000, '+−': 6860, '−+': 4200, '−−': 1330},
    {'+×': 5120, '×−': 5120, '+÷': 5120, '÷−': 5120,
     '×÷': 1328, '××': 1024, '÷÷': 1024},
  ];
  for (final level in Level.values.take(4)) {
    test('Полный каталог ${level.name}', () {
      final pool = catalog(level);
      final groups = <String, int>{};
      expect(pool.map((e) => e.text).toSet().length, pool.length);
      for (final e in pool) {
        final parts = e.text.split(' ');
        final ops = [parts[1], if (parts.length > 3) parts[3]];
        if (level == Level.four) ops.sort();
        final key = ops.join();
        groups[key] = (groups[key] ?? 0) + 1;
        if (evaluate(e.text) != e.answer) fail(e.text);
      }
      expect(groups, expected[level.index]);
    });
  }

  test('Границы, приоритеты, промежуточные значения', () {
    Map<String, int> answers(Level level) =>
        {for (final e in catalog(level)) e.text: e.answer};
    expect(answers(Level.one)['7 − 7'], 0);
    final second = answers(Level.two);
    expect(second['20 + 9'], 29);
    expect(second['9 + 20'], 29);
    expect(second['9 − 10'], isNull);
    final third = answers(Level.three);
    expect(third['3 − 8 + 7'], isNull);
    expect(third['12 − 9 − 4'], isNull);
    expect(third['12 − 12 + 7'], 7);
    expect(third['20 − 12 − 8'], 0);
    expect(third['20 + 20 + 20'], 60);
    final fourth = answers(Level.four);
    expect(fourth['−5 + 3 × 4'], 7);
    expect(fourth['12 − 3 × 5'], -3);
    expect(fourth['−729 ÷ 9 ÷ 9'], -9);
    expect(fourth['6 × 8 ÷ 4'], isNull);
    expect(fourth['48 ÷ 6 × 3'], 24);
  });

  test('Все 320 схем, точные деления и границы рангов', () {
    var total = 0;
    final signs = <String>{};
    for (var code = 0; code < 64; code++) {
      for (var pos = 0; pos < 5; pos++) {
        final schema = Scheme(code, pos);
        signs.add(schema.signs);
        expect(schema.count, greaterThan(0));
        total += schema.count;
        for (final rank in [0, schema.count ~/ 2, schema.count - 1]) {
          final e = schema.at(rank);
          expect(evaluate(e.text), e.answer, reason: e.text);
          expect(e.text.split('('), hasLength(2));
          expect(e.text.split(')'), hasLength(2));
          expect(e.text.split(' ').where((s) => '+−×÷'.contains(s)).join(),
              schema.signs);
        }
      }
    }
    expect(signs, hasLength(64));
    expect(total, 708138406);
  });

  for (final level in Level.values) {
    test('Сотня ${level.name} воспроизводится и имеет номера 1–100', () {
      final tasks = generate(level, random: Random(45));
      expect(tasks, generate(level, random: Random(45)));
      expect(tasks.map((t) => t.number), List.generate(100, (i) => i + 1));
      expect(tasks.clear, throwsUnsupportedError);
      for (final task in tasks) {
        expect(evaluate(task.expression.text), task.expression.answer);
      }
    });
  }
}
