import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'ink_reader.dart';
import 'cipher.dart';

import 'hundred/attempt.dart';
import 'hundred/generator.dart';

part 'handwriting.dart';
part 'notebook_view.dart';

const pine = Color(0xff215846);
const ink = Color(0xff163d33);
const paper = Color(0xfff3f6ef);
const mint = Color(0xffdceadd);
const muted = Color(0xff536c61);
const red = Color(0xffa42f26);
const gap = SizedBox(height: 16);
const small = SizedBox(height: 8);
const shapes = [
  '4 + 8',
  '17 − 9',
  '14 + 9 − 3',
  '−5 + 3 × 4',
  '48 ÷ (10 − 4) + 7',
];

TextStyle type(
  double size, [
  Color color = ink,
  FontWeight weight = FontWeight.w600,
]) => TextStyle(
  fontFamilyFallback: const ['KataKey'],
  fontSize: size,
  color: color,
  fontWeight: weight,
  fontFeatures: const [FontFeature.tabularFigures()],
);

Widget button(
  String text,
  VoidCallback? tap, {
  bool light = false,
  String? label,
}) => FilledButton(
  onPressed: tap,
  style: FilledButton.styleFrom(
    enableFeedback: false,
    backgroundColor: light ? mint : pine,
    foregroundColor: light ? ink : Colors.white,
    minimumSize: const Size(0, 54),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    textStyle: type(17),
  ),
  child: Text(text, semanticsLabel: label),
);

Widget panel(List<Widget> children, {Color color = Colors.white}) => Container(
  padding: const EdgeInsets.all(20),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(26),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);

Widget line(String left, String right) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 7),
  child: Row(
    children: [
      Expanded(child: Text(left, style: type(15, muted, FontWeight.w400))),
      Text(right, style: type(16)),
    ],
  ),
);

Widget heading(String text, VoidCallback back) => Row(
  children: [
    IconButton(
      enableFeedback: false,
      onPressed: back,
      tooltip: 'Назад',
      icon: const Icon(Icons.arrow_back_rounded),
    ),
    Expanded(child: Text(text, style: type(23))),
  ],
);

const inset = EdgeInsets.fromLTRB(20, 20, 20, 24);

class Home extends StatelessWidget {
  final int count;
  const Home(
    this.count,
    this.level,
    this.mode,
    this.display,
    this.draft,
    this.finished,
    this.history,
    this.start,
    this.discard,
    this.settings,
    this.log, {
    this.search,
    this.openCoded,
    this.exit,
    this.free,
    this.coded = false,
    super.key,
  });
  final Level level;
  final DisplayMode display;
  final AnswerMode mode;
  final Attempt? draft;
  final bool finished;
  final List<Json> history;
  final VoidCallback start, discard, settings, log;
  final VoidCallback? search, openCoded, exit, free;
  final bool coded;

