import 'dart:math';
import 'package:flutter/material.dart';
import 'exercises.dart';
import 'hundred/attempt.dart';
import 'program.dart';
import 'statistics.dart';

String formatDate(DateTime d) => day(d).split('-').reversed.join('.');
String timeLabel(Score s) =>
    '${s.legacyTime ? "Начало" : "Завершение"} · ${s.time.toIso8601String().substring(11, 16)}';
const colors = [
  Color(0xff345b1c),
  Color(0xff255a9c),
  Color(0xffa64c14),
  Color(0xff774593),
  Color(0xff007375),
];
const periods = {
  7: '7 дней',
  30: '30 дней',
  90: '90 дней',
  365: 'Год',
  0: 'Всё время',
};

class ProgressChart extends StatefulWidget {
  const ProgressChart(this.history, this.exercise, {this.selected, super.key});
  final History history;
  final String exercise;
  final Score? selected;
  @override
  State<ProgressChart> createState() => _ProgressChartState();
}

class _ProgressChartState extends State<ProgressChart> {
  History get h => widget.history;
  String get id => widget.exercise;
  late final initial = widget.selected ?? h.byExercise[id]?.lastOrNull;
  late int level = initial?.level ?? 1;
  late int count =
      initial?.count ??
      (id == digits
          ? 0
          : id == arithmetic
          ? 100
          : id.startsWith('fraction-')
          ? 15
          : 10);
  late int period =
      widget.selected != null && h.today.difference(initial!.date).inDays >= 30
      ? 0
      : 30;
  late String? selected = widget.selected?.id;
  int mode = 0;
  bool errors = false;
  Color color(int n) => mode == 1 ? colors[n - 1] : colors.first;

