part of 'attempt.dart';

/// Page geometry is fixed for the lifetime of an attempt, including review.
class PaperLayout {
  const PaperLayout(this.display, this.capacity, this.columns);
  final DisplayMode display;
  final int capacity;
  final int columns;

  static PaperLayout choose(DisplayMode display, int count, int maxColumns) =>
      PaperLayout(
        display,
        display == DisplayMode.single ? 1 : count,
        display == DisplayMode.table ? maxColumns.clamp(2, 10) : 1,
      );

  Json toJson() => {
    'display': display.name,
    'capacity': capacity,
    'columns': columns,
  };
  factory PaperLayout.restore(Json data) => PaperLayout(
    DisplayMode.values.byName(data['display']),
    data['capacity'],
    data['columns'],
  );
}

class Notebook {
  Notebook(this.original, this.corrections);
  final PaperLayout original;
  final PaperLayout corrections;
  double offset = 0;
  int page = 0;
  int round = 0;
  bool checking = false;
  PaperLayout get layout => round == 0 ? original : corrections;

  Json toJson() => {
    'original': original.toJson(),
    'corrections': corrections.toJson(),
    'offset': offset,
    'page': page,
    'round': round,
    'checking': checking,
  };

  factory Notebook.restore(Json data) =>
      Notebook(
          PaperLayout.restore(data['original']),
          PaperLayout.restore(data['corrections']),
        )
        ..offset = (data['offset'] ?? 0).toDouble()
        ..page = data['page']
        ..round = data['round']
        ..checking = data['checking'];
}

extension PaperFlow on Attempt {
  bool get onPaper => mode == AnswerMode.paper;
  int get paperPages =>
      (passLength + book!.layout.capacity - 1) ~/ book!.layout.capacity;
  bool get lastSheet => book!.page == paperPages - 1;
  int get sheetStart => book!.page * book!.layout.capacity;
  int get sheetEnd => min(sheetStart + book!.layout.capacity, passLength);
  String get sheetRange {
    final first = passTask(sheetStart).number;
    final last = passTask(sheetEnd - 1).number;
    return first == last ? '№ $first' : '№ $first–$last';
  }

  bool paperAction(String action) {
    if (!onPaper || done || book == null) return false;
    final b = book!;
    switch (action) {
      case 'forward':
        if (lastSheet) return false;
        b.page++;
      case 'previous':
        if (!b.checking || b.page == 0) return false;
        b.page--;
      case 'check':
        if (b.checking || !lastSheet) return false;
        b.checking = true;
        b.offset = 0;
        b.page = 0;
      case 'confirm':
        if (!b.checking || !lastSheet) return false;
        if (b.round == 0) firstErrors = marks.length;
        errors += marks.length;
        queue
          ..clear()
          ..addAll(_pass.where((i) => marks.contains(i + 1)));
        _pass = List.unmodifiable(queue);
        marks.clear();
        b.round++;
        b.offset = 0;
        b.page = 0;
        b.checking = false;
      default:
        final number = int.tryParse(action);
        if (!b.checking ||
            number == null ||
            !_pass.getRange(sheetStart, sheetEnd).contains(number - 1))
          return false;
        if (!marks.add(number)) marks.remove(number);
    }
    return true;
  }
}