  @override
  Widget build(BuildContext context) {
    final a = draft;
    final compact = MediaQuery.sizeOf(context).height < 650;
    final active = a?.level ?? level;
    final best = recordFor(
      history,
      active,
      coded ? 30 : a?.tasks.length ?? count,
    );
    return ListView(
      padding: inset,
      children: [
        Row(
          children: [
            if (exit != null)
              IconButton(onPressed: exit, icon: const Icon(Icons.arrow_back))
            else
              const Icon(Icons.spa_rounded, color: pine, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                coded ? 'Зашифрованная арифметика' : 'MindKata',
                style: type(coded ? 18 : 22),
              ),
            ),
            IconButton(
              onPressed: log,
              tooltip: 'История',
              enableFeedback: false,
              icon: const Icon(Icons.history_rounded, color: pine),
            ),
          ],
        ),
        if (search != null) button('Поиск цифр', search, light: true),
        if (openCoded != null) ...[
          small,
          button('Зашифрованная арифметика', openCoded, light: true),
        ],
        SizedBox(height: compact ? 8 : 32),
        Text(
          a != null
              ? 'ПАУЗА'
              : finished
              ? 'СВОБОДНАЯ ТРЕНИРОВКА'
              : 'СЕГОДНЯ',
          style: type(13, muted),
        ),
        small,
        Text(
          '${a?.tasks.length ?? (coded && !finished ? 30 : count)} примеров',
          style: type(compact ? 28 : 36),
        ),
        gap,
        panel([
          Row(
            children: [
              Expanded(
                child: Text('Уровень ${active.index + 1}', style: type(20)),
              ),
              for (var i = 0; i < (coded ? 3 : 5); i++)
                Container(
                  width: 12,
                  height: 7,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    color: i <= active.index ? pine : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 8 : 24),
          if (a == null) ...[
            Text(switch (display) {
              DisplayMode.single => 'По одному примеру',
              DisplayMode.list => 'Список примеров',
              DisplayMode.table => 'Таблица примеров',
            }, style: type(17)),
            Text(mode.label, style: type(16, muted, FontWeight.w400)),
          ] else ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '${a.mode.label} · ${a.book?.layout.display.label ?? display.label}',
                style: type(15, muted),
              ),
            ),
            Text(
              a.onPaper
                  ? '${a.reviewing
                        ? "Сверка"
                        : a.correcting
                        ? "Повтор"
                        : "Лист"} ${a.book!.page + 1} / ${a.paperPages}'
                  : a.reviewing
                  ? a.waiting
                        ? 'Проверка записей'
                        : '${a.automatic ? "Разбор" : "Самопроверка"} · ${a.reviewPage + 1} / ${a.reviewPages}'
                  : '${a.correcting ? "Исправления" : "Пример"} № ${a.current.number}',
              style: type(20),
            ),
            line('Время', clock(a.total)),
          ],
          if (!compact || a == null) ...[
            gap,
            line('Личный рекорд', best == null ? '—' : clock(best)),
          ],
        ], color: mint),
        gap,
        if (a == null && coded) ...[
          if (!finished) ...[button('Ежедневная · 30', start), small],
          button('Свободная · $count', free, light: !finished),
        ] else if (a == null)
          button('Начать', start)
        else
          Row(
            children: [
              Expanded(child: button('Продолжить', start)),
              const SizedBox(width: 8),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: red,
                  enableFeedback: false,
                ),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialog) => AlertDialog(
                      title: const Text('Прервать упражнение?'),
                      content: const Text(
                        'Ответы и время этой попытки удалятся. '
                        'После настройки вы начнёте новую тренировку. '
                        'Завершённые тренировки сохранятся.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialog, false),
                          child: const Text('Отмена'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialog, true),
                          child: const Text('Сбросить попытку'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) discard();
                },
                child: const Text('Прервать'),
              ),
            ],
          ),
        small,
        if (!coded || a == null) button('Настроить', settings, light: true),
        gap,
        Text(
          finished && a == null
              ? 'Тренировка на сегодня выполнена. Повтор не меняет рекорд.'
              : 'В конце решите ошибочные примеры ещё раз.',
          style: type(15, muted, FontWeight.w400),
        ),
        gap,
        if (history.isNotEmpty) button('История результатов', log, light: true),
      ],
    );
  }
}

