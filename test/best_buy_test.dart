import 'package:brain_training/buy_settings.dart';
import 'package:brain_training/session.dart';
import 'dart:math';
import 'dart:convert';
import 'package:brain_training/best_buy.dart';
import 'package:brain_training/buy_page.dart';
import 'package:brain_training/shopping.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class Stub extends Fake implements Database {}

class Memory extends BuyData {
  Memory() : super(Stub());
  int writes = 0;
  @override
  Future<void> save([Map<String, dynamic>? result]) async {
    if (result != null) writes++;
  }
}

void main() {
  testWidgets('Shell settings keep daily and practice levels independent', (
    t,
  ) async {
    final d = Memory();
    await t.pumpWidget(MaterialApp(home: BuySettings(d, true)));
    await t.tap(find.text('Уровень 3'));
    await t.pump();
    await t.tap(find.text('20'));
    await t.pump();
    await t.ensureVisible(find.text('Сохранить'));
    await t.tap(find.text('Сохранить'));
    await t.pumpAndSettle();
    expect(d.freeLevel, 3);
    expect(d.length, 20);
    expect(d.dailyLevel, 1);
    expect(d.begin().rounds.length, 10);
  });

  testWidgets(
    'Program waits for foreground and delivers the final choice once',
    (t) async {
      final d = Memory();
      final a = d.begin()..done = 9;
      final results = <Map<String, dynamic>>[];
      int revealed = 0;
      final date = a.start.toIso8601String().substring(0, 10);
      final session = Session(
        date,
        () => revealed++,
        results.add,
        () {},
        () {},
      );
      await t.pumpWidget(MaterialApp(home: BuyPage(d, session: session)));
      expect(find.text('3'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 1499));
      expect(revealed, 0);
      await t.pump(const Duration(milliseconds: 1));
      expect(revealed, 1);
      await t.tap(find.byKey(const ValueKey('offer-0')));
      await t.pump();
      expect(results, isEmpty);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await t.pump(const Duration(seconds: 1));
      expect(results, isEmpty);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      expect(results.single['program'], date);
      expect(results.single['count'], 10);
      expect(d.writes, 1);
      expect(d.dailyDraft, isNull);
    },
  );
  testWidgets('Session exit cancels or drops only practice', (t) async {
    final d = Memory();
    final daily = d.begin()..choose(0);
    int left = 0;
    final session = Session(null, () {}, (_) {}, () => left++, () {});
    await t.pumpWidget(MaterialApp(home: BuyPage(d, session: session)));
    await t.pump(const Duration(milliseconds: 1500));
    await t.tap(find.byTooltip('Пауза'));
    await t.pumpAndSettle();
    await t.tap(find.text('Выйти'));
    await t.pumpAndSettle();
    await t.tap(find.text('Остаться'));
    await t.pumpAndSettle();
    expect(left, 0);
    expect(d.practice, isNotNull);
    await t.tap(find.text('Выйти'));
    await t.pumpAndSettle();
    await t.tap(find.text('Выйти').last);
    await t.pumpAndSettle();
    expect(left, 1);
    expect(d.practice, isNull);
    expect(d.dailyDraft, same(daily));
    expect(d.history, isEmpty);
  });

  test('Exact inclusive boundaries and ties', () {
    for (final p in [179, 180, 195, 196]) {
      expect(
        validComparison(1, [Offer(300, 500), Offer(p, 250)]),
        p == 180 || p == 195,
      );
    }
    for (final p in [264, 276]) {
      expect(
        validComparison(2, [Offer(180, 300), Offer(p, 400), Offer(360, 500)]),
        isTrue,
      );
    }
    for (final p in [309, 315]) {
      expect(
        validComparison(3, [
          Offer(180, 300),
          Offer(p, 500),
          Offer(224, 350),
          Offer(264, 400),
        ]),
        isTrue,
      );
    }
    expect(validComparison(1, [Offer(200, 500), Offer(100, 250)]), isFalse);
    for (final prices in [
      [200, 250],
      [200, 224, 260],
      [200, 208, 220, 240],
    ]) {
      expect(
        validComparison(prices.length - 1, [
          for (final p in prices) Offer(p, 500),
        ]),
        isTrue,
      );
    }
  });
  test('Every winner position, weight and price limits', () {
    final rng = Random(42);
    for (int level = 1; level <= 3; level++) {
      final positions = <int>{};
      for (int i = 0; i < 5000; i++) {
        final row = comparison(level, rng);
        expect(validComparison(level, row), isTrue);
        final costs = row.map((o) => o.price * 1000 / o.grams).toList();
        positions.add(costs.indexOf(costs.reduce(min)));
        costs.sort();
        final gap = 100 * (costs[1] / costs[0] - 1);
        final (lo, hi) = ranges[level - 1];
        expect(gap, inInclusiveRange(lo - 1e-8, hi + 1e-8));
      }
      expect(positions.length, level + 1);
    }
  });
  test(
    'SQLite restores order, elapsed, mode settings and one result',
    () async {
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
      addTearDown(db.close);
      final d = BuyData(db);
      await d.load();
      d.dailyLevel = 3;
      d.freeLevel = 2;
      d.length = 5;
      final a = d.begin()
        ..elapsed = 1234
        ..choose(0);
      await d.save();
      final restored = BuyData(db);
      await restored.load();
      expect(jsonEncode(restored.draft!.snapshot), jsonEncode(a.snapshot));
      expect(restored.freeLevel, 2);
      expect(restored.length, 5);
      while (a.done < 10) {
        a.choose(0);
      }
      d.draft = null;
      await d.save(a.summary);
      await d.save(a.summary);
      final loaded = BuyData(db);
      await loaded.load();
      expect(loaded.history.single, a.summary);
      expect(loaded.draft, isNull);
    },
  );
  test('Free practice leaves the daily draft intact', () {
    final data = Memory();
    final daily = data.begin()..choose(0);
    data.free = true;
    data.length = 5;
    expect(data.begin().rounds.length, 5);
    data.draft = null;
    data.free = false;
    expect(data.begin(), same(daily));
    expect(data.draft!.done, 1);
  });
  test('Records isolated by mode, level and count', () {
    final d = Memory();
    d.history.addAll([
      for (final (f, l, n, e, t) in [
        (true, 1, 5, 0, 9),
        (true, 1, 10, 0, 8),
        (false, 1, 10, 1, 2),
        (false, 2, 10, 0, 7),
      ])
        {'free': f, 'level': l, 'count': n, 'errors': e, 'elapsed': t},
    ]);
    expect(d.best, isNull);
    d.level = 2;
    expect(d.best, 7);
    d.free = true;
    expect(d.best, 8);
    d.length = 5;
    expect(d.best, 9);
  });
  for (final (level, n) in [(1, 10), (2, 5), (3, 20)]) {
    testWidgets('Narrow layout, pause and exactly $n choices', (t) async {
      await t.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final d = Memory()
        ..free = (n != 10)
        ..length = n
        ..level = level;
      final a = d.begin();
      a.rounds[0] = [
        Offer(10000, 2000),
        Offer(8000, 2000),
        if (level > 1) Offer(9000, 2000),
        if (level > 2) Offer(8320, 2000),
      ];
      await t.pumpWidget(MaterialApp(home: BuyPage(d)));
      Finder card(int i) => find.byKey(ValueKey('offer-$i'));
      Future<void> resume() async {
        await t.tap(find.text('Продолжить'));
        await t.pump();
        expect(find.text('3'), findsOneWidget);
        for (final value in ['2', '1', '']) {
          await t.pump(const Duration(milliseconds: 500));
          if (value.isNotEmpty) expect(find.text(value), findsOneWidget);
        }
      }

      await resume();
      expect(find.text('10000 ₽'), findsOneWidget);
      expect(t.getCenter(card(0)).dy, t.getCenter(card(1)).dy);
      if (level == 2) expect(t.getCenter(card(2)).dx, 160);
      if (level == 3) expect(t.getCenter(card(3)).dx, t.getCenter(card(1)).dx);
      await t.tap(find.byTooltip('Пауза'));
      await t.pump();
      expect(card(0), findsNothing);
      await resume();
      for (int i = 1; i <= n; i++) {
        final row = a.current;
        final best = row.indexOf(([...row]..sort()).first);
        final wrong = n != 10 || [2, 7, 10].contains(i);
        final choice = card(wrong ? (best + 1) % row.length : best);
        await t.tap(choice);
        await t.pump();
        await t.tap(choice);
        await t.pump();
        expect(a.done, i);
        if (i == 1) {
          await t.tap(find.byTooltip('Пауза'));
          await t.pump();
          await resume();
        } else {
          await t.pump(const Duration(milliseconds: 500));
        }
      }
      await t.pumpAndSettle();
      expect(find.text('Готово'), findsOneWidget);
      expect(d.writes, 1);
      expect(d.history.single['errors'], n == 10 ? 3 : n);
      expect(d.completed, n == 10);
      expect(d.best, isNull);
    });
  }
}
