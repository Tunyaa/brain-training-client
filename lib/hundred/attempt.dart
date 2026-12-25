import 'dart:math';
import 'generator.dart';

enum DisplayMode {
  single('По одному'),
  list('Списком'),
  table('Таблицей');

  const DisplayMode(this.label);
  final String label;
}

enum AnswerMode {
  keyboard('Цифровая клавиатура'),
  choice('Выбор из трёх');

  const AnswerMode(this.label);
  final String label;
}

List<int> alternatives(Level level, int answer, Random rng) {
  final (low, high) = switch (level) {
    Level.one => (0, 18),
    Level.two => (1, 29),
    Level.three => (0, 60),
    Level.four => (-729, 729),
    Level.five => (-20736, 20736),
  };
  final offsets = [
    1,
    2,
    3,
    4,
    if (answer.abs() >= 10) ...[5, 10],
    if (answer.abs() >= 100) ...[20, 100],
  ];
  final pool = <int>[
    for (final step in offsets)
      for (final n in [answer - step, answer + step])
        if (n >= low && n <= high) n,
  ]..shuffle(rng);
  return List.unmodifiable([answer, ...pool.take(2)]..shuffle(rng));
}

typedef Json = Map<String, dynamic>;

String day(DateTime date) => date.toIso8601String().substring(0, 10);

String clock(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
}

class Attempt {
  Attempt(
    this.level,
    this.started,
    this.practice,
    this.tasks, {
    this.mode = AnswerMode.keyboard,
  }) : queue = List.generate(100, (i) => i);

  final Level level;
  final AnswerMode mode;
  List<int>? _options;
  List<int> get options {
    if (mode != AnswerMode.choice || done) return const [];
    return _options ??= alternatives(
      level,
      current.expression.answer,
      Random(),
    );
  }

  final DateTime started;
  final bool practice;
  final List<Task> tasks;
  final List<int> queue;
  final List<int> answers = [];
  // Rebuilt by confirm() when replaying a draft. The queue also contains
  // retries for the next pass, so it cannot determine stable cell positions.
  List<int> _pass = List.generate(100, (i) => i, growable: false);
  int _passStart = 0;
  int get passPosition => answers.length - _passStart;
  int get passLength => _pass.length;
  Task passTask(int position) => tasks[_pass[position]];
  int? passAnswer(int position) =>
      position < passPosition ? answers[_passStart + position] : null;
  int errors = 0;
  int firstErrors = 0;
  int elapsed = 0;
  String input = '';

  bool get done => queue.isEmpty;
  bool get correcting => answers.length >= 100;
  Task get current => tasks[queue.first];
  int get total => elapsed + errors * 5000;
  bool resumable(DateTime now) => day(now) == day(started);

  void edit(String key) {
    if (key == '⌫') {
      if (input.isNotEmpty) input = input.substring(0, input.length - 1);
    } else if (key == '−') {
      input = input.startsWith('-') ? input.substring(1) : '-$input';
    } else if (RegExp(r'^[0-9]$').hasMatch(key) &&
        input.replaceFirst('-', '').length < 5) {
      input += key;
    }
  }

  bool? confirm() {
    final value = int.tryParse(input);
    if (value == null || done) return null;
    final correct = value == current.expression.answer;
    final index = queue.removeAt(0);
    if (!correct) {
      if (!correcting) firstErrors++;
      errors++;
      queue.add(index);
    }
    answers.add(value);
    if (passPosition == _pass.length) {
      _passStart = answers.length;
      _pass = List.unmodifiable(queue);
    }
    _options = null;
    input = '';
    return correct;
  }

  Json toJson() => {
    'level': level.index,
    'mode': mode.name,
    if (mode == AnswerMode.choice) 'options': options,
    'start': started.toIso8601String(),
    'practice': practice,
    'tasks': [
      for (final t in tasks) [t.expression.text, t.expression.answer],
    ],
    'answers': answers,
    'elapsed': elapsed,
    'input': input,
  };

  // Replaying the confirmed values rebuilds the exact queue, including repeats.
  factory Attempt.restore(Json data) {
    final rows = data['tasks'] as List;
    final a = Attempt(
      Level.values[data['level']],
      DateTime.parse(data['start']),
      data['practice'],
      List.generate(
        100,
        (i) => (
          number: i + 1,
          expression: (text: rows[i][0] as String, answer: rows[i][1] as int),
        ),
      ),
      mode: data['mode'] == 'choice' ? AnswerMode.choice : AnswerMode.keyboard,
    );
    for (final value in data['answers']) {
      a.input = value.toString();
      a.confirm();
    }
    a.elapsed = data['elapsed'];
    a.input = data['input'];
    if (data['options'] != null) {
      a._options = List<int>.unmodifiable(data['options']);
    }
    return a;
  }

  Json summary(DateTime end, int? previous) {
    if (!done) throw StateError('Сотня ещё не закончена');
    return {
      'start': started.toIso8601String(),
      'end': end.toIso8601String(),
      'practice': practice,
      'level': level.index,
      'elapsed': elapsed,
      'total': total,
      'errors': errors,
      'accuracy': 100 - firstErrors,
      'previous': previous,
    };
  }
}

int? recordFor(Iterable<Json> history, Level level) {
  int? best;
  for (final row in history) {
    if (row['level'] == level.index &&
        row['errors'] == 0 &&
        !row['practice'] &&
        (best == null || row['total'] < best)) {
      best = row['total'];
    }
  }
  return best;
}