class Settings extends StatelessWidget {
  final int count;
  final ValueChanged<int> changeCount;
  const Settings(
    this.count,
    this.changeCount,
    this.level,
    this.mode,
    this.display,
    this.changeDisplay,
    this.changeMode,
    this.paused,
    this.select,
    this.back, {
    this.coded = false,
    super.key,
  });
  final AnswerMode mode;
  final ValueChanged<AnswerMode> changeMode;
  final DisplayMode display;
  final ValueChanged<DisplayMode> changeDisplay;
  final Level level;
  final bool paused, coded;
  final ValueChanged<Level> select;
  final VoidCallback back;
  @override
  Widget build(BuildContext context) => ListView(
    padding: inset,
    children: [
      heading('Настройки', back),
      gap,
      if (paused)
        Text(
          'Количество примеров, способ ответа и уровень изменятся со следующей тренировки.',
          style: type(16, muted),
        ),
      Text('Способ ответа', style: type(18)),
      for (final m in AnswerMode.values)
        if (m != AnswerMode.recognition ||
            (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)) ...[
          small,
          ListTile(
            enableFeedback: false,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            tileColor: mode == m ? mint : Colors.white,
            title: Text(m.label, style: type(16)),
            trailing: Icon(
              mode == m ? Icons.check_circle : Icons.circle_outlined,
              color: pine,
            ),
            onTap: () async {
              if (m == AnswerMode.recognition) {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => const ModelSetup(),
                );
                if (!context.mounted || ok != true) return;
              }
              changeMode(m);
            },
          ),
        ],
      gap,
      Text('Вид задания', style: type(18)),
      small,
      Row(
        children: [
          for (final d in DisplayMode.values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    enableFeedback: false,
                    minimumSize: const Size(0, 52),
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    backgroundColor: display == d ? pine : mint,
                    foregroundColor: display == d ? Colors.white : ink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  onPressed: () => changeDisplay(d),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(d.label, style: const TextStyle(fontSize: 16)),
                  ),
                ),
              ),
            ),
        ],
      ),
      gap,
      Text(
        coded ? 'Свободная тренировка' : 'Количество примеров',
        style: type(18),
      ),
      small,
      SegmentedButton<int>(
        segments: [
          for (final n in coded ? const [10, 30] : const [25, 50, 100])
            ButtonSegment(value: n, label: Text('$n')),
        ],
        selected: {count},
        onSelectionChanged: (v) => changeCount(v.single),
      ),
      gap,
      Text('Сложность', style: type(18)),
      for (final l in Level.values.take(coded ? 3 : 5)) ...[
        small,
        ListTile(
          enableFeedback: false,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          tileColor: level == l ? mint : Colors.white,
          title: Text('Уровень ${l.index + 1}', style: type(17)),
          subtitle: Text(
            coded
                ? const [
                    'Знаки действий',
                    'Действия и чётные цифры',
                    'Действия и все цифры',
                  ][l.index]
                : shapes[l.index],
            style: type(16, muted),
          ),
          trailing: Icon(
            level == l ? Icons.check_circle : Icons.circle_outlined,
            color: pine,
          ),
          onTap: () => select(l),
        ),
      ],
    ],
  );
}

class Play extends StatelessWidget {
  const Play(
    this.a,
    this.mistake,
    this.input,
    this.pause,
    this.display, {
    super.key,
  });
  final DisplayMode display;
  final Attempt a;
  final String? mistake;
  final ValueChanged<String> input;
  final VoidCallback pause;

