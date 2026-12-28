import 'dart:async';
import 'package:brain_training/ink_reader.dart';
import 'dart:convert';
import 'dart:math';
import 'package:brain_training/cipher.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart';
import 'package:brain_training/main.dart';
import 'package:brain_training/views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'training_test.dart' show Memory, answer;

class Clock extends Stopwatch {
  int ms = 0;
  @override
  int get elapsedMilliseconds => ms;
  @override
  void reset() {
    ms = 0;
    super.reset();
  }
}

void main() {
  test('All approved mappings and exact arithmetic domains', () {
    expect(Cipher.symbols.split('').toSet().length, 30);
    final rng = Random(72);
    for (final level in Level.values.take(3)) {
      final key = Cipher.random(level, rng);
      expect(key.glyphs.split('').toSet().length, [4, 9, 14][level.index]);
    }
    expect(Cipher(Level.two, 'abc△□efgh').encode('100 ÷ 10'), '1□□ △ 1□');
    expect(
      Cipher(Level.three, 'abc△□☾efghijkl').encode('100 ÷ 10'),
      '☾□□ △ ☾□',
    );
    final key = Cipher(Level.one, Cipher.operations);
    final seen = <String, Set<String>>{};
    for (var i = 0; i < 300; i++) {
      for (final task in key.generate(30, rng)) {
        final e = task.expression;
        final [left, op, right] = e.text.split(' ');
        final a = int.parse(left), b = int.parse(right);
        (seen[op] ??= {}).add(e.text);
        if (op == '÷') {
          expect(b, inInclusiveRange(1, 10));
          expect(e.answer, inInclusiveRange(1, 10));
          expect(a, b * e.answer);
        } else {
          expect(a, inInclusiveRange(1, 9));
          expect(b, inInclusiveRange(1, 9));
          expect(e.answer, switch (op) {
            '+' => a + b,
            '−' => a - b,
            _ => a * b,
          });
          expect(e.answer, isNonNegative);
        }
      }
    }
    expect(Cipher.operations.split('').map((o) => seen[o]!.length), [
      81,
      45,
      81,
      100,
    ]);
  });
  test('Choice and retry preserve the encoded expression and key', () {
    final rng = Random(1);
    final key = Cipher.random(Level.three, rng);
    var a = Attempt(
      Level.three,
      DateTime.now(),
      true,
      key.generate(10, rng),
      cipher: key,
      mode: AnswerMode.choice,
    );
    final first = a.current;
    answer(a, 99);
    for (int i = 1; i < 10; i++) {
      answer(a, a.current.expression.answer);
    }
    final options = a.options;
    a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
    expect(a.cipher!.glyphs, key.glyphs);
    expect(a.current, first);
    expect(a.options, options);
    expect(options.length, 3);
    answer(a, first.expression.answer);
    expect(a.done, isTrue);
  });
  for (final mode in AnswerMode.values) {
    for (final display in DisplayMode.values) {
      testWidgets('Compact phone: $mode $display', (t) async {
        await t.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final store = Memory();
        await t.pumpWidget(
          Training(
            store,
            Level.three,
            null,
            [],
            coded: true,
            count: 10,
            mode: mode,
            display: display,
          ),
        );
        await t.ensureVisible(find.text('Свободная · 10'));
        await t.pumpAndSettle();
        await t.tap(find.text('Свободная · 10'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 1500));
        expect(store.draft!.practice, isTrue);
        expect(store.draft!.tasks.length, 10);
        expect(find.byType(CipherKey), findsOneWidget);
        final key = store.draft!.cipher!;
        for (final glyph in key.glyphs.split('')) {
          expect(find.text(glyph), findsOneWidget);
        }
        await t.tap(find.byTooltip('Пауза'));
        await t.pump();
        expect(find.byType(CipherKey), findsNothing);
        await t.pumpWidget(const SizedBox());
      });
    }
  }
  testWidgets('Daily time includes both retries and excludes countdown', (
    t,
  ) async {
    final store = Memory();
    final watch = Clock();
    await t.pumpWidget(
      Training(
        store,
        Level.one,
        null,
        [],
        coded: true,
        count: 10,
        stopwatch: watch,
      ),
    );
    await t.tap(find.text('Ежедневная · 30'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    final a = store.draft!;
    expect(a.tasks.length, 30);
    expect(a.practice, isFalse);
    Future<void> send(int n) async {
      for (final digit in '$n'.split('')) {
        await t.tap(find.widgetWithText(FilledButton, digit));
        await t.pump();
      }
      await t.tap(find.text('Подтвердить  ↵'));
      await t.pump();
    }

    watch.ms = 90000;
    await send(99);
    for (int i = 1; i < 30; i++) {
      await send(a.current.expression.answer);
    }
    watch.ms = 100000;
    await send(99);
    watch.ms = 104000;
    await send(a.current.expression.answer);
    expect(store.saved!['total'], 104000);
    expect(store.saved!['errors'], 2);
  });
  testWidgets('Recognition wait and manual dispute do not advance coded time', (
    t,
  ) async {
    final rng = Random(5);
    final cipher = Cipher.random(Level.three, rng);
    final a = Attempt(
      Level.three,
      DateTime.now(),
      true,
      cipher.generate(10, rng),
      cipher: cipher,
      mode: AnswerMode.recognition,
    );
    for (var i = 0; i < 9; i++) {
      a.draft.add([10, 20, 30, 40]);
      a.submitInk();
      a.receive(0, i, a.tasks[i].expression.answer.toString());
    }
    final pending = Completer<String>();
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      InkReader.channel,
      (_) => pending.future,
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(InkReader.channel, null),
    );
    final watch = Clock();
    final store = Memory();
    await t.pumpWidget(
      Training(
        store,
        a.level,
        a,
        [],
        mode: a.mode,
        count: 10,
        coded: true,
        stopwatch: watch,
      ),
    );
    await t.tap(find.text('Продолжить'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    watch.ms = 15000;
    await t.drag(
      find.byKey(const ValueKey('writing-pad')),
      const Offset(20, 30),
    );
    await t.pump();
    await t.tap(find.text('Далее'));
    await t.pump();
    expect(watch.isRunning, isFalse);
    expect(a.waiting, isTrue);
    await t.pump(const Duration(seconds: 3));
    pending.complete('99');
    await t.pumpAndSettle();
    expect(watch.isRunning, isFalse);
    await t.tap(find.byKey(const ValueKey('review-10')));
    await t.pump();
    await t.tap(find.text('Подтвердить проверку'));
    await t.pumpAndSettle();
    expect(store.saved!['total'], 15000);
    expect(store.saved!['errors'], 0);
  });
}
