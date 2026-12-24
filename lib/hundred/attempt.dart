import 'generator.dart';

typedef Json = Map<String, dynamic>;

String day(DateTime date) => date.toIso8601String().substring(0, 10);

String clock(int milliseconds) {
  final seconds = milliseconds ~/ 1000;
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
}

class Attempt {
  Attempt(this.level, this.started, this.practice, this.tasks)
    : queue = List.generate(100, (i) => i);

  final Level level;
  final DateTime started;
  final bool practice;
  final List<Task> tasks;
  final List<int> queue;
  final List<int> answers = [];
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
    input = '';
    return correct;
  }

  Json toJson() => {
    'level': level.index,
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
    );
    for (final value in data['answers']) {
      a.input = value.toString();
      a.confirm();
    }
    a.elapsed = data['elapsed'];
    a.input = data['input'];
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