  Widget digitButton(String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: FilledButton(
        style: FilledButton.styleFrom(
          enableFeedback: false,
          padding: EdgeInsets.zero,
          backgroundColor: value == '⌫' || value == '−' ? mint : Colors.white,
          foregroundColor: ink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        onPressed: () => input(value),
        child: Text(
          value,
          style: type(27),
          semanticsLabel: value == '⌫'
              ? 'Стереть'
              : value == '−'
              ? 'Сменить знак'
              : value,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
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
                  a.correcting
                      ? 'Повтор · № ${a.current.number}'
                      : '№ ${a.current.number} / ${a.tasks.length}',
                  style: type(18),
                ),
              ),
            ),
            Column(
              children: [
                Text(clock(a.total), style: type(22)),
                Text('Ошибки: ${a.errors}', style: type(13, muted)),
              ],
            ),
            IconButton(
              tooltip: 'Пауза',
              enableFeedback: false,
              onPressed: pause,
              icon: const Icon(Icons.pause_rounded, color: pine),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: a.correcting ? 1 : a.submitted / a.tasks.length,
          color: pine,
          backgroundColor: mint,
          minHeight: 6,
          borderRadius: BorderRadius.circular(5),
        ),
        if (display == DisplayMode.table)
          Expanded(
            flex: a.mode == AnswerMode.keyboard ? 10 : 9,
            child: TaskTable(a),
          )
        else if (display == DisplayMode.list)
          Expanded(
            flex: a.mode == AnswerMode.keyboard ? 10 : 9,
            child: TaskList(a, a.submitted, key: ValueKey(a.correcting)),
          )
        else
          Expanded(
            flex: 4,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(a.current.expression.text, style: type(46)),
            ),
          ),
        if (a.mode == AnswerMode.keyboard && display == DisplayMode.single)
          Expanded(
            flex: 3,
            child: Container(
              decoration: BoxDecoration(
                color: mint,
                borderRadius: BorderRadius.circular(20),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  a.input.isEmpty ? '?' : a.input.replaceFirst('-', '−'),
                  style: type(39, a.input.isEmpty ? muted : pine),
                ),
              ),
            ),
          ),
        SizedBox(
          height: 38,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child:
                  a.handwritten &&
                      display == DisplayMode.single &&
                      a.passPosition > 0
                  ? FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          Text(
                            '№ ${a.passTask(a.passPosition - 1).number}  ·  ${a.passTask(a.passPosition - 1).expression.text} = ',
                            style: type(16, muted),
                          ),
                          WrittenAnswer(a.drawingAt(a.passPosition - 1)),
                        ],
                      ),
                    )
                  : mistake == null
                  ? display == DisplayMode.table &&
                            a.level.index >= Level.three.index
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              a.current.expression.text,
                              style: type(22),
                            ),
                          )
                        : const SizedBox.shrink()
                  : Container(
                      key: ValueKey(a.errors),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xffffdfda),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(mistake!, style: type(16, red)),
                    ),
            ),
          ),
        ),
        if (a.handwritten) ...[
          SizedBox(
            height: MediaQuery.sizeOf(context).height / 3 + 62,
            child: WritingPad(a, input, key: ValueKey(a.submitted)),
          ),
        ] else if (a.mode == AnswerMode.choice) ...[
          for (final n in a.options)
            Expanded(
              flex: 2,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: FilledButton(
                  key: ValueKey((a.answers.length, n)),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: pine,
                    enableFeedback: false,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  onPressed: () => input(n.toString()),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      n.toString().replaceFirst('-', '−'),
                      style: type(32),
                    ),
                  ),
                ),
              ),
            ),
          gap,
        ] else ...[
          for (final row in const ['123', '456', '789', '−0⌫'])
            Expanded(
              flex: 3,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: row
                    .split('')
                    .map(
                      (v) => v == '−' && a.cipher != null
                          ? const Spacer()
                          : digitButton(v),
                    )
                    .toList(),
              ),
            ),
          small,
          button(
            'Подтвердить  ↵',
            int.tryParse(a.input) == null ? null : () => input('↵'),
            label: 'Подтвердить ответ',
          ),
        ],
      ],
    ),
  );
}