  Widget menu(Map<int, String> choices, int value, ValueChanged<int> update) =>
      DropdownButton<int>(
        value: value,
        isExpanded: true,
        items: [
          for (final e in choices.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) => setState(() {
          update(v!);
          selected = null;
        }),
      );

  @override
  Widget build(BuildContext context) {
    final points = h.points(id, count, mode == 0 ? level : null, period);
    final index = points.indexWhere((s) => s.id == selected);
    final volumes = <int>{
      ...id == arithmetic
          ? [25, 50, 100]
          : id.startsWith('fraction-')
          ? [5, 15, 30]
          : [5, 10, 20],
      count,
    };
    final levels = points.map((s) => s.level).toSet().toList()..sort();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          exercises[id]!.title,
          style: const TextStyle(fontSize: 16),
          maxLines: 2,
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  h.free ? 'Свободные' : 'Ежедневные',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Row(
                  children: [
                    Expanded(child: menu(periods, period, (n) => period = n)),
                    if (h.free && id != digits) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: menu(
                          {for (final n in volumes) n: '$n примеров'},
                          count,
                          (n) => count = n,
                        ),
                      ),
                    ],
                  ],
                ),
                menu(
                  {0: 'Один уровень', 1: 'Сравнение', 2: 'Вся история'},
                  mode,
                  (n) => mode = n,
                ),
                if (mode == 0)
                  menu(
                    {
                      for (int n = 1; n <= (id == arithmetic ? 5 : 3); n++)
                        n: 'Уровень $n',
                    },
                    level,
                    (n) => level = n,
                  ),
                if (id != digits)
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: false, label: Text('Время')),
                      ButtonSegment(value: true, label: Text('Ошибки')),
                    ],
                    selected: {errors},
                    onSelectionChanged: (v) =>
                        setState(() => errors = v.single),
                  ),
                const SizedBox(height: 16),
                if (points.isEmpty)
                  const SizedBox(
                    height: 220,
                    child: Center(
                      child: Text('Нет результатов за выбранный период'),
                    ),
                  )
                else ...[
                  Text(errors ? 'Безошибочные попытки' : 'Лучшее время'),
                  Wrap(
                    spacing: 16,
                    children: [
                      for (final n in levels)
                        Builder(
                          builder: (_) {
                            final rows = points.where((s) => s.level == n);
                            final value = errors
                                ? rows
                                      .where((s) => s.errors == 0)
                                      .length
                                      .toString()
                                : clock(rows.map((s) => s.elapsed).reduce(min));
                            return Text(
                              'Ур. $n · $value',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: color(n),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                  LayoutBuilder(
                    builder: (_, constraints) {
                      final painter = Trend(
                        points,
                        h.gold,
                        index,
                        mode,
                        errors,
                        constraints.maxWidth,
                      );
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (tap) => setState(
                          () => selected =
                              points[painter.nearest(tap.localPosition)].id,
                        ),
                        child: CustomPaint(
                          size: Size(constraints.maxWidth, 232),
                          painter: painter,
                        ),
                      );
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'Предыдущая попытка',
                        onPressed: index == 0
                            ? null
                            : () => setState(
                                () => selected =
                                    points[index < 0
                                            ? points.length - 1
                                            : index - 1]
                                        .id,
                              ),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Flexible(
                        child: Text(
                          index < 0
                              ? 'Выберите точку'
                              : '${index + 1} из ${points.length}',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Следующая попытка',
                        onPressed: index == points.length - 1
                            ? null
                            : () => setState(
                                () => selected = points[index + 1].id,
                              ),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
                  if (index >= 0) card(points[index]),
                  const Text(
                    'Золотая отметка — первый или новый рекорд. Пунктир — дни без результатов.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget card(Score s) => Card(
    key: ValueKey(s.id),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatDate(s.date),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            '${timeLabel(s)}${dateOnly(s.time) != s.date ? " · ${formatDate(s.time)}" : ""}',
          ),
          Text(s.settings),
          Text('Длительность · ${clock(s.elapsed)}'),
          Text('Ошибки · ${s.errors}'),
          if (s.raw['accuracy'] != null)
            Text('Точность первого прохода · ${s.raw["accuracy"]}%'),
          const Divider(),
          Text(h.impact(s)),
        ],
      ),
    ),
  );
}

class Trend extends CustomPainter {
  Trend(
    this.rows,
    this.gold,
    this.index,
    this.mode,
    this.errors,
    double width,
  ) {
    final values = rows.map((s) => errors ? s.errors : s.elapsed).toList();
    final step = errors ? 1 : 1000;
    low = values.reduce(min) ~/ step * step;
    high = max(low + step, (values.reduce(max) / step).ceil() * step);
    final dates = rows.map((s) => s.date.millisecondsSinceEpoch).toList();
    final start = dates.reduce(min);
    final span = dates.reduce(max) - start;
    // Reserve a little horizontal space for repeated attempts on one day.
    for (int i = 0; i < rows.length; i++) {
      final fraction = rows.length == 1
          ? 0.5
          : span == 0
          ? i / (rows.length - 1)
          : .9 * (dates[i] - start) / span + .1 * i / (rows.length - 1);
      positions.add(
        Offset(
          56 + (width - 74) * fraction,
          190 - 152 * (values[i] - low) / (high - low),
        ),
      );
    }
  }
  final List<Score> rows;
  final Set<String> gold;
  final int index, mode;
  final bool errors;
  late final int low, high;
  final positions = <Offset>[];
  int nearest(Offset tap) {
    int best = 0;
    for (int i = 1; i < positions.length; i++) {
      if ((positions[i] - tap).distanceSquared <
          (positions[best] - tap).distanceSquared)
        best = i;
    }
    return best;
  }

  @override
  void paint(Canvas canvas, Size size) {
    void label(String text, double x, double y) {
      final p = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(fontSize: 11, color: Color(0xff414a3b)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(
        canvas,
        Offset(x.clamp(0, max(0, size.width - p.width)).toDouble(), y),
      );
      p.dispose();
    }

    final pen = Paint();
    for (final n in {low, ((low + high) ~/ 2), high}) {
      if (!errors && n % 1000 != 0) continue;
      final y = 190 - 152 * (n - low) / (high - low);
      canvas.drawLine(
        Offset(50, y),
        Offset(size.width, y),
        pen..color = Colors.black12,
      );
      label(errors ? '$n' : clock(n), 0, y - 7);
    }
    label(formatDate(rows.first.date), 42, 205);
    if (rows.last.date != rows.first.date)
      label(formatDate(rows.last.date), size.width - 62, 205);
    final previous = <int, int>{};
    for (int i = 0; i < rows.length; i++) {
      final s = rows[i], p = positions[i];
      final key = mode == 1 ? s.level - 1 : 0;
      pen
        ..color = colors[key]
        ..strokeWidth = 1.8;
      final j = previous[key];
      if (j != null) {
        final a = positions[j];
        if (s.date.difference(rows[j].date).inDays.abs() > 1) {
          final len = (p - a).distance;
          for (double x = 0; x < len; x += 7) {
            canvas.drawLine(
              Offset.lerp(a, p, x / len)!,
              Offset.lerp(a, p, min(1, (x + 4) / len))!,
              pen,
            );
          }
        } else {
          canvas.drawLine(a, p, pen);
        }
      }
      previous[key] = i;
    }
    for (int i = 0; i < rows.length; i++) {
      final s = rows[i], p = positions[i];
      if (mode == 2 && (i == 0 || rows[i - 1].level != s.level))
        label('У${s.level}', p.dx - 6, p.dy - 24);
      final radius = rows.length > 70 ? 2.3 : 4.0;
      if (gold.contains(s.id))
        canvas.drawCircle(p, radius + 2, pen..color = const Color(0xffe6ad23));
      canvas.drawCircle(
        p,
        radius,
        pen..color = colors[mode == 1 ? s.level - 1 : 0],
      );
    }
    if (index >= 0)
      canvas.drawCircle(
        positions[index],
        9,
        pen
          ..color = Colors.black87
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(Trend oldDelegate) => true;
}
