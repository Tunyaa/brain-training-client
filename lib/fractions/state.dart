import '../percentages.dart';
import 'dart:convert';
import 'dart:math';
import 'package:sqflite/sqflite.dart';
import '../hundred/attempt.dart';
import 'math.dart';

class FractionData {
  FractionData(this.db, this.kind);
  final Database db;
  final ExerciseKind kind;
  int get dailyCount => kind is Percent ? 10 : 15;
  int level = 1;
  late int count = dailyCount;
  AnswerMode mode = AnswerMode.keyboard;
  DisplayMode display = DisplayMode.single;
  Run? draft;
  final history = <Json>[];
  Future<void> load() async {
    for (final row in await db.query(
      'fraction_data',
      where: 'exercise=?',
      whereArgs: [kind.id],
      orderBy: 'slot DESC',
    )) {
      final Json j = jsonDecode(row['data'] as String);
      if (row['slot'] == 'settings') {
        level = j['level'];
        count = j['count'];
        mode = AnswerMode.values.byName(j['mode']);
        display = DisplayMode.values.byName(j['display']);
        if (j['draft'] != null) draft = Run.restore(kind, j['draft']);
      } else {
        history.add(j);
      }
    }
  }

  Future<void> save({Json? result}) async {
    final encoded = jsonEncode({
      'level': level,
      'count': count,
      'mode': mode.name,
      'display': display.name,
      'draft': result == null ? draft?.json : null,
    });
    await db.transaction((tx) async {
      Future<int> put(String slot, String data) => tx.insert('fraction_data', {
        'exercise': kind.id,
        'slot': slot,
        'data': data,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await put('settings', encoded);
      if (result != null) await put(result['start'], jsonEncode(result));
    });
    if (result != null) {
      draft = null;
      history.insert(0, result);
    }
  }

  Run begin(String? date) {
    if (date != null && draft?.date == date) return draft!;
    final r = Run(
      kind,
      level,
      date == null ? count : dailyCount,
      kind == Kind.compare ? AnswerMode.keyboard : mode,
      display,
      date,
    );
    if (date != null) draft = r;
    return r;
  }
}

Drawing drawing(List? data) => [
  for (final row in data ?? []) List<int>.from(row),
];

class Run {
  Run(
    this.kind,
    this.level,
    int count,
    this.mode,
    this.display,
    this.date, {
    Random? random,
  }) : start = DateTime.now().toIso8601String(),
       tasks = kind is Percent
           ? generatePercent(kind, level, count, random ?? Random())
           : generate(kind as Kind, level, count, random ?? Random()),
       ids = List.generate(count, (i) => i);
  final ExerciseKind kind;
  final int level;
  final AnswerMode mode;
  final DisplayMode display;
  final String? date;
  final String start;
  final List<Json> tasks;
  List<int> ids;
  int pos = 0, errors = 0, firstErrors = 0, round = 0, elapsed = 0;
  double offset = 0;
  String raw = '';
  Drawing ink = [];
  bool review = false;
  bool get auto => mode == AnswerMode.recognition;
  bool get written => auto || mode == AnswerMode.handwriting;
  bool get sheet => mode == AnswerMode.paper && display != DisplayMode.single;
  bool get ended => pos == ids.length;
  bool get waiting =>
      auto &&
      ids.any((i) => tasks[i]['ink'] != null && tasks[i]['read'] == null);
  int get id => ids[pos];
  Verdict verdict(int i, String raw) {
    final t = tasks[i];
    if (kind case final Percent k) {
      if (raw == '?') return Verdict.unknown;
      return solvePercent(
        k,
        level,
        t['a'],
        t['b'],
      )!.check(raw, signed: k == Percent.change);
    }
    return check(t['answer'], raw);
  }

  Verdict submit(String input) {
    final t = tasks[id];
    var v = Verdict.correct;
    if (written) {
      t['ink'] = ink;
      ink = [];
    } else if (mode != AnswerMode.paper) {
      v = verdict(id, input);
      if (v.retryWithoutError) return v;
      t['read'] = input;
      t['error'] = v == Verdict.wrong;
    }
    pos = sheet ? ids.length : pos + 1;
    raw = '';
    return v;
  }

  void recognize(int i, String text) {
    if (tasks[i]['read'] != null) return;
    text = kind is Percent
        ? normalizeDecimal(text).replaceAll('-', '−')
        : normalizeReading(text);
    final v = verdict(i, text);
    tasks[i].addAll({
      'read': text,
      'error': v == Verdict.wrong,
      'fix': v.retryWithoutError,
    });
  }

  bool needsReview(int i) =>
      !auto || verdict(i, tasks[i]['read']) != Verdict.correct;
  void toggle(int i) {
    final t = tasks[i];
    final key = auto && verdict(i, t['read']).retryWithoutError
        ? 'fix'
        : 'error';
    final selected = t['fix'] == true || t['error'] == true;
    t['error'] = false;
    t['fix'] = false;
    t[key] = !selected;
  }

  void settle({bool confirmed = false}) {
    if (!ended || waiting || ids.isEmpty) return;
    if (!confirmed &&
        (mode == AnswerMode.paper || written) &&
        ids.any(needsReview)) {
      review = true;
      offset = 0;
      return;
    }
    final next = <int>[];
    for (final i in ids) {
      final t = tasks[i];
      if (t['error'] == true) {
        errors++;
        if (round == 0) firstErrors++;
      }
      if (t['error'] == true || t['fix'] == true) next.add(i);
      for (final key in ['read', 'ink', 'error', 'fix']) {
        t.remove(key);
      }
    }
    ids = next;
    pos = 0;
    round++;
    review = false;
    offset = 0;
  }

  Json get result => {
    'start': start,
    'program': date,
    'free': date == null,
    'level': level,
    'count': tasks.length,
    'elapsed': elapsed,
    'total': elapsed,
    'errors': errors,
    'accuracy': (100 * (tasks.length - firstErrors) / tasks.length).round(),
    'mode': mode.name,
    'display': display.name,
  };
  Json get json => {
    ...result,
    'tasks': tasks,
    'ids': ids,
    'pos': pos,
    'round': round,
    'firstErrors': firstErrors,
    'raw': raw,
    'ink': ink,
    'review': review,
    'offset': offset,
  };
  Run.restore(this.kind, Json j)
    : level = j['level'],
      mode = AnswerMode.values.byName(j['mode']),
      display = DisplayMode.values.byName(j['display']),
      date = j['program'],
      start = j['start'],
      tasks = List<Json>.from(j['tasks']),
      ids = List<int>.from(j['ids']),
      pos = j['pos'],
      errors = j['errors'],
      firstErrors = j['firstErrors'],
      round = j['round'],
      elapsed = j['elapsed'],
      raw = j['raw'],
      ink = drawing(j['ink']),
      review = j['review'],
      offset = (j['offset'] as num).toDouble() {
    // Replace only unanswered legacy equality prompts. Keep completed positions and scores.
    if (kind == Kind.compare) {
      final pending = ids
          .skip(pos)
          .where((i) => tasks[i]['answer'] == '=')
          .toList();
      final replacements = generate(
        Kind.compare,
        level,
        pending.length,
        Random(),
      );
      for (int j = 0; j < pending.length; j++) {
        tasks[pending[j]] = replacements[j];
      }
    }
  }
}
