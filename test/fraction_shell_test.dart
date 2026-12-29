import 'package:brain_training/fractions/math.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/ink_reader.dart';
import 'package:brain_training/shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'shell_test.dart' show fixture, tap;

void main() {
  testWidgets(
    'Free catalog, paper table and reversible review end in a single result',
    (t) async {
      final s = fixture([Kind.reduce.id]);
      final f = s.free.fractions[Kind.reduce]!
        ..mode = AnswerMode.paper
        ..display = DisplayMode.table
        ..count = 5;
      await t.pumpWidget(s);
      await tap(t, freeTitle);
      await tap(t, 'Дроби');
      await tap(t, Kind.reduce.title);
      await t.pump(const Duration(milliseconds: 1500));
      await tap(t, 'Готово');
      expect(find.text('Сверьте ответы'), findsOneWidget);
      await tap(t, '№ 1');
      expect(find.text('Ошибка'), findsOneWidget);
      await tap(t, '№ 1');
      await tap(t, 'Подтвердить');
      expect(f.history.single['errors'], 0);
      expect(f.history.single['count'], 5);
      expect(s.daily.fractions[Kind.reduce]!.history, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Daily ink sends only strokes and reviews uncertain readings', (
    t,
  ) async {
    final s = fixture([Kind.reduce.id]);
    final f = s.daily.fractions[Kind.reduce]!..mode = AnswerMode.recognition;
    var calls = 0;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(InkReader.channel, (call) async {
      expect(call.method, 'fraction');
      expect(call.arguments, isA<List>());
      final i = calls++;
      return i == 0 ? '?' : f.draft!.tasks[i]['answer'];
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(InkReader.channel, null),
    );
    await t.pumpWidget(s);
    await tap(t, dailyTitle);
    await tap(t, 'Начать');
    await t.pump(const Duration(milliseconds: 1500));
    for (int i = 0; i < 15; i++) {
      await t.drag(
        find.byKey(const ValueKey('writing-pad')),
        const Offset(15, 30),
      );
      await t.pump();
      await t.tap(find.text('Далее'));
      await t.pump();
      await t.pump();
    }
    expect(calls, 15);
    expect(find.text('Проверьте распознавание'), findsOneWidget);
    expect(find.text('Не удалось прочитать'), findsOneWidget);
    await tap(t, 'Написано верно');
    await tap(t, 'Подтвердить');
    expect(f.history.single['errors'], 0);
    expect(f.draft, isNull);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Recognized 8 2/5 completes 14/15 divided by 1/9 without review',
    (t) async {
      final s = fixture([Kind.product.id]);
      final f = s.daily.fractions[Kind.product]!
        ..level = 2
        ..mode = AnswerMode.recognition;
      int calls = 0;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(InkReader.channel, (call) async {
        expect(call.method, 'fraction');
        final i = calls++;
        return i == 0 ? '8 2/5' : f.draft!.tasks[i]['answer'];
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(InkReader.channel, null),
      );
      await t.pumpWidget(s);
      await tap(t, dailyTitle);
      await tap(t, 'Начать');
      final r = f.draft!;
      r.tasks.first.addAll({
        'left': '14/15',
        'op': '÷',
        'right': '1/9',
        'answer': compute(
          const Ratio(14, 15),
          '÷',
          const Ratio(1, 9),
        ).toString(),
      });
      expect(r.tasks.first['answer'], '42/5');
      await t.pump(const Duration(milliseconds: 1500));
      for (int i = 0; i < 15; i++) {
        await t.drag(
          find.byKey(const ValueKey('writing-pad')),
          const Offset(15, 30),
        );
        await t.pump();
        await t.tap(find.text('Далее'));
        await t.pump();
        await t.pump();
        if (i == 0) {
          expect(r.tasks[0]['read'], '8 2/5');
          expect(r.tasks[0]['error'], false);
        }
      }
      expect(calls, 15);
      expect(f.history.single['errors'], 0);
      expect(f.history.single['accuracy'], 100);
      expect(f.draft, isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
}
