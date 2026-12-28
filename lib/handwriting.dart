part of 'views.dart';

class WritingPad extends StatefulWidget {
  const WritingPad(Attempt this.a, this.input, {super.key}) : drawing = null;
  const WritingPad.fraction(Drawing this.drawing, this.input, {super.key})
    : a = null;
  final Attempt? a;
  final Drawing? drawing;
  final ValueChanged<String> input;
  @override
  State<WritingPad> createState() => _WritingPadState();
}

class _WritingPadState extends State<WritingPad> {
  int? pointer;
  Drawing get strokes => widget.drawing ?? widget.a!.draft;

  void point(PointerEvent e, Size size) {
    if (e.pointer != pointer) return;
    final p = e.localPosition;
    int scale(double value, double extent) =>
        (value / extent * 1000).round().clamp(0, 1000).toInt();
    final x = scale(p.dx, size.width);
    // Use a common scale for both axes so the recognizer sees the original proportions.
    final y = (p.dy.clamp(0, size.height) * 2700 / size.width).round();
    final stroke = strokes.last;
    if (stroke.isNotEmpty && stroke[stroke.length - 2] == x && stroke.last == y)
      return;
    setState(() => stroke.addAll([x, y]));
  }

  void end(PointerEvent e) {
    if (pointer != e.pointer) return;
    setState(() => pointer = null);
    widget.input('save');
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Center(
          child: SizedBox.expand(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: pine, width: 1.5),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: LayoutBuilder(
                  builder: (_, box) => Listener(
                    key: const ValueKey('writing-pad'),
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (e) {
                      if (pointer != null) return;
                      pointer = e.pointer;
                      strokes.add([]);
                      point(e, box.biggest);
                    },
                    onPointerMove: (e) => point(e, box.biggest),
                    onPointerUp: end,
                    onPointerCancel: end,
                    child: RepaintBoundary(
                      child: CustomPaint(painter: StrokePainter(strokes)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      small,
      Row(
        children: [
          Expanded(
            child: button(
              'Очистить',
              strokes.isEmpty || pointer != null
                  ? null
                  : () {
                      setState(strokes.clear);
                      widget.input('save');
                    },
              light: true,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: button(
              'Далее',
              strokes.isEmpty || pointer != null
                  ? null
                  : () => widget.input('next'),
            ),
          ),
        ],
      ),
    ],
  );
}

class WrittenAnswer extends StatelessWidget {
  const WrittenAnswer(this.drawing, {super.key});
  final Drawing drawing;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Рукописный ответ',
    child: SizedBox(
      width: 70,
      height: 32,
      child: CustomPaint(painter: StrokePainter(drawing, fitInk: true)),
    ),
  );
}

class StrokePainter extends CustomPainter {
  StrokePainter(this.ink, {this.fitInk = false});
  final Drawing ink;
  final bool fitInk;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Fit only the saved ink. Keep live input in the pad's coordinate space.
    Offset map(double x, double y) => Offset(
      x * (fitInk ? 2.7 : size.width / 1000),
      y * (fitInk ? 1 : size.width / 2700),
    );
    var center = Offset.zero;
    var scale = 1.0;
    if (fitInk) {
      Rect? bounds;
      for (final stroke in ink) {
        for (var i = 0; i + 1 < stroke.length; i += 2) {
          final p = map(stroke[i].toDouble(), stroke[i + 1].toDouble());
          final dot = Rect.fromCircle(center: p, radius: 1);
          bounds = bounds?.expandToInclude(dot) ?? dot;
        }
      }
      if (bounds == null) return;
      center = bounds.center;
      final sx = (size.width - 4) / bounds.width;
      final sy = (size.height - 4) / bounds.height;
      scale = (sx < sy ? sx : sy).clamp(0, .13).toDouble();
    }
    final brush = Paint()
      ..color = pine
      ..strokeWidth = (size.height * .026).clamp(1.6, 4.0).toDouble()
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final s in ink) {
      if (s.length < 2) continue;
      Offset at(int i) {
        final p = map(s[i].toDouble(), s[i + 1].toDouble());
        return fitInk ? (p - center) * scale + size.center(Offset.zero) : p;
      }

      final start = at(0);
      if (s.length == 2) {
        canvas.drawCircle(start, brush.strokeWidth / 2, Paint()..color = pine);
        continue;
      }
      final path = Path()..moveTo(start.dx, start.dy);
      for (var i = 2; i < s.length; i += 2) {
        final next = at(i);
        path.lineTo(next.dx, next.dy);
      }
      canvas.drawPath(path, brush);
    }
  }

  @override
  bool shouldRepaint(StrokePainter oldDelegate) =>
      !fitInk || !oldDelegate.fitInk || !identical(ink, oldDelegate.ink);
}

class Review extends StatelessWidget {
  const Review(this.a, this.input, this.pause, {super.key});
  final Attempt a;
  final ValueChanged<String> input;
  final VoidCallback pause;

  @override
  Widget build(BuildContext context) {
    if (a.waiting || (a.automatic && a.reviewRows.isEmpty)) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(clock(a.total), style: type(22)),
            gap,
            Text('Проверяем записи…', style: type(19)),
            small,
            Text('${a.readings.length} из ${a.passLength}', style: type(15)),
            gap,
            button('Пауза', pause, light: true),
          ],
        ),
      );
    }
    final rows = a.reviewRows;
    final page = a.reviewPage;
    final start = page * Attempt.pageSize;
    final last = page + 1 == a.reviewPages;
    void changePage(int delta) {
      a.reviewPage += delta;
      input('save');
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    a.automatic ? 'Разбор ответов' : 'Самопроверка',
                    style: type(22),
                  ),
                ),
              ),
              Column(
                children: [
                  Text(clock(a.total), style: type(20)),
                  Text('Ошибки: ${a.errors}', style: type(13, muted)),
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
          Text(
            a.automatic
                ? 'Если написано верно, нажмите на запись, чтобы снять ошибку.'
                : 'Нажмите на неверные ответы',
            style: type(15, muted, FontWeight.w400),
          ),
          small,
          Expanded(
            child: ListView(
              key: ValueKey(page),
              children: [
                for (
                  int i = start;
                  i < start + Attempt.pageSize && i < rows.length;
                  i++
                )
                  entry(rows[i]),
              ],
            ),
          ),
          line('Отмечено: ${a.marks.length}', '${page + 1} / ${a.reviewPages}'),
          Row(
            children: [
              if (page > 0) ...[
                IconButton(
                  tooltip: 'Предыдущая страница',
                  enableFeedback: false,
                  onPressed: () => changePage(-1),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: button(
                  last ? 'Подтвердить проверку' : 'Далее',
                  last ? () => input('confirm') : () => changePage(1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget entry(int i) {
    final task = a.passTask(i);
    final marked = a.marks.contains(task.number);
    final expression = task.expression;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        selected: marked,
        button: true,
        child: Material(
          color: marked ? const Color(0xffffdfda) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: ValueKey('review-${task.number}'),
            enableFeedback: false,
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              a.toggleMark(task.number);
              input('save');
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        '№ ${task.number}',
                        style: type(14, marked ? red : muted),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            a.prices != null
                                ? '${expression.text}\n${a.solution(task)}'
                                : '${expression.text} = ${a.solution(task)}'
                                      .replaceAll('-', '−'),
                            style: type(18),
                          ),
                        ),
                      ),
                      Icon(
                        marked ? Icons.cancel_rounded : Icons.circle_outlined,
                        color: marked ? red : muted,
                        size: 20,
                      ),
                    ],
                  ),
                  if (a.automatic)
                    Text(
                      'Прочитано: ${a.readings[i]}',
                      style: type(15, marked ? red : muted),
                    ),
                  Center(
                    child: SizedBox(
                      width: 135,
                      height: 50,
                      child: CustomPaint(
                        painter: StrokePainter(a.drawingAt(i), fitInk: true),
                      ),
                    ),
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

class ModelSetup extends StatefulWidget {
  const ModelSetup({super.key});
  @override
  State<ModelSetup> createState() => _ModelSetupState();
}

class _ModelSetupState extends State<ModelSetup> {
  bool loading = true;
  bool downloading = false;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    prepare(false);
  }

  Future<void> prepare(bool download) async {
    if (download) {
      setState(() {
        loading = true;
        downloading = true;
      });
    }
    final ok = await InkReader.prepare(download: download);
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        loading = false;
        failed = download;
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Проверка почерка'),
    content: Text(
      loading
          ? downloading
                ? 'Загружаем модель…'
                : 'Проверяем модель…'
          : failed
          ? 'Не удалось загрузить модель. Проверьте сеть или выберите «Рукописный ввод» для самопроверки.'
          : 'Один раз загрузите модель через интернет. Затем можно тренироваться без сети.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Отмена'),
      ),
      if (!loading)
        FilledButton(
          onPressed: () => prepare(true),
          child: Text(failed ? 'Повторить' : 'Загрузить модель'),
        ),
    ],
  );
}