class TaskTable extends StatelessWidget {
  const TaskTable(this.a, {super.key});
  final Attempt a;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final long = a.handwritten || a.level.index >= Level.three.index;
      final rows = (box.maxHeight / (long ? 62 : 46))
          .floor()
          .clamp(1, 20)
          .toInt();
      final capacity = rows * 2;
      final start = a.passPosition ~/ capacity * capacity;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var col = 0; col < 2; col++)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var row = 0; row < rows; row++)
                    Expanded(child: cell(start + col * rows + row, long)),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget cell(int i, bool long) {
    if (i >= a.passLength) return const SizedBox.shrink();
    final task = a.passTask(i);
    final selected = i == a.passPosition;
    final reply = a.passAnswer(i);
    final wrong = reply != null && reply != task.expression.answer;
    final textColor = selected
        ? Colors.white
        : wrong
        ? red
        : reply != null
        ? muted
        : ink;
    final value =
        reply?.toString() ?? (selected && a.input.isNotEmpty ? a.input : '?');
    final number = Text(
      '№${task.number}',
      style: type(12, selected ? Colors.white : muted),
    );
    final expression = Text(task.expression.text, style: type(18, textColor));
    final answer = a.handwritten && i < a.passPosition
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('= ', style: type(18, muted)),
              WrittenAnswer(a.drawingAt(i)),
            ],
          )
        : Text('= ${value.replaceFirst('-', '−')}', style: type(18, textColor));
    return Semantics(
      key: ValueKey('cell-${task.number}'),
      selected: selected,
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: selected
              ? pine
              : wrong
              ? const Color(0xffffdfda)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: long
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: expression,
                    ),
                  ),
                  Expanded(
                    child: Row(
                      children: [
                        number,
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: answer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  number,
                  const SizedBox(width: 5),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          expression,
                          const SizedBox(width: 4),
                          answer,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// Snapshot the active position separately: Attempt is mutated in place.
class TaskList extends StatefulWidget {
  const TaskList(this.attempt, this.submitted, {super.key});
  final Attempt attempt;
  final int submitted;

  @override
  State<TaskList> createState() => _TaskListState();
}

class _TaskListState extends State<TaskList> {
  static const height = 48.0;
  int get active => widget.attempt.correcting
      ? (widget.attempt.handwritten ? widget.attempt.passPosition : 0)
      : widget.submitted;
  late final controller = ScrollController(
    keepScrollOffset: false,
    initialScrollOffset: active > 0 ? (active - 1) * height : 0,
  );
  String lastInput = '';

  @override
  void didUpdateWidget(TaskList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.submitted != oldWidget.submitted ||
        lastInput != widget.attempt.input) {
      lastInput = widget.attempt.input;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !controller.hasClients) return;
        final position = controller.position;
        final top = active * height;
        final bottom = top + height;
        if (top < position.pixels ||
            bottom > position.pixels + position.viewportDimension) {
          final offset = position.viewportDimension >= height * 2
              ? top - height
              : top;
          controller.jumpTo(
            offset.clamp(0.0, position.maxScrollExtent).toDouble(),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.attempt;
    final retry = a.correcting;
    // Keep each frame consistent even if a scroll request coincides with a submit.
    final indices = retry ? List<int>.of(a.queue) : null;
    final current = active;
    return Scrollbar(
      controller: controller,
      child: ListView.builder(
        controller: controller,
        padding: EdgeInsets.zero,
        itemExtent: height,
        itemCount: indices?.length ?? a.tasks.length,
        itemBuilder: (_, row) {
          final task = a.tasks[indices?[row] ?? row];
          final selected = row == current;
          final past = !retry && row < current;
          final wrong =
              past &&
              !a.handwritten &&
              a.answers[row] != task.expression.answer;
          final color = selected
              ? Colors.white
              : wrong
              ? red
              : past
              ? muted
              : ink;
          final value = past && !a.handwritten
              ? a.answers[row].toString()
              : selected && a.input.isNotEmpty
              ? a.input
              : selected
              ? '?'
              : '';
          return Semantics(
            key: ValueKey('row-${task.number}'),
            selected: selected,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: selected
                    ? pine
                    : wrong
                    ? const Color(0xffffdfda)
                    : Colors.white,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 38,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('№${task.number}', style: type(13, color)),
                    ),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(task.expression.text, style: type(21, color)),
                    ),
                  ),
                  if (past && !a.handwritten)
                    Icon(
                      wrong ? Icons.close_rounded : Icons.check_rounded,
                      size: 16,
                      color: color,
                    )
                  else
                    Text(' = ', style: type(17, color)),
                  if (past && a.handwritten)
                    WrittenAnswer(a.drawingAt(row))
                  else
                    SizedBox(
                      width: 70,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          value.replaceFirst('-', '−'),
                          style: type(21, color),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class History extends StatefulWidget {
  const History(
    this.rows,
    this.select,
    this.back, {
    this.coded = false,
    super.key,
  });
  final bool coded;
  final List<Json> rows;
  final ValueChanged<Json> select;
  final VoidCallback back;

  @override
  State<History> createState() => _HistoryState();
}

class _HistoryState extends State<History> {
  bool errors = false, all = false;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final cutoff = DateTime(now.year, now.month, now.day - 29);
    final rows = !widget.coded || all
        ? widget.rows
        : widget.rows
              .where(
                (r) =>
                    !r['practice'] &&
                    !DateTime.parse(r['start']).isBefore(cutoff),
              )
              .toList();
    return ListView.builder(
      padding: inset,
      itemCount: rows.length + 1,
      itemBuilder: (_, i) {
        if (i == 0)
          return Column(
            children: [
              heading('История', widget.back),
              if (widget.coded) ...[
                small,
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Время')),
                    ButtonSegment(value: true, label: Text('Ошибки')),
                  ],
                  selected: {errors},
                  onSelectionChanged: (v) => setState(() => errors = v.single),
                ),
                SwitchListTile(
                  title: const Text('Только основные за 30 дней'),
                  value: !all,
                  onChanged: (v) => setState(() => all = !v),
                ),
              ],
              gap,
              if (rows.isEmpty)
                const Text('Здесь появятся завершённые тренировки.'),
            ],
          );
        final r = rows[i - 1];
        final date = DateTime.parse(r['end']);
        return ListTile(
          enableFeedback: false,
          onTap: () => widget.select(r),
          title: Text(
            '${date.day}.${date.month}.${date.year}  ·  Ур. ${r["level"] + 1}',
          ),
          subtitle: Text(
            '${r["practice"] ? "Свободная" : "Основная"} · ${r["count"] ?? 100} прим. · ${r["accuracy"]}%',
          ),
          trailing: Text(
            errors ? '${r['errors']}' : clock(r['total']),
            style: type(18),
          ),
        );
      },
    );
  }
}

class Summary extends StatelessWidget {
  const Summary(this.r, this.back, this.historical, {super.key});
  final Json r;
  final VoidCallback back;
  final bool historical;

  @override
  Widget build(BuildContext context) {
    final int? old = r['previous'];
    final int total = r['total'];
    final diff = total ~/ 1000 - (old ?? 0) ~/ 1000;
    final record =
        !r['practice'] && r['errors'] == 0 && (old == null || total < old);
    return ListView(
      padding: inset,
      children: [
        heading('${r["count"] ?? 100} примеров', back),
        gap,
        panel([
          Text('Итоговое время', style: type(16, muted)),
          Text(clock(total), style: type(48)),
          Text(
            r['practice']
                ? 'Свободная тренировка'
                : record
                ? 'Новый личный рекорд'
                : 'Тренировка завершена',
            style: type(17),
          ),
        ], color: mint),
        gap,
        panel([
          line('Уровень', '${r["level"] + 1}'),
          line('Ошибки', '${r["errors"]}'),
          line('Точность первого прохода', '${r["accuracy"]}%'),
          const Divider(),
          line('Прежний рекорд', old == null ? '—' : clock(old)),
          line(
            'Разница с рекордом',
            old == null
                ? '—'
                : '${diff > 0
                      ? "+"
                      : diff < 0
                      ? "−"
                      : ""}${diff.abs()} сек.',
          ),
        ]),
        gap,
        button(historical ? 'К истории' : 'На главную', back),
      ],
    );
  }
}

class CipherKey extends StatelessWidget {
  const CipherKey(this.cipher, {super.key});
  final Cipher cipher;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: mint,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final start in [0, 4, 9])
                if (start < cipher.values.length)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 3,
                      horizontal: 12,
                    ),
                    child: Row(
                      children: [
                        for (
                          var i = start;
                          i < start + (start == 0 ? 4 : 5);
                          i++
                        )
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  cipher.values[i],
                                  style: type(15).copyWith(height: 1.1),
                                ),
                                Text(
                                  cipher.glyphs[i],
                                  style: const TextStyle(
                                    fontFamily: 'KataKey',
                                    fontSize: 22,
                                    height: 1.1,
                                    color: pine,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ),
    ),
  );
}
