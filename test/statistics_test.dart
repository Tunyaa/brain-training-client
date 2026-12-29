import 'dart:io';
import 'package:brain_training/exercises.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart' show Level;
import 'package:brain_training/program.dart';
import 'package:brain_training/progress_chart.dart';
import 'package:brain_training/statistics.dart';
import 'package:brain_training/statistics_page.dart';
import 'package:brain_training/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'shell_test.dart' show fixture;

DateTime date(int n) => DateTime.utc(2026, 1, n);
Score score(
  int n,
  int seconds, {
  String id = arithmetic,
  int errors = 0,
  int level = 1,
  int count = 100,
  int second = 0,
  bool free = false,
}) => Score(id, {
  'start': DateTime(2026, 1, n, 9, 0, second).toIso8601String(),
  'finished': DateTime(2026, 1, n, 10, 0, second).toIso8601String(),
  'errors': errors,
  'level': level,
  'count': count,
  'free': free,
  'elapsed': seconds * 1000,
});

void main() {
  test('Full programs alone set the average, partial work counts once', () {
    final rows = [
      for (int n = 1; n <= 3; n++) ...[
        score(n, 180, errors: n == 3 ? 5 : 0),
        score(n, 60, id: digits),
        if (n < 3) score(n, 120 * n, id: price, count: 10),
      ],
    ];
    History read() => History(rows, false, date(5), {
      for (int n = 1; n <= 3; n++) day(date(n)): [arithmetic, digits, price],
    });
    var h = read();
    expect((h.solved, h.total, h.average), (320, 1080000, 420000));
    rows.add(score(3, 60, id: price, count: 10));
    h = read();
    expect((h.solved, h.total, h.average), (330, 1140000, 380000));
    expect(h.best, 3);
  });
  test('Free totals, cross-midnight completion and legacy labels', () {
    final h = History(
      [
        score(1, 222, free: true),
        score(1, 208, free: true, second: 1),
        score(1, 199, free: true, second: 2),
        score(1, 32, free: true, id: digits),
        score(1, 135, free: true, id: 'fraction-reduce', count: 15),
        score(2, 7),
      ],
      true,
      date(3),
      {},
    );
    expect((h.solved, h.total, h.attempts, h.days.length), (315, 796000, 5, 1));
    final raw = score(1, 15).raw..['finished'] = '2026-01-02T00:01:00';
    expect(Score(arithmetic, raw).date, date(1));
    expect(Score(arithmetic, {...raw, 'free': true}).date, date(2));
    raw.remove('finished');
    expect(timeLabel(Score(arithmetic, raw)), contains('Начало'));
  });
  test('All heat thresholds are inclusive and use raw milliseconds', () {
    for (final volume in [true, false]) {
      final limits = volume ? [50, 100, 150] : [300000, 600000, 1200000];
      expect(intensity(0, volume), 0);
      for (final (i, n) in limits.indexed) {
        expect(intensity(n - 1, volume), i + 1);
        expect(intensity(n, volume), i + 2);
      }
    }
  });
  test('Protection is automatic and cannot be reused for six days', () {
    History read(int today) => History(
      [
        for (int i = 1; i <= 14; i++)
          if (i != 8) score(i, 1),
        score(8, 3, id: digits),
      ],
      false,
      date(today),
      {
        for (int i = 1; i <= 14; i++)
          day(date(i)): [arithmetic, if (i == 8) digits],
      },
    );
    expect(read(8).days[date(8)]!.protected, isFalse);
    expect(read(9).days[date(8)]!.protected, isTrue);
    expect(read(15).available(date(15)), isTrue);
    expect(read(16).streak, 13);
    expect(read(17).streak, 0);
  });
  test('Historical records survive filtering, ties and faster errors', () {
    final rows = [
      score(1, 240),
      score(40, 250),
      score(41, 238),
      score(42, 238),
      score(43, 235),
      score(44, 225, errors: 2),
      score(45, 28, count: 25),
      score(46, 125, level: 2),
    ];
    final h = History(rows, false, date(46), {});
    expect(h.gold, {
      for (final i in [0, 2, 4, 6, 7]) rows[i].id,
    });
    expect(h.points(arithmetic, 100, 1, 7), rows.sublist(1, 6));
    expect(h.records[rows[5].group], 235000);
    expect(h.impact(rows[3]), 'Рекорд повторён');
    expect(h.points(arithmetic, 100, null, 30).length, 6);
    expect(h.average, isNull);
  });
  test(
    'Slow result, month preference and past plan survive reopening SQLite',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final dir = await Directory.systemTemp.createTemp('mindkata_stats');
      final path = '${dir.path}/data.db';
      var data = await LocalData.open(path: path);
      addTearDown(() async {
        await data.db.close();
        await dir.delete(recursive: true);
      });
      var p = Program(data.db, catalog);
      await p.load(date(1));
      await p.edit([arithmetic]);
      await p.start();
      await data.save(Level.one, null, result: score(1, 850, level: 0).raw);
      await p.setYearly(true);
      await data.db.close();
      data = await LocalData.open(path: path);
      p = Program(data.db, catalog);
      await p.load(date(2));
      expect(p.yearly, isTrue);
      expect(readHistory(data, data, p, false).average, 850000);
      await p.setYearly(false);
      await p.load(date(3));
      expect(p.yearly, isFalse);
    },
  );
  testWidgets(
    'Narrow chart retains zero errors, dense years and empty filters',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final rows = [for (int i = 1; i <= 365; i++) score(i, 90 + i % 20)];
      await t.pumpWidget(
        MaterialApp(
          home: ProgressChart(History(rows, false, date(365), {}), arithmetic),
        ),
      );
      Future<void> tap(String text) async {
        await t.tap(find.text(text).last);
        await t.pumpAndSettle();
      }

      await tap('Ошибки');
      expect(find.text('Ур. 1 · 30'), findsOneWidget);
      for (final (period, n) in [('90 дней', 90), ('Год', 365)]) {
        await tap(n == 90 ? '30 дней' : '90 дней');
        await tap(period);
        expect(find.text('Ур. 1 · $n'), findsOneWidget);
      }
      await tap('Уровень 1');
      await tap('Уровень 2');
      expect(find.text('Нет результатов за выбранный период'), findsOneWidget);
    },
  );
  testWidgets(
    'Calendar routes to exact same-minute practice then restores year',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final shell = fixture([arithmetic]);
      shell.program.date = day(date(100));
      shell.free.history.addAll([
        score(1, 28, free: true, level: 0).raw,
        score(1, 33, free: true, second: 1, level: 0).raw,
      ]);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatisticsPage(shell.daily, shell.free, shell.program),
          ),
        ),
      );
      await t.tap(find.text('Свободные'));
      await t.pumpAndSettle();
      await t.tap(find.text('Год'));
      await t.pumpAndSettle();
      final cell = find.byKey(ValueKey(day(date(1))));
      await t.ensureVisible(cell);
      await t.pumpAndSettle();
      await t.tap(cell);
      await t.pumpAndSettle();
      await t.tap(find.text('00:33'));
      await t.pumpAndSettle();
      expect(find.text('2 из 2'), findsOneWidget);
      expect(find.text('Длительность · 00:33'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(cell.hitTestable(), findsOneWidget);
    },
  );
  testWidgets(
    'One search attempt has only a time chart and one selectable point',
    (t) async {
      final s = score(1, 42, id: digits, errors: 2);
      await t.pumpWidget(
        MaterialApp(
          home: ProgressChart(History([s], false, date(1), {}), digits),
        ),
      );
      expect(find.text('Ошибки'), findsNothing);
      expect(find.text('Ур. 1 · 00:42'), findsOneWidget);
      await t.tap(find.byTooltip('Следующая попытка'));
      await t.pumpAndSettle();
      expect(find.text('1 из 1'), findsOneWidget);
      expect(find.text('Ошибки · 2'), findsOneWidget);
    },
  );
  testWidgets('Free chart compares levels within the latest volume only', (
    t,
  ) async {
    final h = History(
      [
        score(1, 42, free: true),
        score(2, 38, free: true, count: 25),
        score(3, 30, free: true, count: 25, level: 2),
      ],
      true,
      date(3),
      {},
    );
    await t.pumpWidget(MaterialApp(home: ProgressChart(h, arithmetic)));
    Future<void> tap(String text) async {
      await t.tap(find.text(text).last);
      await t.pumpAndSettle();
    }

    await tap('Один уровень');
    await tap('Сравнение');
    expect(find.text('Ур. 1 · 00:38'), findsOneWidget);
    expect(find.text('Ур. 2 · 00:30'), findsOneWidget);
    await tap('25 примеров');
    await tap('100 примеров');
    expect(find.text('Ур. 1 · 00:42'), findsOneWidget);
    expect(find.text('Ур. 2 · 00:30'), findsNothing);
  });
  test('Every percentage exercise has independent statistics', () {
    final shell = fixture([arithmetic]);
    for (final data in shell.free.percentages.values) {
      data.history.add(score(1, 34, free: true, count: 10).raw);
    }
    final h = readHistory(shell.daily, shell.free, shell.program, true);
    expect(h.records.length, 5);
    expect(h.solved, 50);
  });
}
