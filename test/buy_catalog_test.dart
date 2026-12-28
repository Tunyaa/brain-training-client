import 'shell_test.dart' show fixture, tap;
import 'package:brain_training/shell.dart';
import 'package:flutter/material.dart';
import 'dart:math';
import 'package:brain_training/exercises.dart';
import 'package:brain_training/program.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Free shopping catalog, summary and replay leave daily intact', (
    t,
  ) async {
    final s = fixture(['best-buy']);
    s.free.buy.length = 5;
    final daily = s.daily.buy.begin();
    await t.pumpWidget(s);
    await tap(t, freeTitle);
    await tap(t, 'Покупки');
    await tap(t, 'Сравнение выгодности покупки');
    await t.pump(const Duration(milliseconds: 1500));
    for (int i = 0; i < 5; i++) {
      await t.tap(find.byKey(const ValueKey('offer-0')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('К списку упражнений'), findsOneWidget);
    await tap(t, 'Повторить');
    expect(s.free.buy.history.single['count'], 5);
    expect(s.free.buy.practice!.done, 0);
    expect(s.daily.buy.dailyDraft, same(daily));
    expect(s.program.started, isFalse);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Buy completion starts the next exercise once', (t) async {
    final s = fixture(['best-buy', digits]);
    await t.pumpWidget(s);
    await tap(t, dailyTitle);
    await tap(t, 'Начать');
    await t.pump(const Duration(milliseconds: 1500));
    for (int i = 0; i < 10; i++) {
      await t.tap(find.byKey(const ValueKey('offer-0')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
    }
    expect(s.daily.buy.history, hasLength(1));
    expect(find.text('3'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.byKey(const ValueKey('cell-0')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  test(
    'Shopping slots reserve distinct exercises without changing the standard program',
    () {
      expect(exercises['best-buy']!.group, 'Покупки');
      expect(catalog.standard, isNot(contains('best-buy')));
      final all = Catalog({...catalog.categories, price: 'Покупки'});
      expect(all.standard, [arithmetic, digits, price]);
      for (int i = 0; i < 100; i++) {
        final order = all.resolve(['?', '?Покупки', price], Random(i));
        expect(order[1], 'best-buy');
        expect(order[2], price);
        expect(order.toSet().length, 3);
      }
    },
  );
}
