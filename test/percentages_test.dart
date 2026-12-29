import 'dart:math';
import 'package:brain_training/percentages.dart';
import 'package:brain_training/fractions/math.dart';
import 'package:brain_training/fractions/state.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('All 15 pools match specification 1.62, including both directions', () {
    const totals = [
      [600, 98938, 998200],
      [1130, 50491, 752500],
      [2600, 495350, 18630000],
      [1296, 197047, 1492309],
      [3610, 730245, 20460013],
    ];
    for (final k in Percent.values) {
      for (int l = 1; l <= 3; l++) {
        final max = limits[l], cap = l == 3 ? 200 : 100;
        final endA = k == Percent.whole || k == Percent.part ? cap : max;
        final endB = k == Percent.adjust ? cap : max;
        int valid = 0, negative = 0;
        for (int a = 1; a <= endA; a++) {
          for (int b = k == Percent.adjust ? -99 : 1; b <= endB; b++) {
            if (solvePercent(k, l, a, b) case final r?) {
              valid++;
              if (r.best < 0 || b < 0) negative++;
              if (r.low > r.best || r.best > r.high) fail('$k $l $a $b');
            }
          }
        }
        expect(valid, totals[k.index][l - 1], reason: '$k $l');
        if (k == Percent.adjust) expect(negative, [646, 97947, 494109][l - 1]);
        if (k == Percent.change)
          expect(negative, [1987, 485395, 12248045][l - 1]);
      }
    }
  });
  test('Exact ticks, impossible prompts, inclusive bounds and sign', () {
    for (final (k, l, a, b) in [
      (Percent.part, 1, 5, 50),
      (Percent.part, 2, 1, 11),
      (Percent.whole, 1, 40, 41),
      (Percent.ratio, 1, 1, 3),
      (Percent.adjust, 1, 10, -25),
      (Percent.change, 1, 300, 100),
      (Percent.change, 2, 100, 300),
      (Percent.change, 3, 200, 200),
    ]) {
      expect(solvePercent(k, l, a, b), isNull);
    }
    for (final (k, l, a, b, low, high) in [
      (Percent.part, 3, 127, 1245, 158115, 158115),
      (Percent.whole, 1, 25, 125, 500, 500),
      (Percent.ratio, 2, 1, 3, 324, 343),
      (Percent.ratio, 3, 1, 3, 3300, 3366),
      (Percent.adjust, 3, 5000, 200, 1500000, 1500000),
      (Percent.change, 2, 300, 100, -686, -647),
      (Percent.change, 2, 1000, 10, -990, -990),
      (Percent.change, 3, 100, 300, 20000, 20000),
    ]) {
      final r = solvePercent(k, l, a, b)!;
      expect((r.low, r.high), (low, high));
      for (final x in [low - 1, low, high, high + 1]) {
        expect(
          r.check(r.format(x), signed: true),
          x >= low && x <= high ? Verdict.correct : Verdict.wrong,
        );
      }
    }
    final r = solvePercent(Percent.change, 3, 200, 115)!;
    for (final s in ['−42.50', '-42,5', '–42.5']) {
      expect(r.check(s, signed: true), Verdict.correct);
    }
    for (final s in ['42,5', '+42.5', '-42.51', '-42.500', '--42.5']) {
      expect(r.check(s, signed: true), isNot(Verdict.correct));
    }
    expect(expression(Percent.change, 240, 204, '−15'), '240 − 15% = 204');
    for (final s in ['20', '+20']) {
      expect(
        solvePercent(Percent.change, 1, 100, 120)!.check(s, signed: true),
        Verdict.correct,
      );
    }
  });
  test(
    'Unique series and a single acceptable choice, retries keep positions',
    () {
      for (final k in Percent.values) {
        for (int l = 1; l <= 3; l++) {
          final r = Run(
            k,
            l,
            20,
            AnswerMode.choice,
            DisplayMode.table,
            null,
            random: Random(42),
          );
          expect(r.tasks.map((t) => t['prompt']).toSet(), hasLength(20));
          for (int i = 0; i < 20; i++) {
            final choices = List<String>.from(r.tasks[i]['choices']);
            expect(choices.toSet(), hasLength(3));
            expect(choices.where((v) => r.verdict(i, v) == Verdict.correct), [
              r.tasks[i]['answer'],
            ]);
            r.submit(
              i == 2
                  ? choices.firstWhere((v) => r.verdict(i, v) == Verdict.wrong)
                  : r.tasks[i]['answer'],
            );
          }
          r.settle();
          expect(r.ids, [2]);
          r.submit(r.tasks[2]['answer']);
          r.settle();
          expect(r.errors, 1);
          expect(r.ids, isEmpty);
        }
      }
    },
  );
}
