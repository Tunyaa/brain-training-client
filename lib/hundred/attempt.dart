import 'dart:math';
import 'generator.dart';
import '../price_per_kg.dart';
import '../shopping.dart';

part 'notebook.dart';

enum DisplayMode {
  single('По одному'),
  list('Списком'),
  table('Таблицей');

  const DisplayMode(this.label);
  final String label;
}

enum AnswerMode {
  keyboard('Цифровая клавиатура'),
  choice('Выбор из трёх'),
  paper('Бумажная тетрадь'),
  handwriting('Рукописный ввод'),
  recognition('Почерк · автопроверка');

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
// Each stroke contains alternating normalized x/y coordinates in thousandths.
typedef Drawing = List<List<int>>;

Drawing _readInk(List data) => [
  for (final stroke in data) List<int>.from(stroke),
];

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
    this.prices,
  }) : _pass = List.generate(tasks.length, (i) => i, growable: false),
       queue = List.generate(tasks.length, (i) => i);

  factory Attempt.kilograms(
    Level level,
    DateTime start,
    bool practice,
    int count,
    AnswerMode mode, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final prices = List.generate(
      practice ? count : 10,
      (_) => UnitPrice(randomOffer(level.index + 1, rng), level.index + 1),
    );
    return Attempt(
      level,
      start,
      practice,
      List.generate(
        prices.length,
        (i) => (
          number: i + 1,
          expression: (text: prices[i].prompt, answer: prices[i].rounded(1)),
        ),
      ),
      mode: mode,
      prices: prices,
    );
  }
  final List<UnitPrice>? prices;
  UnitPrice? price(Task t) => prices?[t.number - 1];
  bool accepts(Task t, int? value) =>
      price(t)?.accepts(value) ?? (value == t.expression.answer);
  String solution(Task t) =>
      price(t)?.solution ?? t.expression.answer.toString();
  final Level level;
  final AnswerMode mode;
  Notebook? book;
  List<int>? _options;
  List<int> get options {
    if (mode != AnswerMode.choice || done) return const [];
    return _options ??=
        price(current)?.choices(Random()) ??
        alternatives(level, current.expression.answer, Random());
  }

  final DateTime started;
  final bool practice;
  final List<Task> tasks;
  final List<int> queue;
  final List<int> answers = [];
  // Rebuilt by confirm() when replaying a draft. The queue also contains
  // retries for the next pass, so it cannot determine stable cell positions.
  List<int> _pass;
  int _passStart = 0;
  bool get automatic => mode == AnswerMode.recognition;
  bool get handwritten => mode == AnswerMode.handwriting || automatic;

  // Per-pass results keyed by position. Separate from editable review marks.
  final Map<int, String> readings = {};
  final Set<int> inFlight = {};
  bool get waiting => automatic && readings.length < passPosition;
  List<int> get reviewRows => [
    for (var i = 0; i < passLength; i++)
      if (!automatic || !accepts(passTask(i), int.tryParse(readings[i] ?? '')))
        i,
  ];

  bool receive(int offset, int i, String value) {
    if (!automatic ||
        done ||
        offset != _passStart ||
        i < 0 ||
        i >= passPosition ||
        readings.containsKey(i))
      return false;
    readings[i] = value;
    inFlight.remove(i);
    final task = passTask(i);
    if (!accepts(task, int.tryParse(value))) marks.add(task.number);
    return true;
  }

  final List<Drawing> drawings = [];
  Drawing draft = [];
  final Set<int> marks = {};
  int reviewPage = 0;
  static const pageSize = 5;
  bool get reviewing => onPaper
      ? book?.checking == true
      : handwritten && !done && passPosition == passLength;
  int get reviewPages => onPaper
      ? paperPages
      : waiting
      ? 1
      : max(1, (reviewRows.length + pageSize - 1) ~/ pageSize);
  int get submitted => handwritten ? drawings.length : answers.length;
  int get passPosition => submitted - _passStart;
  int get passLength => _pass.length;
  Task passTask(int position) => tasks[_pass[position]];
  int? passAnswer(int position) => !handwritten && position < passPosition
      ? answers[_passStart + position]
      : null;
  int errors = 0;
  int firstErrors = 0;
  int elapsed = 0;
  String input = '';

  bool get done => queue.isEmpty;
  bool get correcting => onPaper
      ? (book?.round ?? 0) > 0
      : handwritten
      ? _passStart >= tasks.length
      : answers.length >= tasks.length;
  Task get current => onPaper
      ? passTask(sheetStart)
      : handwritten
      ? passTask(reviewing ? passLength - 1 : passPosition)
      : tasks[queue.first];
  int get total => elapsed;

  bool submitInk() {
    if (!handwritten || done || reviewing || draft.isEmpty) return false;
    drawings.add(draft);
    draft = [];
    return true;
  }

  Drawing drawingAt(int position) => drawings[_passStart + position];

  void toggleMark(int number) {
    if (!reviewing || !_pass.contains(number - 1)) return;
    if (!marks.add(number)) marks.remove(number);
  }

  bool confirmReview() {
    if (!reviewing || waiting || reviewPage != reviewPages - 1) return false;
    if (!correcting) firstErrors = marks.length;
    errors += marks.length;
    queue
      ..clear()
      ..addAll(_pass.where((i) => marks.contains(i + 1)));
    _pass = List.unmodifiable(queue);
    _passStart = submitted;
    reviewPage = 0;
    marks.clear();
    readings.clear();
    inFlight.clear();
    if (done) {
      drawings.clear();
      _passStart = 0;
    }
    return true;
  }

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
    if (handwritten || onPaper) return null;
    final value = int.tryParse(input);
    if (value == null || done) return null;
    final correct = accepts(current, value);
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
    if (onPaper) ...{
      'book': book!.toJson(),
      'pass': _pass,
      'marks': marks.toList(),
      'errors': errors,
      'firstErrors': firstErrors,
    },
    if (handwritten) ...{
      'drawings': drawings,
      if (automatic)
        'readings': {
          for (final e in readings.entries) e.key.toString(): e.value,
        },
      'draft': draft,
      'pass': _pass,
      'passStart': _passStart,
      'page': reviewPage,
      'marks': marks.toList(),
      'errors': errors,
      'firstErrors': firstErrors,
    },
    if (mode == AnswerMode.choice) 'options': options,
    'start': started.toIso8601String(),
    'practice': practice,
    if (prices != null) 'offers': [for (final p in prices!) p.offer.toJson()],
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
        rows.length,
        (i) => (
          number: i + 1,
          expression: (text: rows[i][0] as String, answer: rows[i][1] as int),
        ),
      ),
      prices: data['offers'] == null
          ? null
          : [
              for (final row in data['offers'])
                UnitPrice(Offer(row[0], row[1]), (data['level'] as int) + 1),
            ],
      mode: AnswerMode.values.byName(data['mode'] ?? 'keyboard'),
    );
    if (a.onPaper) {
      a.book = Notebook.restore(data['book']);
      a._pass = List<int>.from(data['pass']);
      a.queue
        ..clear()
        ..addAll(a._pass);
      a.marks.addAll(List<int>.from(data['marks']));
      a.errors = data['errors'];
      a.firstErrors = data['firstErrors'];
    }
    if (a.handwritten) {
      a.drawings.addAll([for (final ink in data['drawings']) _readInk(ink)]);
      a.draft = _readInk(data['draft']);
      a._pass = List<int>.from(data['pass']);
      a.queue
        ..clear()
        ..addAll(a._pass);
      a._passStart = data['passStart'];
      a.reviewPage = data['page'];
      if (a.automatic) {
        final map = Map<String, String>.from(data['readings'] ?? {});
        for (final entry in map.entries) {
          a.readings[int.parse(entry.key)] = entry.value;
        }
      }
      a.marks.addAll(List<int>.from(data['marks']));
      a.errors = data['errors'];
      a.firstErrors = data['firstErrors'];
    }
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
      if (prices != null) 'kg': true,
      'end': end.toIso8601String(),
      'practice': practice,
      'level': level.index,
      'elapsed': elapsed,
      'total': total,
      'errors': errors,
      'count': tasks.length,
      'accuracy': ((tasks.length - firstErrors) * 100) ~/ tasks.length,
      'previous': previous,
    };
  }
}

int? recordFor(Iterable<Json> history, Level level, [int count = 100]) {
  int? best;
  for (final row in history) {
    if ((row['count'] ?? 100) == count &&
        row['level'] == level.index &&
        row['errors'] == 0 &&
        !row['practice'] &&
        (best == null || row['total'] < best)) {
      best = row['total'];
    }
  }
  return best;
}
