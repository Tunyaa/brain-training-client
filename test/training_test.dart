import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show AppLifecycleState;
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart';
import 'package:brain_training/main.dart';
import 'package:brain_training/storage.dart';
import 'package:brain_training/views.dart' show TaskTable, WrittenAnswer;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show ValueKey, Semantics, Directionality, TextDirection;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Attempt hundred() => Attempt(
  Level.one,
  DateTime.now(),
  false,
  List.generate(
    100,
    (i) => (number: i + 1, expression: (text: '7 − 7', answer: 0)),
  ),
);

void answer(Attempt a, int n) {
  a.input = n.toString();
  a.confirm();
}

class RetryWatch extends Stopwatch {
  @override
  int get elapsedMilliseconds => 3000;
}

class Memory implements Storage {
  Json? saved;
  Attempt? draft;
  @override
  Future<void> save(
    Level level,
    Attempt? attempt, {
    Json? result,
    AnswerMode mode = AnswerMode.keyboard,
    DisplayMode display = DisplayMode.single,
    int count = 100,
  }) async {
    saved = result;
    draft = attempt;
  }
}

void main() {
  for (final size in [25, 50, 100]) {
    test('Length $size survives restore, retry and record filtering', () {
      var a = Attempt(
        Level.one,
        DateTime.now(),
        false,
        generate(Level.one, count: size),
      );
      answer(a, a.current.expression.answer + 1);
      a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
      for (int i = 1; i < size; i++) {
        answer(a, a.current.expression.answer);
      }
      expect(a.correcting, isTrue);
      expect(a.current.number, 1);
      answer(a, a.current.expression.answer);
      final result = a.summary(DateTime.now(), null);
      expect(result['accuracy'], 100 - 100 ~/ size);
      final perfect = {...result, 'errors': 0, 'total': 42000};
      expect(recordFor([perfect], Level.one, size), 42000);
      expect(recordFor([perfect], Level.one, size == 25 ? 50 : 25), isNull);
    });
  }
  testWidgets('Length selection starts a shorter attempt', (t) async {
    final store = Memory();
    await t.pumpWidget(Training(store, Level.one, null, []));
    await t.tap(find.text('Настроить'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('25'), 100);
    await t.pumpAndSettle();
    await t.tap(find.text('25'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byTooltip('Назад'), -100);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Назад'));
    await t.pumpAndSettle();
    expect(find.text('25 примеров'), findsOneWidget);
    await t.tap(find.text('Начать'));
    await t.pump();
    expect(store.draft!.tasks.length, 25);
    await t.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: Semantics()),
    );
  });
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  Attempt written(int count, {Level level = Level.one}) {
    final a = Attempt(
      level,
      DateTime.now(),
      false,
      generate(level, random: Random(61)),
      mode: AnswerMode.handwriting,
    );
    for (var i = 0; i < count; i++) {
      a.draft.add([i, 0, 500, 700]);
      a.submitInk();
    }
    return a;
  }

  for (final display in DisplayMode.values) {
    testWidgets('Written answer after Next and resume: ${display.name}', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final a = written(0);
      await t.pumpWidget(
        Training(Memory(), a.level, a, [], mode: a.mode, display: display),
      );
      Future<void> resume() async {
        await t.scrollUntilVisible(find.text('Продолжить'), 80);
        await t.tap(find.text('Продолжить'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 1500));
        await t.pump();
      }

      await resume();
      final pad = find.byKey(const ValueKey('writing-pad'));
      await t.drag(pad, const Offset(22, 0));
      await t.pump();
      await t.drag(pad, const Offset(0, 20));
      await t.pump();
      expect(find.byType(WrittenAnswer), findsNothing);
      final saved = a.draft;
      await t.tap(find.text('Далее'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      expect(a.current.number, 2);
      expect(
        t.widget<WrittenAnswer>(find.byType(WrittenAnswer)).drawing,
        same(saved),
      );
      expect(find.text('✓'), findsNothing);
      await t.tap(find.byTooltip('Пауза'));
      await t.pumpAndSettle();
      expect(find.byType(WrittenAnswer), findsNothing);
      await resume();
      expect(
        t.widget<WrittenAnswer>(find.byType(WrittenAnswer)).drawing,
        same(saved),
      );
      await t.tap(find.byTooltip('Пауза'));
      await t.pumpAndSettle();
    });
  }

  testWidgets('Retry table only shows ink from this round', (t) async {
    final a = written(100);
    a.toggleMark(7);
    a.toggleMark(96);
    a.reviewPage = a.reviewPages - 1;
    a.confirmReview();
    Future<void> draw() => t.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: TaskTable(a)),
    );
    await draw();
    expect(find.byType(WrittenAnswer), findsNothing);
    a.draft.add([500, 500]);
    a.submitInk();
    await draw();
    expect(t.widget<WrittenAnswer>(find.byType(WrittenAnswer)).drawing, [
      [500, 500],
    ]);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cell-7')),
        matching: find.byType(WrittenAnswer),
      ),
      findsOneWidget,
    );
  });

  test(
    'SQLite restores strokes and review, then stores only the summary',
    () async {
      final dir = await Directory.systemTemp.createTemp('mindkata_ink_');
      final path = '${dir.path}/ink.db';
      var db = await LocalData.open(path: path);
      addTearDown(() async {
        await db.db.close();
        await dir.delete(recursive: true);
      });
      var a = written(99)..elapsed = 160000;
      expect(a.submitInk(), isFalse);
      a.draft.add([200, 100, 200, 700]);
      await db.save(Level.one, a, mode: a.mode);
      await db.db.close();
      db = await LocalData.open(path: path);
      a = db.draft!;
      expect(a.current.number, 100);
      expect(a.draft.single, [200, 100, 200, 700]);
      a.draft.add([600, 100, 600, 700]);
      expect(a.submitInk(), isTrue);
      expect(a.reviewing, isTrue);
      expect(a.drawingAt(99), hasLength(2));
      expect(a.confirmReview(), isFalse);
      a.reviewPage = 19;
      a.toggleMark(96);
      a.reviewPage = 1;
      a.toggleMark(7);
      a.reviewPage = 16;
      a.toggleMark(84);
      await db.save(Level.one, a, mode: a.mode);
      await db.db.close();
      db = await LocalData.open(path: path);
      a = db.draft!;
      expect(a.reviewPage, 16);
      expect(a.marks, {7, 84, 96});
      expect(a.errors, 0);
      expect(db.history, isEmpty);
      a.toggleMark(84);
      a.reviewPage = 19;
      expect(a.confirmReview(), isTrue);
      expect(a.confirmReview(), isFalse);
      expect(a.current.number, 7);
      expect(a.errors, 2);
      for (final n in [7, 96]) {
        expect(a.current.number, n);
        a.draft.add([n, n]);
        a.submitInk();
      }
      expect(a.drawingAt(1).single, [96, 96]);
      a.toggleMark(96);
      a.confirmReview();
      expect(a.passLength, 1);
      expect(a.current.number, 96);
      a.draft.add([3, 5]);
      a.submitInk();
      a.confirmReview();
      expect(a.drawings, isEmpty);
      final result = a.summary(DateTime.now(), null);
      expect(result['accuracy'], 98);
      expect(result['errors'], 3);
      expect(result['total'], 160000);
      await db.save(Level.one, null, result: result, mode: a.mode);
      await db.db.close();
      db = await LocalData.open(path: path);
      expect(db.draft, isNull);
      expect(db.history.single, result);
      for (final key in ['drawings', 'tasks', 'draft', 'answers']) {
        expect(db.history.single.containsKey(key), isFalse);
      }
    },
  );

  for (final display in DisplayMode.values) {
    testWidgets('Handwriting: ${display.name}, all levels, explicit submit', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final level in Level.values) {
        final a = written(99, level: level);
        final memory = Memory();
        await t.pumpWidget(
          Training(
            memory,
            level,
            a,
            [],
            mode: a.mode,
            display: display,
            key: ValueKey(level),
          ),
        );
        await t.scrollUntilVisible(find.text('Продолжить'), 80);
        await t.tap(find.text('Продолжить'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 1500));
        final pad = find.byKey(const ValueKey('writing-pad'));
        await t.tap(find.text('Далее'));
        await t.pump();
        expect(a.current.number, 100);
        await t.drag(pad, const Offset(12, 20));
        await t.pump();
        await t.tap(find.text('Очистить'));
        await t.pump();
        expect(a.draft, isEmpty);
        await t.drag(pad, const Offset(18, 18));
        await t.pump(const Duration(seconds: 2));
        await t.drag(pad, const Offset(-16, -20));
        await t.pump();
        expect(a.draft, hasLength(2));
        expect(a.reviewing, isFalse);
        await t.tap(find.text('Далее'));
        await t.pumpAndSettle();
        expect(find.text('Самопроверка'), findsOneWidget);
        expect(memory.saved, isNull);
        final frozen = a.elapsed;
        await t.tap(find.byKey(const ValueKey('review-1')));
        await t.pump();
        await t.tap(find.text('Далее'));
        await t.pump();
        await t.tap(find.byTooltip('Предыдущая страница'));
        await t.pump();
        expect(a.marks, {1});
        expect(a.elapsed, frozen);
        await t.tap(find.byTooltip('Пауза'));
        await t.pumpAndSettle();
        expect(memory.draft!.reviewing, isTrue);
      }
    });
  }

  testWidgets('Review ends in a correction table and a single result', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final a = written(100)..elapsed = 160000;
    final memory = Memory();
    await t.pumpWidget(
      Training(memory, Level.one, a, [], stopwatch: RetryWatch(), mode: a.mode),
    );
    await t.tap(find.text('Продолжить'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    await t.tap(find.byKey(const ValueKey('review-2')));
    await t.pump();
    for (var page = 1; page < 20; page++) {
      await t.tap(find.text('Далее'));
      await t.pumpAndSettle();
      expect(a.reviewPage, page);
    }
    expect(find.byKey(const ValueKey('review-100')), findsOneWidget);
    await t.tap(find.text('Подтвердить проверку'));
    await t.pumpAndSettle();
    expect(find.byType(TaskTable), findsOneWidget);
    expect(find.byKey(const ValueKey('cell-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('cell-1')), findsNothing);
    await t.drag(
      find.byKey(const ValueKey('writing-pad')),
      const Offset(5, 20),
    );
    await t.pump();
    await t.tap(find.text('Далее'));
    await t.pumpAndSettle();
    await t.tap(find.text('Подтвердить проверку'));
    await t.pumpAndSettle();
    expect(memory.saved!['total'], 163000);
    expect(memory.saved!['accuracy'], 99);
    expect(memory.saved!['errors'], 1);
    expect(memory.draft, isNull);
    expect(a.drawings, isEmpty);
    expect(find.text('02:43'), findsOneWidget);
  });

  testWidgets('Cancel or discard a paused attempt', (t) async {
    final store = Memory();
    final a = hundred()..elapsed = 9000;
    answer(a, 1);
    await t.pumpWidget(Training(store, Level.one, a, []));
    Future<void> tap(String label) async {
      await t.ensureVisible(find.text(label));
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap('Прервать');
    await tap('Отмена');
    expect(find.text('Пример № 2'), findsOneWidget);
    await tap('Прервать');
    await tap('Сбросить попытку');
    expect(store.draft, isNull);
    expect(store.saved, isNull);
    await t.tap(find.byTooltip('Назад'));
    await t.pumpAndSettle();
    expect(find.text('Начать'), findsOneWidget);
    expect(find.text('Продолжить'), findsNothing);
    await t.tap(find.text('Начать'));
    await t.pump();
    expect(store.draft!.errors, 0);
    expect(store.draft!.current.number, 1);
    expect(store.draft!.practice, isFalse);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('2'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('1'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 499));
    expect(find.byTooltip('Пауза'), findsNothing);
    await t.pump(const Duration(milliseconds: 1));
    await t.tap(find.byTooltip('Пауза'));
    await t.pumpAndSettle();
  });

  Finder cell(int n) => find.byKey(ValueKey('cell-$n'));

  testWidgets('Таблица: № 20 → 21 и № 60 → 61 после ошибки', (t) async {
    t.view.physicalSize = const Size(520, 920);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final a = hundred();
    Future<void> draw() => t.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: TaskTable(a)),
    );
    for (final n in [20, 60]) {
      while (a.current.number < n) {
        answer(a, 0);
      }
      await draw();
      expect(t.widget<Semantics>(cell(n)).properties.selected, isTrue);
      final before = t.getCenter(cell(n));
      answer(a, 1);
      await draw();
      final after = t.getCenter(cell(n + 1));
      expect(after.dx, greaterThan(before.dx));
      expect(after.dy, lessThan(before.dy));
      expect(t.widget<Semantics>(cell(n + 1)).properties.selected, isTrue);
    }
    expect(a.errors, 2);
    expect(cell(1), findsNothing);
  });

  test('Таблица исправлений хранит номера и позиции при восстановлении', () {
    var a = hundred();
    for (var n = 1; n <= 100; n++) {
      answer(a, [7, 42, 96].contains(n) ? 1 : 0);
    }
    answer(a, 1);
    a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
    expect(a.passPosition, 1);
    expect(a.passLength, 3);
    expect(a.passTask(0).number, 7);
    expect(a.passAnswer(0), 1);
    expect(a.passAnswer(1), isNull);
    expect(a.current.number, 42);
    answer(a, 0);
    answer(a, 0);
    expect(a.passLength, 1);
    expect(a.passPosition, 0);
    expect(a.current.number, 7);
    expect(a.passAnswer(0), isNull);
    answer(a, 0);
    expect(a.done, isTrue);
    expect(a.total, 0);
  });

  for (final mode in [AnswerMode.keyboard, AnswerMode.choice]) {
    testWidgets('Таблица на телефоне: пять уровней, ${mode.name}', (t) async {
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      for (final level in Level.values) {
        t.view.physicalSize = const Size(320, 568);
        final a = Attempt(
          level,
          DateTime.now(),
          false,
          generate(level, random: Random(45)),
          mode: mode,
        );
        for (var i = 0; i < 60; i++) {
          answer(a, a.current.expression.answer);
        }
        await t.pumpWidget(
          Training(
            Memory(),
            level,
            a,
            [],
            mode: mode,
            display: DisplayMode.table,
            key: ValueKey(level),
          ),
        );
        await t.scrollUntilVisible(find.text('Продолжить'), 80);
        await t.tap(find.text('Продолжить'));
        await t.pump();
        expect(cell(61), findsNothing);
        await t.pump(const Duration(milliseconds: 1500));
        expect(cell(61).hitTestable(), findsOneWidget);
        await t.tap(cell(62));
        expect(a.current.number, 61);
        if (mode == AnswerMode.keyboard) {
          await t.tap(find.text('−'));
          await t.pump();
        }
        final options = a.options;
        t.view.physicalSize = const Size(412, 880);
        await t.pump();
        expect(t.widget<Semantics>(cell(61)).properties.selected, isTrue);
        if (mode == AnswerMode.keyboard) {
          expect(
            find.descendant(of: cell(61), matching: find.text('= −')),
            findsOneWidget,
          );
          await t.tap(find.text('0'));
          await t.pump();
          await t.tap(find.bySemanticsLabel('Подтвердить ответ'));
        } else {
          expect(a.options, options);
          await t.tap(
            find
                .text(
                  a.current.expression.answer.toString().replaceFirst('-', '−'),
                )
                .last,
          );
        }
        await t.pump();
        expect(a.current.number, 62);
        expect(t.widget<Semantics>(cell(62)).properties.selected, isTrue);
        await t.tap(find.byTooltip('Пауза'));
        await t.pumpAndSettle();
      }
    });
  }

  testWidgets('Список: переход 60 → 61, прокрутка, пауза и ввод', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final a = hundred();
    for (var i = 0; i < 59; i++) {
      answer(a, 0);
    }
    await t.pumpWidget(Training(Memory(), Level.one, a, []));
    await t.tap(find.text('Настроить'));
    await t.pumpAndSettle();
    await t.tap(find.text('Списком'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Назад'));
    await t.pumpAndSettle();
    Future<void> resume() async {
      await t.tap(find.text('Продолжить'));
      await t.pump();
      expect(find.text('7 − 7'), findsNothing);
      await t.pump(const Duration(milliseconds: 1500));
      await t.pump();
    }

    Finder row(int n) => find.byKey(ValueKey('row-$n'));
    await resume();
    expect(t.widget<Semantics>(row(60)).properties.selected, isTrue);
    await t.tap(row(63));
    expect(a.current.number, 60);
    await t.drag(row(60), const Offset(0, -340));
    await t.pump(const Duration(seconds: 1));
    await t.sendKeyEvent(LogicalKeyboardKey.digit1, character: '1');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    await t.pump();
    expect(row(61).hitTestable(), findsOneWidget);
    expect(a.errors, 1);
    expect(a.current.number, 61);
    await t.tap(find.text('−'));
    await t.pump();
    await t.tap(find.byTooltip('Пауза'));
    await t.pumpAndSettle();
    await resume();
    expect(
      find.descendant(of: row(61), matching: find.text('−')),
      findsOneWidget,
    );
    await t.tap(find.byTooltip('Пауза'));
    await t.pumpAndSettle();
  });

  testWidgets('Выбор в списке: после № 100 остаются только ошибки', (t) async {
    final a = Attempt(
      Level.one,
      DateTime.now(),
      false,
      hundred().tasks,
      mode: AnswerMode.choice,
    );
    for (var n = 1; n <= 99; n++) {
      answer(a, n == 8 ? 1 : 0);
    }
    final mem = Memory();
    await t.pumpWidget(
      Training(mem, Level.one, a, [], display: DisplayMode.list),
    );
    await t.tap(find.text('Продолжить'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    await t.pump();
    expect(find.text('№100').hitTestable(), findsOneWidget);
    final wrong = a.options.firstWhere((n) => n != 0);
    await t.tap(find.text('$wrong').last);
    await t.pump();
    expect(find.text('№8'), findsOneWidget);
    expect(find.text('№100'), findsOneWidget);
    expect(find.text('№99'), findsNothing);
    expect(find.text('7 − 7'), findsNWidgets(2));
    await t.tap(find.text('0').last);
    await t.pump();
    expect(a.current.number, 100);
    await t.tap(find.text('0').last);
    await t.pumpAndSettle();
    expect(mem.saved!['accuracy'], 98);
    expect(mem.saved!['errors'], 2);
  });

  test('Три разных варианта на каждом уровне, в том числе на границах', () {
    final rng = Random(107);
    final bounds = [(0, 18), (1, 29), (0, 60), (-729, 729), (-20736, 20736)];
    for (final l in Level.values) {
      final (lo, hi) = bounds[l.index];
      final positions = <int>{};
      for (final n in [
        lo,
        hi,
        for (final task in generate(l, random: rng)) task.expression.answer,
      ]) {
        final options = alternatives(l, n, rng);
        expect(options, hasLength(3));
        expect(options.toSet(), hasLength(3));
        expect(options, contains(n));
        expect(options, everyElement(inInclusiveRange(lo, hi)));
        positions.add(options.indexOf(n));
      }
      expect(positions, {0, 1, 2});
    }
  });

  test('Черновик первого выпуска остаётся с клавиатурой', () {
    final data = hundred().toJson()..remove('mode');
    expect(Attempt.restore(data).mode, AnswerMode.keyboard);
  });

  testWidgets(
    'Вариант сразу подтверждается, счётчик ошибок и повтор работают после паузы',
    (t) async {
      final a = Attempt(
        Level.one,
        DateTime.now(),
        false,
        hundred().tasks,
        mode: AnswerMode.choice,
      );
      for (var i = 0; i < 99; i++) {
        answer(a, 0);
      }
      final mem = Memory();
      await t.pumpWidget(
        Training(mem, Level.one, a, [], mode: AnswerMode.choice),
      );
      Future<void> resume() async {
        await t.tap(find.text('Продолжить'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 1500));
      }

      await resume();
      expect(find.text('Подтвердить  ↵'), findsNothing);
      final wrong = a.options.firstWhere((n) => n != 0);
      await t.tap(find.text('$wrong'));
      await t.pump();
      expect(a.errors, 1);
      expect(a.correcting, isTrue);
      final before = a.options;
      await t.tap(find.byTooltip('Пауза'));
      await t.pumpAndSettle();
      await t.tap(find.text('Настроить'));
      await t.pumpAndSettle();
      await t.tap(find.text('Цифровая клавиатура'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Назад'));
      await t.pumpAndSettle();
      await resume();
      expect(a.options, before);
      expect(a.mode, AnswerMode.choice);
      await t.tap(find.text('0'));
      await t.pumpAndSettle();
      expect(mem.saved!['accuracy'], 99);
      expect(mem.saved!['errors'], 1);
    },
  );

  test(
    'SQLite: способ следующей сотни независим от активных вариантов',
    () async {
      final dir = await Directory.systemTemp.createTemp('brain_choices_');
      final path = '${dir.path}/test.db';
      var data = await LocalData.open(path: path);
      addTearDown(() async {
        await data.db.close();
        await dir.delete(recursive: true);
      });
      final a = Attempt(
        Level.one,
        DateTime.now(),
        false,
        hundred().tasks,
        mode: AnswerMode.choice,
      );
      answer(a, 1);
      final options = a.options;
      await data.save(
        Level.two,
        a,
        mode: AnswerMode.keyboard,
        display: DisplayMode.list,
      );
      await data.db.close();
      data = await LocalData.open(path: path);
      expect(data.mode, AnswerMode.keyboard);
      expect(data.display, DisplayMode.list);
      expect(data.draft!.mode, AnswerMode.choice);
      expect(data.draft!.options, options);
      expect(data.draft!.errors, 1);
      await data.save(Level.two, null, mode: AnswerMode.choice);
      await data.db.close();
      data = await LocalData.open(path: path);
      expect(data.mode, AnswerMode.choice);
    },
  );
  test('Пустой ввод, минус, пять цифр и удаление', () {
    final a = hundred();
    expect(a.confirm(), isNull);
    a.edit('−');
    expect(a.confirm(), isNull);
    for (final c in '207369'.split('')) {
      a.edit(c);
    }
    expect(a.input, '-20736');
    a.edit('⌫');
    a.edit('−');
    expect(a.input, '2073');
    expect(a.current.number, 1);
  });

  test('Два совпадающих выражения, повторная ошибка, один итог', () {
    var a = hundred()..elapsed = 160000;
    for (var n = 1; n <= 100; n++) {
      answer(a, n == 7 || n == 8 ? 1 : 0);
    }
    expect(a.current.number, 7);
    answer(a, 1);
    a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
    expect(a.current.number, 8);
    answer(a, 0);
    expect(a.current.number, 7);
    answer(a, 0);
    expect(a.done, isTrue);
    final r = a.summary(DateTime.now(), 140000);
    expect(clock(r['total']), '02:40');
    expect(r['accuracy'], 98);
    expect(r['errors'], 3);
    expect(r.containsKey('answers'), isFalse);
    expect(r.containsKey('tasks'), isFalse);
    expect(recordFor([r], Level.one), isNull);
    final perfect = {...r, 'errors': 0};
    expect(recordFor([perfect], Level.one), 160000);
    expect(recordFor([perfect], Level.two), isNull);
    expect(
      recordFor([
        {...perfect, 'practice': true},
      ], Level.one),
      isNull,
    );
    expect(a.resumable(a.started.add(const Duration(hours: 26))), isFalse);
  });

  test('SQLite: № 61, ввод, счётчик ошибок и атомарное завершение', () async {
    final dir = await Directory.systemTemp.createTemp('brain_test_');
    final path = '${dir.path}/test.db';
    var data = await LocalData.open(path: path);
    addTearDown(() async {
      await data.db.close();
      await dir.delete(recursive: true);
    });
    final a = hundred()..elapsed = 134000;
    for (var i = 0; i < 60; i++) {
      answer(a, i == 7 ? 1 : 0);
    }
    a.edit('−');
    await data.save(Level.five, a);
    await data.db.close();
    data = await LocalData.open(path: path);
    final b = data.draft!;
    expect(data.level, Level.five);
    expect(b.level, Level.one);
    expect(b.tasks, a.tasks);
    expect(b.current.number, 61);
    expect(b.input, '-');
    expect(clock(b.total), '02:14');
    for (var i = 0; i < 40; i++) {
      answer(b, 0);
    }
    expect(b.current.number, 8);
    answer(b, 0);
    final result = b.summary(DateTime.now(), null);
    await data.save(Level.five, null, result: result);
    await data.save(Level.five, null, result: result);
    await data.db.close();
    data = await LocalData.open(path: path);
    expect(data.draft, isNull);
    expect(data.history.single['accuracy'], 99);
  });

  testWidgets('Маленький экран: уровень 5, сворачивание и возврат', (t) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(Training(Memory(), Level.one, null, []));
    await t.scrollUntilVisible(find.text('Настроить'), 120);
    await t.tap(find.text('Настроить'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Уровень 5'), 120);
    await t.tap(find.text('Уровень 5'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Начать'), 100);
    await t.tap(find.text('Начать'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    for (final c in '−20736'.split('')) {
      await t.tap(find.text(c).last);
      await t.pump();
    }
    expect(find.text('−20736'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('−20736'), findsNothing);
    await t.scrollUntilVisible(find.text('Продолжить'), 100);
    await t.tap(find.text('Продолжить'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('−20736'), findsOneWidget);
    await t.tap(find.byTooltip('Пауза'));
    await t.pumpAndSettle();
  });

  testWidgets('Телефон: отсчёт, Enter, пауза, исправление и итоги', (t) async {
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final a = hundred();
    final store = Memory();
    await t.pumpWidget(Training(store, Level.one, a, []));
    Future<void> resume() async {
      await t.tap(find.text('Продолжить'));
      await t.pump();
      expect(find.text('3'), findsOneWidget);
      expect(find.text('7 − 7'), findsNothing);
      await t.pump(const Duration(milliseconds: 1500));
      expect(find.text('7 − 7'), findsOneWidget);
    }

    await resume();
    await t.tap(find.text('1'));
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(a.errors, 1);
    expect(a.current.number, 2);
    await t.tap(find.byTooltip('Пауза'));
    await t.pumpAndSettle();
    expect(find.text('7 − 7'), findsNothing);
    final frozen = a.elapsed;
    await t.pump(const Duration(seconds: 20));
    await resume();
    expect(a.elapsed, frozen);
    for (var i = 0; i < 100; i++) {
      await t.tap(find.text('0'));
      await t.pump();
      await t.tap(find.bySemanticsLabel('Подтвердить ответ'));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(find.text('99%'), findsOneWidget);
    expect(store.saved!['errors'], 1);
    expect(store.saved!['total'], a.elapsed);
  });
}
