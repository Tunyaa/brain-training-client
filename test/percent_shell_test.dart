import 'dart:io';
import 'dart:math';
import 'package:brain_training/exercises.dart';
import 'package:brain_training/fractions/math.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/ink_reader.dart';
import 'package:brain_training/percentages.dart';
import 'package:brain_training/session.dart';
import 'package:brain_training/storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'shell_test.dart' show Memory;

void main() {
  test('Random category slots cannot duplicate a fixed percent exercise', () {
    final ids = catalog.resolve([
      Percent.part.id,
      ...List.filled(4, '?Проценты'),
    ], Random(4));
    expect(ids.toSet(), Percent.values.map((k) => k.id).toSet());
  });
  test('Reopen existing SQLite history and a signed daily draft', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = await Directory.systemTemp.createTemp('mindkata-percent');
    final path = '${dir.path}/daily.db';
    addTearDown(() => dir.delete(recursive: true));
    var d = await LocalData.open(path: path);
    final f = d.fractions[Kind.reduce]!..level = 3;
    await f.save(result: f.begin('2026-12-27').result);
    final p = d.percentages[Percent.change]!..level = 2;
    final a = p.begin('2026-12-29');
    a.submit(a.tasks.first['answer']);
    a.raw = '−15,';
    await p.save();
    await d.db.close();
    d = await LocalData.open(path: path);
    final restored = d.percentages[Percent.change]!.begin('2026-12-29');
    expect(restored.raw, '−15,');
    expect(restored.pos, 1);
    expect(restored.tasks, a.tasks);
    expect(d.fractions[Kind.reduce]!.history.single['level'], 3);
    expect(d.fractions[Kind.reduce]!.level, 3);
    expect(d.percentages[Percent.whole]!.level, 1);
    await d.db.close();
  });
  for (final m in AnswerMode.values) {
    for (final display in DisplayMode.values) {
      testWidgets('Narrow signed input $m $display', (t) async {
        t.view.physicalSize = const Size(320, 568);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final data = LocalData(Memory());
        final k = Percent.change;
        final d = data.percentages[k]!
          ..level = 3
          ..display = display
          ..mode = m;
        final r = d.begin('2026-12-29');
        expect(r.tasks, hasLength(10));
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(InkReader.channel, (call) async {
          expect(call.method, 'decimal');
          expect(call.arguments, isA<List>());
          return '-42.50';
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(InkReader.channel, null),
        );
        await t.pumpWidget(
          MaterialApp(
            home: exercises[k.id]!.play(
              data,
              Session(r.date, () {}, (_) {}, () {}, () {}),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 1500));
        expect(t.takeException(), isNull);
        if (m == AnswerMode.keyboard) {
          for (final key in ['−', '4', '2', ',', '5']) {
            await t.tap(find.text(key).last);
            await t.pump();
          }
          expect(r.raw, '−42,5');
          await t.tap(find.byTooltip('Пауза'));
          await t.pump();
          await t.tap(find.text('Продолжить'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 1500));
          expect(find.text('−42,5%'), findsOneWidget);
        } else if (r.written) {
          await t.drag(
            find.byKey(const ValueKey('writing-pad')),
            const Offset(5, 15),
          );
          await t.pump();
          await t.tap(find.text('Далее'));
          await t.pump();
          await t.pump();
          expect(r.pos, 1);
          if (r.auto) expect(r.tasks[0]['read'], '−42,50');
        } else if (m == AnswerMode.choice) {
          await t.tap(find.text("${r.tasks[0]['answer']}%"));
          await t.pump();
          expect(r.pos, 1);
        } else if (r.sheet) {
          await t.scrollUntilVisible(find.text('Готово'), 200);
          await t.tap(find.text('Готово'));
          await t.pump();
          expect(find.text('Сверьте ответы'), findsOneWidget);
        }
        await t.pumpWidget(const SizedBox());
      });
    }
  }
}
