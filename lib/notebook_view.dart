part of 'views.dart';

const _sheetPadding = EdgeInsets.fromLTRB(12, 4, 12, 12);

class PaperMetrics {
  const PaperMetrics(this.width, this.height);
  final double width, height;

  static PaperMetrics measure(BuildContext context, Attempt a) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    double width = 0, height = 0;
    for (final t in a.tasks) {
      painter.text = TextSpan(style: type(17), text: paperText(t, true, a));
      painter.layout();
      if (painter.width > width) width = painter.width;
      if (painter.height > height) height = painter.height;
    }
    painter.dispose();
    // Reserve room for the original number and the review mark on both screens.
    return PaperMetrics(
      width.ceilToDouble() + 68,
      (height + 16).clamp(44, double.infinity).toDouble(),
    );
  }

  Notebook prepare(Size size, DisplayMode display, int length) {
    final available = size.width - _sheetPadding.horizontal;
    PaperLayout choose(DisplayMode mode) =>
        PaperLayout.choose(mode, length, (available / width).floor());
    return Notebook(choose(display), choose(DisplayMode.table));
  }
}

String paperText(Task t, bool reveal, [Attempt? attempt]) {
  if (attempt?.prices != null)
    return '${t.expression.text}\n1 кг = ${reveal ? attempt!.solution(t) : "? ₽"}';
  final answer = reveal
      ? t.expression.answer.toString().replaceFirst('-', '−')
      : '';
  return '${t.expression.text} = $answer';
}

class NotebookView extends StatelessWidget {
  const NotebookView(this.a, this.input, this.pause, this.metrics, {super.key});
  final Attempt a;
  final ValueChanged<String> input;
  final VoidCallback pause;
  final PaperMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final book = a.book!;
    final check = book.checking;
    final last = a.lastSheet;
    final action = !last
        ? 'forward'
        : check
        ? 'confirm'
        : 'check';
    final label = !last
        ? 'Далее'
        : check
        ? 'Подтвердить проверку'
        : book.layout.display == DisplayMode.single
        ? 'Далее'
        : 'Готово';
    final stage = check
        ? 'Самопроверка'
        : book.round == 0
        ? 'Тетрадь'
        : 'Исправления';
    final pageKey = ValueKey((book.round, check, book.page));
    return Padding(
      padding: _sheetPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 56,
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(stage, style: type(21)),
                  ),
                ),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: FittedBox(
                        child: Text(clock(a.total), style: type(22)),
                      ),
                    ),
                    Flexible(
                      child: FittedBox(
                        child: Text(
                          'Ошибки: ${a.errors}',
                          style: type(13, muted),
                        ),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  onPressed: pause,
                  tooltip: 'Пауза',
                  enableFeedback: false,
                  icon: const Icon(Icons.pause_rounded, color: pine),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 34,
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      check
                          ? 'Нажимайте на ошибки · Отмечено: ${a.marks.length}'
                          : a.correcting
                          ? 'Решите повторно · ${a.passLength}'
                          : '${a.sheetRange} · Решайте на бумаге',
                      style: type(16, muted),
                    ),
                  ),
                ),
                if (a.paperPages > 1)
                  Text('${book.page + 1} / ${a.paperPages}', style: type(15)),
              ],
            ),
          ),
          if (book.layout.display != DisplayMode.single && a.paperPages == 1)
            Expanded(
              child: _ScrollSheet(
                key: pageKey,
                book: book,
                children: [
                  sheet(book),
                  const SizedBox(height: 12),
                  button(label, () => input(action)),
                ],
              ),
            )
          else ...[
            Expanded(
              child: KeyedSubtree(
                key: pageKey,
                child: SingleChildScrollView(child: sheet(book)),
              ),
            ),
            SizedBox(
              height: 60,
              child: Row(
                children: [
                  if (check && book.page > 0)
                    IconButton(
                      tooltip: 'Предыдущая страница',
                      enableFeedback: false,
                      onPressed: () => input('previous'),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                  Expanded(
                    child: KeyedSubtree(
                      key: pageKey,
                      child: button(label, () => input(action)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget sheet(Notebook b) {
    final layout = b.layout;
    if (layout.display == DisplayMode.single) {
      return Center(
        child: SizedBox(
          width: double.infinity,
          height: 180,
          child: cell(a.sheetStart, b.checking, single: true),
        ),
      );
    }
    return LayoutBuilder(
      builder: (_, box) {
        final columnWidth = box.maxWidth / layout.columns;
        final wrap = columnWidth < metrics.width;
        final rowHeight = a.prices != null
            ? 84.0
            : wrap
            ? metrics.height * 1.6
            : metrics.height;
        return Wrap(
          children: [
            for (int i = a.sheetStart; i < a.sheetEnd; i++)
              SizedBox(
                width: columnWidth,
                height: rowHeight,
                child: cell(i, b.checking, wrap: wrap),
              ),
          ],
        );
      },
    );
  }

  Widget cell(int i, bool check, {bool single = false, bool wrap = false}) {
    if (i >= a.sheetEnd) return const SizedBox.shrink();
    final task = a.passTask(i);
    final marked = check && a.marks.contains(task.number);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: Semantics(
        selected: check ? marked : null,
        child: Material(
          color: marked ? const Color(0xffffdfda) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: ValueKey('paper-${task.number}'),
            onTap: check ? () => input(task.number.toString()) : null,
            enableFeedback: false,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: wrap
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              task.expression.text,
                              style: type(17, marked ? red : ink),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Row(
                            children: [
                              Text('№${task.number}', style: type(12, muted)),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    a.prices != null
                                        ? (check
                                              ? a
                                                    .solution(task)
                                                    .replaceFirst(' · ', '\n')
                                              : '1 кг = ? ₽')
                                        : check
                                        ? '= ${a.solution(task)}'.replaceAll(
                                            '-',
                                            '−',
                                          )
                                        : '=',
                                    style: type(17, marked ? red : ink),
                                  ),
                                ),
                              ),
                              if (check)
                                Icon(
                                  marked
                                      ? Icons.cancel_rounded
                                      : Icons.circle_outlined,
                                  size: 16,
                                  color: marked ? red : muted,
                                ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        SizedBox(
                          width: 32,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              '№${task.number}',
                              style: type(12, muted),
                            ),
                          ),
                        ),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: single
                                ? Alignment.center
                                : Alignment.centerLeft,
                            child: Text(
                              paperText(task, check, a),
                              style: type(single ? 36 : 17, marked ? red : ink),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 20,
                          child: check
                              ? Icon(
                                  marked
                                      ? Icons.cancel_rounded
                                      : Icons.circle_outlined,
                                  size: 18,
                                  color: marked ? red : muted,
                                )
                              : null,
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScrollSheet extends StatefulWidget {
  const _ScrollSheet({super.key, required this.book, required this.children});
  final Notebook book;
  final List<Widget> children;
  @override
  State<_ScrollSheet> createState() => _ScrollSheetState();
}

class _ScrollSheetState extends State<_ScrollSheet> {
  late final controller = ScrollController(
    initialScrollOffset: widget.book.offset,
    keepScrollOffset: false,
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          widget.book.offset = n.metrics.pixels.clamp(
            0.0,
            n.metrics.maxScrollExtent,
          );
          return false;
        },
        child: Scrollbar(
          controller: controller,
          child: SingleChildScrollView(
            controller: controller,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.children,
            ),
          ),
        ),
      );
}
