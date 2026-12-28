import 'dart:io';
import 'dart:math';
import 'package:brain_training/exercises.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart' hide catalog;
import 'package:brain_training/program.dart';
import 'package:brain_training/shell.dart';
import 'package:brain_training/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class Memory extends Fake implements Database, Transaction {
  @override
  Future<T> transaction<T>(
    Future<T> Function(Transaction) action, {
    bool? exclusive,
  }) => action(this);
  @override
  Future<int> insert(
    String table,
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
  }) async => 1;
}

Shell fixture(List<String> rows) {
  final db = Memory();
  return Shell(
    LocalData(db),
    LocalData(Memory()),
    Program(db, catalog)
      ..date = day(DateTime.now())
      ..custom = rows
      ..rules = rows,
  );
}

Future<void> tap(WidgetTester t, String label) async {
  await t.tap(find.text(label).first);
  await t.pumpAndSettle();
}

Future<void> solveSearch(WidgetTester t, LocalData d) async {
  final a = d.search.draft!;
  for (var i = 0; i < a.cells.length; i++) {
    if (a.cells[i] == a.target) {
      await t.tap(find.byKey(ValueKey('cell-$i')));
      await t.pump();
    }
  }
  await t.pump();
}

void main() {
  test('Restricted random slots reserve candidates before global slots', () {
    final c = Catalog({'a': 'one', 'b': 'one', 'c': 'two'});
    expect(c.resolve(['?', '?one', 'a'], Random(42)), ['c', 'b', 'a']);
    expect(c.valid(['a', 'a']), false);
    expect(c.valid(['?two', 'c']), false);
    expect(
      totalTime([
        for (final n in [155, 18, 72, 240]) {'elapsed': n * 1000},
      ]),
      485000,
    );
  });

  test(
    'Upgrade preserves a draft, frozen order, future choices and independent settings',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final dir = await Directory.systemTemp.createTemp('mindkata');
      final path = '${dir.path}/old.db';
      final other = '${dir.path}/practice.db';
      final d = await LocalData.open(path: path);
      final a = Attempt(Level.two, DateTime.now(), false, generate(Level.two));
      for (var i = 0; i < 60; i++) {
        a.input = a.current.expression.answer.toString();
        a.confirm();
      }
      await d.save(Level.two, a);
      final s = await Shell.open(d, path: other);
      await s.free.save(
        Level.five,
        null,
        count: 25,
        display: DisplayMode.table,
      );
      await s.program.edit([digits]);
      await d.db.close();
      await s.free.db.close();
      final restored = await Shell.open(
        await LocalData.open(path: path),
        path: other,
      );
      expect(restored.daily.draft!.submitted, 60);
      expect(restored.daily.level, Level.two);
      expect(restored.daily.count, 100);
      expect(restored.free.count, 25);
      expect(restored.free.level, Level.five);
      expect(restored.program.order, [arithmetic, digits]);
      final update = Program(
        restored.daily.db,
        Catalog({...catalog.categories, coded: 'Арифметика'}),
      );
      await update.load(DateTime.now());
      expect(update.order, [arithmetic, digits]);
      await update.load(DateTime.now().add(const Duration(days: 1)));
      expect(update.rules, [digits]);
      await restored.daily.db.close();
      await restored.free.db.close();
      await dir.delete(recursive: true);
    },
  );

  for (final order in [
    [digits],
    [arithmetic, digits],
    [digits, arithmetic],
  ]) {
    testWidgets('Continuous program $order and idempotent review', (t) async {
      t.view.physicalSize = const Size(360, 680);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final s = fixture(order);
      if (order.contains(arithmetic)) {
        final a = Attempt(
          Level.one,
          DateTime.now(),
          false,
          generate(Level.one),
        );
        for (var i = 0; i < 99; i++) {
          a.input = a.current.expression.answer.toString();
          a.confirm();
        }
        a.input = a.current.expression.answer.toString();
        s.daily.draft = a;
      }
      await t.pumpWidget(s);
      await tap(t, dailyTitle);
      expect(find.text('0 из ${order.length}'), findsOneWidget);
      await tap(t, 'Начать');
      for (final id in order) {
        await t.pump();
        expect(find.text('3'), findsOneWidget);
        await t.pump(const Duration(milliseconds: 1500));
        await t.pump();
        if (id == digits) {
          await solveSearch(t, s.daily);
        } else {
          await t.sendKeyEvent(LogicalKeyboardKey.enter);
          await t.pump();
          await t.pump();
        }
      }
      await t.pumpAndSettle();
      expect(find.text('Итоги тренировки'), findsOneWidget);
      await tap(t, 'Главное меню');
      await tap(t, '$dailyTitle ✓');
      await tap(t, 'Посмотреть итоги');
      await tap(t, 'Поиск цифр');
      expect(find.text('Ошибки'), findsOneWidget);
      expect(s.daily.search.history, hasLength(1));
      await t.pumpWidget(const SizedBox());
    });
  }
  testWidgets(
    'Free retry, cancellation and confirmed exit isolate daily progress',
    (t) async {
      final s = fixture([digits]);
      await t.pumpWidget(s);
      await tap(t, freeTitle);
      await tap(t, 'Внимание');
      await tap(t, 'Поиск цифр');
      await t.pump(const Duration(milliseconds: 1500));
      await solveSearch(t, s.free);
      await tap(t, 'Повторить');
      await t.pump(const Duration(milliseconds: 1500));
      await t.tap(find.byTooltip('Пауза'));
      await t.pumpAndSettle();
      await tap(t, 'Выйти');
      await tap(t, 'Остаться');
      expect(s.free.search.draft, isNotNull);
      await tap(t, 'Выйти');
      await t.tap(find.text('Выйти').last);
      await t.pumpAndSettle();
      expect(s.free.search.draft, isNull);
      expect(s.daily.search.history, isEmpty);
      expect(s.free.search.history.single['free'], true);
      expect(s.program.started, false);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Editor removes and re-adds without exposing occupied rows', (
    t,
  ) async {
    final s = fixture([arithmetic, digits]);
    await t.pumpWidget(s);
    await tap(t, dailyTitle);
    await tap(t, 'Настроить');
    await t.tap(find.byTooltip('Удалить').first);
    await t.pumpAndSettle();
    await tap(t, 'Добавить упражнение');
    expect(find.text('Внимание'), findsNothing);
    await tap(t, 'Арифметика');
    await tap(t, '100 примеров');
    await tap(t, 'Добавить (1)');
    await tap(t, 'Сохранить');
    expect(s.program.rules, [digits, arithmetic]);
    expect(s.program.started, false);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Background hides the board and restarts the full countdown', (
    t,
  ) async {
    final s = fixture(['?Внимание']);
    await t.pumpWidget(s);
    await tap(t, dailyTitle);
    expect(find.text('Случайное · Внимание'), findsOneWidget);
    await tap(t, 'Начать');
    expect(s.program.shown, 0);
    await t.pump(const Duration(milliseconds: 1500));
    expect(s.program.shown, 1);
    final board = s.daily.search.draft;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    expect(find.byKey(const ValueKey('cell-0')), findsNothing);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    for (final n in ['3', '2', '1']) {
      expect(find.text(n), findsOneWidget);
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(s.daily.search.draft, same(board));
    await t.tap(find.byTooltip('Пауза'));
    await t.pumpAndSettle();
    await tap(t, 'К программе');
    expect(find.text('Поиск цифр'), findsOneWidget);
    expect(find.text('Продолжить'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Back keeps or abandons unsaved edits', (t) async {
    final s = fixture([digits]);
    await t.pumpWidget(s);
    await tap(t, dailyTitle);
    await tap(t, 'Настроить');
    await t.tap(find.byTooltip('Удалить'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, 'Не сохранять');
    expect(s.program.rules, [digits]);
    expect(find.text('0 из 1'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
