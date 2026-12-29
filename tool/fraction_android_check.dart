// Standalone emulator entry point. Never linked into the published client.
import 'package:brain_training/fractions/math.dart';
import 'package:brain_training/fractions/state.dart';
import 'package:brain_training/hundred/attempt.dart';
import 'package:brain_training/storage.dart';
import 'package:flutter/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  try {
    const path = 'fractions-smoke.db';
    final data = await LocalData.open(path: path);
    final f = data.fractions[Kind.product]!
      ..level = 2
      ..mode = AnswerMode.recognition;
    final run = f.begin(day(DateTime.now()));
    final target = compute(
      const Ratio(14, 15),
      '÷',
      const Ratio(1, 9),
    ).toString();
    if (target != '42/5' || mixedForm(target) != '8 2/5')
      throw StateError('Reference');
    run.tasks[0].addAll({
      'left': '14/15',
      'op': '÷',
      'right': '1/9',
      'answer': target,
    });
    for (int i = 0; i < run.tasks.length; i++) {
      run.ink = [
        [0, 0, 10, 10],
      ];
      run.submit('');
    }
    await f.save();
    final restored = FractionData(data.db, Kind.product);
    await restored.load();
    final r = restored.draft!;
    for (int i = r.tasks.length - 1; i >= 0; i--) {
      r.recognize(i, i == 0 ? '8 2/5' : r.tasks[i]['answer']);
    }
    if (r.tasks.first['read'] != '8 2/5') throw StateError('Reading changed');
    r.settle();
    if (r.review || r.ids.isNotEmpty || r.errors != 0)
      throw StateError('Incorrect grading');
    await restored.save(result: r.result);
    await data.db.close();
    final reopened = await LocalData.open(path: path);
    final result = reopened.fractions[Kind.product]!;
    if (result.history.single['errors'] != 0 ||
        result.history.single['accuracy'] != 100 ||
        result.draft != null ||
        result.level != 2 ||
        result.mode != AnswerMode.recognition)
      throw StateError('Persistence');
    await reopened.db.close();
    debugPrint('FRACTION_ANDROID_PASS 8 2/5 = 42/5, SQLite errors=0');
  } catch (e, stack) {
    debugPrint('FRACTION_ANDROID_FAIL $e $stack');
  }
}
