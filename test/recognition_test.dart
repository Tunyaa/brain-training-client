import 'dart:convert';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/hundred/generator.dart';
import 'package:brain_training/ink_reader.dart';
import 'package:brain_training/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'training_test.dart' show Memory;

Attempt sample(int count) {
  final a = Attempt(
    Level.one, DateTime.now(), false,
    List.generate(100, (i) => (number: i + 1, expression: (text: '7 − 7', answer: 0))),
    mode: AnswerMode.recognition,
  );
  for (int i = 0; i < count; i++) {
    a.draft.add([12, 300, 540, 123]);
    a.submitInk();
  }
  return a;
}

void main() {
  test('Out-of-order readings, unresolved draft and correction pass', () {
    var a = sample(100);
    a.receive(0, 98, 'Не распознано');
    a.receive(0, 10, '12');
    expect(a.confirmReview(), isFalse);
    a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
    for (var i = 99; i >= 0; i--) {
      a.receive(0, i, '0');
    }
    expect(a.reviewRows, [10, 98]);
    a.toggleMark(99);
    a = Attempt.restore(jsonDecode(jsonEncode(a.toJson())));
    expect(a.marks, {11});
    expect(a.confirmReview(), isTrue);
    expect(a.current.number, 11);
    a.draft.add([10, 23]);
    a.submitInk();
    expect(a.receive(0, 0, '9'), isFalse);
    a.receive(100, 0, '0');
    expect(a.reviewRows, isEmpty);
    expect(a.confirmReview(), isTrue);
    expect(a.errors, 1);
    expect(a.firstErrors, 1);
    expect(a.readings, isEmpty);
    expect(a.drawings, isEmpty);
  });

  for (final correct in [true, false]) {
    testWidgets('Last number, background check, accepted = $correct', (t) async {
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(InkReader.channel, (call) async {
        expect(call.method, 'read');
        return correct ? '0' : null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(InkReader.channel,null));
      final a = sample(99);
      for (int i = 0; i < 99; i++) {
        a.receive(0, i, '0');
      }
      final memory = Memory();
      await t.pumpWidget(Training(memory,a.level,a,[],mode: a.mode));
      await t.scrollUntilVisible(find.text('Продолжить'), 80);
      await t.tap(find.text('Продолжить'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1500));
      await t.drag(find.byKey(const ValueKey('writing-pad')),const Offset(24,18));
      await t.pump();
      await t.tap(find.text('Далее'));
      await t.pumpAndSettle();
      if (!correct) {
        expect(find.text('Прочитано: Не распознано'),findsOneWidget);
        expect(find.byKey(const ValueKey('review-1')),findsNothing);
        await t.tap(find.byKey(const ValueKey('review-100')));
        await t.pump();
        await t.tap(find.text('Подтвердить проверку'));
        await t.pumpAndSettle();
      }
      expect(memory.saved!['accuracy'],100);
      expect(memory.saved!['errors'],0);
      expect(memory.saved!.containsKey('readings'),isFalse);
    });
  }
}
