import 'package:brain_training/session.dart';
import 'dart:convert';
import 'dart:math';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart';
import 'package:brain_training/main.dart';
import 'package:brain_training/price_per_kg.dart';
import 'package:brain_training/shopping.dart';
import 'package:brain_training/views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'training_test.dart' show Memory;

void main() {
  test('Inclusive bounds use the exact rational price', () {
    for (final (level, p, g, l, h) in [
      (1, 120, 500, 228, 252),
      (1, 301, 2000, 143, 158),
      (2, 230, 180, 1240, 1316),
      (3, 347, 435, 790, 805),
      (3, 10000, 2000, 4950, 5050),
    ]) {
      final price = UnitPrice(Offer(p, g), level);
      expect(
        [
          for (final n in [l - 1, l, h, h + 1]) price.accepts(n),
        ],
        [false, true, true, false],
      );
    }
    expect(UnitPrice(const Offer(301, 2000), 1).rounded(1), 151);
    expect(
      UnitPrice(const Offer(230, 180), 2).solution,
      '1277,78 ₽ · 1240–1316 ₽',
    );
  });
  test('Packages and distractors respect level constraints', () {
    final rng = Random(81);
    for (final level in [1, 2, 3]) {
      final positions = <int>{};
      for (var i = 0; i < 500; i++) {
        final o = randomOffer(level, rng);
        expect(o.grams, inInclusiveRange(50, 2000));
        expect(o.grams, isNot(1000));
        if (level == 1) expect(easyWeights, contains(o.grams));
        if (level == 2) expect(o.grams % 10, 0);
        expect(o.price * 1000 / o.grams, inInclusiveRange(50, 5000));
        final unit = UnitPrice(o, level);
        final options = unit.choices(rng);
        expect(options.toSet(), hasLength(3));
        expect(options.where(unit.accepts), [unit.rounded(1)]);
        positions.add(options.indexOf(unit.rounded(1)));
        for (final n in options.where((n) => !unit.accepts(n))) {
          final (low, high) = [(15, 30), (8, 20), (3, 10)][level - 1];
          expect(
            100 * (n * o.grams - unit.numerator).abs(),
            inInclusiveRange(low * unit.numerator, high * unit.numerator),
          );
        }
      }
      expect(positions, {0, 1, 2});
    }
  });
  test('Daily retries and choices survive restart', () {
    final a = Attempt.kilograms(
      Level.two,
      DateTime.now(),
      false,
      20,
      AnswerMode.choice,
    );
    expect(a.tasks, hasLength(10));
    for (var i = 0; i < 10; i++) {
      a.input = i == 0 ? '0' : a.price(a.current)!.low.toString();
      a.confirm();
    }
    final b = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
    expect(b.options, a.options);
    expect(b.current.number, 1);
    expect(b.errors, 1);
    b.input = b.price(b.current)!.high.toString();
    expect(b.confirm(), true);
    expect(b.done, true);
    for (final n in shoppingLengths) {
      expect(
        Attempt.kilograms(
          Level.one,
          DateTime.now(),
          true,
          n,
          AnswerMode.keyboard,
        ).tasks,
        hasLength(n),
      );
    }
  });
  for (final display in DisplayMode.values) {
    for (final mode in AnswerMode.values) {
      testWidgets('Compact $mode $display', (t) async {
        await t.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final store = Memory();
        await t.pumpWidget(
          MaterialApp(
            home: Training(
              store,
              Level.three,
              null,
              [],
              kilograms: true,
              session: Session(
                day(DateTime.now()),
                () {},
                (_) {},
                () {},
                () {},
              ),
              count: 10,
              mode: mode,
              display: display,
            ),
          ),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 1500));
        final a = store.draft!;
        expect(find.textContaining(a.current.expression.text), findsWidgets);
        expect(find.textContaining(a.prices!.first.solution), findsNothing);
        if (a.onPaper) {
          expect(
            paperText(a.current, true, a),
            contains(a.prices!.first.solution),
          );
        }
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
