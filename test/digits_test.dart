import 'dart:io';
import 'dart:math';
import 'package:brain_training/digits.dart';
import 'package:brain_training/storage.dart';
import 'package:brain_training/search_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeDatabase extends Fake implements Database {}

class Memory extends SearchData {
  Memory() : super(FakeDatabase());
  @override
  Future<void> save([Map<String, dynamic>? result]) async {}
}

class Watch extends Stopwatch {
  int value = 0;
  @override
  int get elapsedMilliseconds => value;
  @override
  void reset() {
    value = 0;
  }
}

void main() {
  test('All directed pairs and exact multiplicities', () {
    final rng = Random(72);
    for (int n = 1; n <= 3; n++) {
      final seen = <String>{};
      for (int k = 0; k < 500; k++) {
        final a = SearchAttempt.generate(n, false, rng);
        final counts = <int, int>{};
        for (final d in a.cells) {
          counts[d] = (counts[d] ?? 0) + 1;
        }
        expect(counts.remove(a.target), 3 * n);
        expect(
          counts.values.toList()..sort(),
          [
            [27],
            [10, 47],
            [8, 8, 8, 63],
          ][n - 1],
        );
        seen.add(
          '${a.target}${counts.keys.firstWhere((d) => counts[d]! > 10)}',
        );
      }
      expect(seen, {
        for (final p in SearchAttempt.pairs) ...[p, p[1] + p[0]],
      });
    }
  });
  test('Independent half-second windows and adjacent targets', () {
    final a = SearchAttempt(
      1,
      6,
      [6, 6, 6, ...List.filled(27, 9)],
      DateTime.now(),
      false,
    );
    for (final (i, t) in [(3, 0), (4, 200), (3, 499), (4, 500), (3, 501)]) {
      a.tap(i, t);
    }
    expect(a.redUntil, {3: 1001, 4: 700});
    expect(a.errors, 3);
    for (final i in [2, 2, 2, 0, 1]) {
      a.tap(i, 701);
    }
    expect(a.done, true);
    expect(a.tap(3, 1100), false);
    expect(a.elapsed, 701);
  });
  test(
    'Reopen SQLite at 17 seconds and replace only the search draft',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final dir = await Directory.systemTemp.createTemp('search');
      final path = '${dir.path}/test.db';
      var db = await LocalData.open(path: path);
      addTearDown(() async {
        await db.db.close();
        await dir.delete(recursive: true);
      });
      final a = SearchAttempt.generate(2, false, Random(9));
      final targets = [
        for (int i = 0; i < 63; i++)
          if (a.cells[i] == a.target) i,
      ];
      for (final i in targets.take(4)) {
        a.tap(i, 100);
      }
      a.errors = 2;
      a.elapsed = 17000;
      db.search
        ..level = 2
        ..draft = a;
      await db.search.save();
      await db.db.close();
      db = await LocalData.open(path: path);
      final b = db.search.draft!;
      expect(b.snapshot, a.snapshot);
      expect(b.tap(targets.first, 17100), false);
      for (final i in targets.skip(4)) {
        b.tap(i, 17900);
      }
      db.search.draft = null;
      await db.search.save(b.summary);
      await db.db.close();
      db = await LocalData.open(path: path);
      expect(db.search.draft, isNull);
      expect(db.search.history.single, b.summary);
      expect(db.history, isEmpty);
      expect(db.search.free, true);
      expect(db.search.best, isNull);
    },
  );
  test('Only flawless daily records at selected level', () {
    final data = Memory();
    for (final (level, free, errors, elapsed) in [
      (2, false, 0, 100),
      (1, true, 0, 50),
      (1, false, 1, 40),
      (1, false, 0, 900),
      (1, false, 0, 800),
    ]) {
      data.history.add({
        'level': level,
        'free': free,
        'errors': errors,
        'elapsed': elapsed,
      });
    }
    expect(data.best, 800);
  });
  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(412, 915),
  ]) {
    for (int n = 1; n <= 3; n++) {
      testWidgets('Countdown, bounds, pause and completion $size level $n', (
        t,
      ) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1
          ..padding = const FakeViewPadding(top: 28, bottom: 22);
        addTearDown(t.view.reset);
        final data = Memory()..level = n;
        final w = Watch();
        await t.pumpWidget(MaterialApp(home: SearchPage(data, watch: w)));
        Finder cell(int i) => find.byKey(ValueKey('cell-$i'));
        Future<void> begin(String label) async {
          await t.tap(find.text(label));
          await t.pump();
          for (int k = 3; k > 0; k--) {
            expect(find.text('$k'), findsOneWidget);
            expect(cell(0), findsNothing);
            await t.pump(const Duration(milliseconds: 500));
          }
        }

        await begin('Начать');
        final a = data.draft!;
        for (int i = 0; i < a.cells.length; i++) {
          final rect = t.getRect(cell(i));
          expect(rect.bottom, lessThanOrEqualTo(size.height - 22));
          expect(rect.top, greaterThanOrEqualTo(28));
          expect(cell(i).hitTestable(), findsOneWidget);
        }
        w.value = 17000;
        await t.tap(find.byTooltip('Пауза'));
        await t.pump();
        expect(cell(0), findsNothing);
        expect(a.elapsed, 17000);
        await begin('Продолжить');
        final miss = a.cells.indexWhere((d) => d != a.target);
        await t.tap(cell(miss));
        await t.tap(cell(miss));
        await t.pump(const Duration(milliseconds: 200));
        w.value = 200;
        for (int i = 0; i < a.cells.length; i++) {
          if (a.cells[i] == a.target) await t.tap(cell(i));
        }
        await t.pumpAndSettle();
        expect(data.history.single['elapsed'], 17200);
        expect(data.history.single['errors'], 1);
        expect(find.text('Готово'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
}
