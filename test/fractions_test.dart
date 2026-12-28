import 'dart:convert';
import 'dart:math';
import 'package:brain_training/exercises.dart';
import 'package:brain_training/fractions/math.dart';
import 'package:brain_training/fractions/state.dart';
import 'package:brain_training/fractions/page.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/storage.dart';
import 'package:brain_training/session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'shell_test.dart' show Memory;

void main() {
  for (int level = 1; level <= 3; level++) {
    test('Exhaustive fraction pools level $level', () {
      final i = level - 1;
      final reduction = candidates(Kind.reduce, level, '').toList();
      expect(reduction.length, [229, 3509, 23923][i]);
      expect(
        reduction.where((p) => p.$1.simple.d == 1).length,
        [31, 208, 851][i],
      );
      for (final (kind, op, counts) in [
        (Kind.add, '+', [82, 80, 2030]),
        (Kind.add, '−', [51, 80, 2030]),
        (Kind.product, '×', [387, 1816, 12689]),
        (Kind.product, '÷', [919, 4668, 35222]),
        (Kind.compare, '<', [968, 325, 37945]),
        (Kind.compare, '=', [89, 78, 246]),
        (Kind.compare, '>', [968, 325, 37945]),
      ]) {
        expect(candidates(kind, level, op).length, counts[i], reason: op);
        final tasks = generate(kind, level, 30, Random(9), force: op);
        if (kind == Kind.compare) {
          expect(tasks.every((t) => t['answer'] == op), isTrue);
          continue;
        }
        final seen = <String>{};
        for (final t in tasks) {
          final pair = <String>[t['left'], t['right']];
          if (op == '+' || op == '×') pair.sort();
          expect(seen.add(pair.join(op)), isTrue);
          expect(t['op'], op);
        }
      }
      for (final k in [Kind.reduce, Kind.add, Kind.product]) {
        for (final t in generate(k, level, 30, Random(1))) {
          final choices = List<String>.from(t['choices']);
          expect(choices.toSet(), hasLength(3));
          expect(
            choices.where(
              (c) => check(t['answer'], c, false) == Verdict.correct,
            ),
            hasLength(1),
          );
          for (final c in choices) {
            expect(check(c, c, true), Verdict.correct);
          }
        }
      }
    });
  }
  Run run(AnswerMode mode, {int n = 2, Kind kind = Kind.reduce}) => Run(
    kind,
    1,
    n,
    mode,
    DisplayMode.single,
    '2026-12-29',
    random: Random(5),
  );
  test('Exact value before form and hints do not advance', () {
    final r = run(AnswerMode.keyboard);
    r.tasks[0]['answer'] = '2/3';
    for (final s in ['12/18', '24/36', '6/9']) {
      expect(r.submit(s), Verdict.reduce);
      expect(r.pos, 0);
    }
    expect(r.submit('2/3'), Verdict.correct);
    expect(r.pos, 1);
    expect(r.errors, 0);
    expect(check('3', '3/1', true), Verdict.integer);
    expect(check('3', '4/1', true), Verdict.wrong);
    expect(check('7/4', '1 3/4', true), Verdict.correct);
    expect(check('2/3', '6/9', false), Verdict.correct);
    expect(check('3', '1 2/0', true), Verdict.zero);
    expect(check('5', '5/', true), Verdict.missing);
    expect(check('5', '5', true), Verdict.correct);
    expect(
      check('7/4', '175000000000000000000/100000000000000000000', false),
      Verdict.correct,
    );
  });
  test('Repeated identical comparisons preserve position and order', () {
    final r = run(AnswerMode.keyboard, kind: Kind.compare);
    for (final t in r.tasks) {
      t['answer'] = '=';
    }
    r.submit('>');
    r.submit('<');
    r.settle();
    expect(r.ids, [0, 1]);
    r.submit('>');
    r.submit('=');
    r.settle();
    expect(r.ids, [0]);
    r.submit('=');
    r.settle();
    expect(r.ids, isEmpty);
    expect(r.errors, 3);
    expect(r.result['accuracy'], 0);
    expect(r.result['count'], 2);
  });
  test(
    'Pending ink survives restore, review and correction without penalty',
    () {
      final a = run(AnswerMode.recognition);
      for (final t in a.tasks) {
        t['answer'] = '3/4';
        a.ink = [
          [2, 3],
        ];
        a.submit('');
      }
      a.recognize(1, '7/8');
      a.settle();
      expect(a.waiting, isTrue);
      final r = Run.restore(Kind.reduce, jsonDecode(jsonEncode(a.json)));
      r.recognize(0, '6/8');
      r.settle();
      expect(r.review, isTrue);
      r.toggle(1);
      r.settle(confirmed: true);
      expect(r.ids, [0]);
      expect(r.errors, 0);
      r.submit('');
      r.recognize(0, '3/4');
      r.settle();
      expect(r.ids, isEmpty);
      expect(r.tasks.first.containsKey('ink'), isFalse);
    },
  );
  test('Paper and manual ink marks are reversible', () {
    for (final mode in [AnswerMode.paper, AnswerMode.handwriting]) {
      final r = run(mode);
      r.submit('');
      r.submit('');
      r.settle();
      r.toggle(0);
      r.toggle(0);
      r.toggle(1);
      r.settle(confirmed: true);
      expect(r.ids, [1]);
      expect(r.errors, 1);
    }
  });
  test(
    'SQLite stores independent daily drafts and commits history once',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final d = await LocalData.open(path: inMemoryDatabasePath);
      final f = d.fractions[Kind.reduce]!
        ..level = 3
        ..count = 5;
      expect(f.begin(null).tasks.length, 5);
      expect(f.draft, isNull);
      final r = f.begin('2026-12-29')..raw = '1 2/';
      expect(r.tasks.length, 15);
      await f.save();
      final restored = FractionData(d.db, Kind.reduce);
      await restored.load();
      expect(restored.draft!.raw, '1 2/');
      expect(restored.level, 3);
      expect(d.fractions[Kind.product]!.level, 1);
      await restored.save(result: r.result);
      final again = FractionData(d.db, Kind.reduce);
      await again.load();
      expect(again.history, hasLength(1));
      expect(again.draft, isNull);
      await d.db.close();
    },
  );
  testWidgets('Keyboard, pause, countdown and completion on a small phone', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final data = FractionData(Memory(), Kind.reduce);
    final r = data.begin('today');
    r.tasks.first['answer'] = '7/4';
    Json? result;
    await t.pumpWidget(
      MaterialApp(
        home: FractionPage(
          data,
          Session('today', () {}, (j) => result = j, () {}, () {}),
        ),
      ),
    );
    for (int n = 3; n > 0; n--) {
      expect(find.text('$n'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 500));
    }
    await t.tap(find.text('1'));
    await t.pump();
    await t.tap(find.text('Цел.'));
    await t.pump();
    await t.tap(find.byTooltip('Пауза'));
    await t.pump();
    await t.tap(find.text('Продолжить'));
    await t.pump();
    expect(r.raw, '1 ');
    expect(find.text('3'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1500));
    for (final k in [
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.slash,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.enter,
    ]) {
      await t.sendKeyEvent(
        k,
        character: k == LogicalKeyboardKey.enter ? null : k.keyLabel,
      );
      await t.pump();
    }
    expect(r.pos, 1);
    for (int j = 1; j < 15; j++) {
      r.tasks[j]['answer'] = '3';
      await t.tap(find.text('3').last);
      await t.pump();
      await t.tap(find.text('✓'));
      await t.pump();
    }
    expect(result?['errors'], 0);
    expect(data.draft, isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Catalog supports all layouts and comparison only has signs', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final k in Kind.values) {
      expect(catalog.categories[k.id], 'Дроби');
      for (final display in DisplayMode.values) {
        final data = FractionData(Memory(), k)
          ..display = display
          ..mode = AnswerMode.choice
          ..count = 5;
        await t.pumpWidget(
          MaterialApp(
            home: FractionPage(
              data,
              Session(null, () {}, (_) {}, () {}, () {}),
              key: UniqueKey(),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 1500));
        if (k == Kind.compare) {
          expect(find.text('<'), findsOneWidget);
          expect(find.text('Цел.'), findsNothing);
        }
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpWidget(const SizedBox());
  });
}
