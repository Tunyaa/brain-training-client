import 'dart:convert';
import 'dart:io';
import 'dart:ui' show AppLifecycleState;
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart';
import 'package:brain_training/main.dart';
import 'package:brain_training/storage.dart';
import 'package:flutter/services.dart';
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

class Memory implements Storage {
  Json? saved;
  @override
  Future<void> save(Level level, Attempt? attempt, {Json? result}) async {
    saved = result;
  }
}

void main() {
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
    expect(clock(r['total']), '02:55');
    expect(r['accuracy'], 98);
    expect(r['errors'], 3);
    expect(r.containsKey('answers'), isFalse);
    expect(r.containsKey('tasks'), isFalse);
    expect(recordFor([r], Level.one), isNull);
    final perfect = {...r, 'errors': 0};
    expect(recordFor([perfect], Level.one), 175000);
    expect(recordFor([perfect], Level.two), isNull);
    expect(
      recordFor([
        {...perfect, 'practice': true},
      ], Level.one),
      isNull,
    );
    expect(a.resumable(a.started.add(const Duration(hours: 26))), isFalse);
  });

  test('SQLite: № 61, ввод, штраф и атомарное завершение', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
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
    expect(clock(b.total), '02:19');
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
    await t.pump(const Duration(seconds: 3));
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
    await t.pump(const Duration(seconds: 3));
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
      await t.pump(const Duration(seconds: 3));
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
    expect(store.saved!['total'], a.elapsed + 5000);
  });
}
