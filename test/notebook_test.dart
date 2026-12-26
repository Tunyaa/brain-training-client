import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart';
import 'package:brain_training/main.dart';
import 'package:brain_training/storage.dart';
import 'package:brain_training/views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class Memory implements Storage {
  Json? draft, summary;
  @override
  Future<void> save(
    Level level,
    Attempt? attempt, {
    Json? result,
    AnswerMode mode = AnswerMode.keyboard,
    DisplayMode display = DisplayMode.single,
  }) async {
    draft = attempt == null ? null : jsonDecode(jsonEncode(attempt.toJson()));
    if (result != null) summary = result;
  }
}

Attempt make(PaperLayout layout, {Level level = Level.one}) => Attempt(
  level,
  DateTime.now(),
  false,
  generate(level, random: Random(99)),
  mode: AnswerMode.paper,
)..book = Notebook(layout, const PaperLayout(DisplayMode.table, 10, 2));

void main() {
  test('SQLite restores the original sheet and pending marks', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('mindkata_paper_');
    final path = '${dir.path}/test.db';
    var db = await LocalData.open(path: path);
    addTearDown(() async {
      await db.db.close();
      await dir.delete(recursive: true);
    });
    final a = make(const PaperLayout(DisplayMode.table, 50, 5));
    a.paperAction('forward');
    expect(a.sheetRange, '№ 51–100');
    a.paperAction('check');
    a.paperAction('7');
    a.paperAction('forward');
    a.paperAction('96');
    await db.save(
      Level.five,
      a,
      mode: AnswerMode.keyboard,
      display: DisplayMode.list,
    );
    await db.db.close();
    db = await LocalData.open(path: path);
    final b = db.draft!;
    expect(b.tasks, a.tasks);
    expect(b.book!.layout.columns, 5);
    expect(b.book!.page, 1);
    expect(b.reviewing, isTrue);
    expect(b.marks, {7, 96});
    expect(b.errors, 0);
    b.paperAction('96');
    b.paperAction('previous');
    b.paperAction('7');
    b.paperAction('forward');
    b.paperAction('confirm');
    expect(b.done, isTrue);
    final result = b.summary(DateTime.now(), null);
    await db.save(Level.five, null, result: result);
    await db.db.close();
    db = await LocalData.open(path: path);
    expect(db.draft, isNull);
    expect(db.history.single['accuracy'], 100);
    expect(db.history.single['errors'], 0);
  });

  testWidgets(
    'One hundred cells on a wide screen and review in the same positions',
    (t) async {
      t.view.physicalSize = const Size(1280, 1500);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final store = Memory();
      await t.pumpWidget(
        Training(
          store,
          Level.one,
          null,
          [],
          mode: AnswerMode.paper,
          display: DisplayMode.table,
        ),
      );
      await t.tap(find.text('Начать'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1500));
      final a = Attempt.restore(store.draft!);
      expect(a.paperPages, 1);
      final last = find.byKey(const ValueKey('paper-100'));
      expect(last.hitTestable(), findsOneWidget);
      final center = t.getCenter(last);
      expect(find.text('Далее'), findsNothing);
      await t.tap(find.text('Готово'));
      await t.pump();
      expect(t.getCenter(last), center);
      await t.tap(find.text('Подтвердить проверку'));
      await t.pumpAndSettle();
      expect(store.summary!['errors'], 0);
    },
  );
  test(
    'Largest fitting size, fixed original numbering and no missing cells',
    () {
      for (final n in [10, 20, 25, 50, 100]) {
        final plan = PaperLayout.choose(DisplayMode.table, n ~/ 5, 5);
        expect(plan.capacity, n);
        expect(PaperLayout.choose(DisplayMode.list, n, 5).capacity, n);
        final drawn = <int>[];
        for (int p = 0; p < 100 ~/ n; p++) {
          for (int c = 0; c < plan.columns; c++) {
            for (int r = 0; r < plan.rows; r++) {
              drawn.add(plan.index(p, c, r));
            }
          }
        }
        expect(drawn, List.generate(100, (i) => i));
      }
      expect(PaperLayout.choose(DisplayMode.list, 2, 1).capacity, 10);
      expect(PaperLayout.choose(DisplayMode.table, 13, 2).capacity, 25);
      expect(PaperLayout.choose(DisplayMode.single, 100, 10).capacity, 1);
    },
  );

  test(
    'Resume page, undo marks across pages, repeat errors and finish once',
    () {
      var a = make(const PaperLayout(DisplayMode.table, 20, 2))
        ..elapsed = 160000;
      a.paperAction('forward');
      a.paperAction('forward');
      a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
      expect(a.sheetRange, '№ 41–60');
      expect(a.book!.layout.index(2, 1, 0), 50);
      expect(a.paperAction('check'), isFalse);
      a.paperAction('forward');
      a.paperAction('forward');
      expect(a.paperAction('check'), isTrue);
      a.paperAction('7');
      expect(a.paperAction('96'), isFalse);
      expect(a.paperAction('confirm'), isFalse);
      while (!a.lastSheet) {
        a.paperAction('forward');
      }
      a.paperAction('84');
      a.paperAction('96');
      a.paperAction('previous');
      a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
      expect(a.marks, {7, 84, 96});
      expect(a.errors, 0);
      expect(a.book!.page, 3);
      a.paperAction('forward');
      a.paperAction('84');
      a.paperAction('confirm');
      expect(a.paperAction('confirm'), isFalse);
      expect(a.errors, 2);
      expect(a.passLength, 2);
      expect(a.passTask(0).number, 7);
      expect(a.passTask(1).number, 96);
      expect(a.reviewing, isFalse);
      a.paperAction('check');
      a.paperAction('96');
      a.paperAction('confirm');
      expect(a.current.number, 96);
      a.paperAction('check');
      a.paperAction('confirm');
      expect(a.done, isTrue);
      final r = a.summary(DateTime.now(), null);
      expect(r['total'], 160000);
      expect(r['accuracy'], 98);
      expect(r['errors'], 3);
      expect(r.containsKey('book'), isFalse);
    },
  );

  for (final mode in DisplayMode.values) {
    testWidgets(
      'Paper ${mode.name}: all five levels, hidden answers, matching positions',
      (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        for (final level in Level.values) {
          final memory = Memory();
          await t.pumpWidget(
            Training(
              memory,
              level,
              null,
              [],
              mode: AnswerMode.paper,
              display: mode,
              key: ValueKey(level),
            ),
          );
          await t.scrollUntilVisible(find.text('Начать'), 80);
          await t.tap(find.text('Начать'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 1500));
          final a = Attempt.restore(memory.draft!);
          expect(a.book!.layout.display, mode);
          expect(find.byKey(const ValueKey('paper-1')), findsOneWidget);
          expect(find.text(paperText(a.current, true)), findsNothing);
          expect(find.text('Подтвердить  ↵'), findsNothing);
          await t.tap(find.text('Далее'));
          await t.pump();
          expect(memory.draft!['book']['page'], 1);
          await t.tap(find.byTooltip('Пауза'));
          await t.pumpAndSettle();
          await t.scrollUntilVisible(find.text('Продолжить'), 80);
          await t.tap(find.text('Продолжить'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 1500));
          expect(
            find.byKey(ValueKey('paper-${a.book!.layout.capacity + 1}')),
            findsOneWidget,
          );
          await t.tap(find.byTooltip('Пауза'));
          await t.pumpAndSettle();
        }
      },
    );
  }

  testWidgets('Sheet stays in place during review; mistakes open a new table', (
    t,
  ) async {
    final a = make(const PaperLayout(DisplayMode.list, 10, 1));
    final store = Memory();
    await t.pumpWidget(Training(store, Level.one, a, [], mode: a.mode));
    await t.tap(find.text('Продолжить'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    final first = find.byKey(const ValueKey('paper-1'));
    final position = t.getCenter(first);
    Future<void> tap(String s) async {
      await t.tap(find.text(s));
      await t.pump();
    }

    for (int i = 1; i < 10; i++) {
      await tap('Далее');
    }
    await tap('Готово');
    final frozen = a.elapsed;
    expect(t.getCenter(first), position);
    expect(find.text(paperText(a.tasks.first, true)), findsWidgets);
    await t.tap(first);
    await t.pump();
    for (int i = 1; i < 10; i++) {
      await tap('Далее');
    }
    await tap('Подтвердить проверку');
    expect(find.text(paperText(a.tasks.first, true)), findsNothing);
    expect(a.correcting, isTrue);
    expect(a.book!.layout.display, DisplayMode.table);
    await tap('Готово');
    await tap('Подтвердить проверку');
    await t.pumpAndSettle();
    expect(store.draft, isNull);
    expect(store.summary!['elapsed'], frozen);
    expect(store.summary!['accuracy'], 99);
  });
}
