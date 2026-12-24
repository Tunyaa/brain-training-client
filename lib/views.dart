import 'package:flutter/material.dart';

import 'hundred/attempt.dart';
import 'hundred/generator.dart';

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
  const Home(
    this.level,
    this.mode,
    this.draft,
    this.finished,
    this.history,
    this.start,
    this.settings,
    this.log, {
    super.key,
  });
  final Level level;
  final AnswerMode mode;
  final Attempt? draft;
  final bool finished;
  final List<Json> history;
  final VoidCallback start, settings, log;

  @override
  Widget build(BuildContext context) {
    final a = draft;
    final active = a?.level ?? level;
    final best = recordFor(history, active);
    return ListView(
      padding: inset,
      children: [
        Row(
          children: [
            const Icon(Icons.spa_rounded, color: pine, size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text('Тренировка мозга', style: type(19))),
            IconButton(
              onPressed: log,
              tooltip: 'История',
              enableFeedback: false,
              icon: const Icon(Icons.history_rounded, color: pine),
            ),
          ],
        ),
        const SizedBox(height: 32),
        Text(
          a != null
              ? 'ПАУЗА'
              : finished
              ? 'СВОБОДНАЯ ТРЕНИРОВКА'
              : 'СЕГОДНЯ',
          style: type(13, muted),
        ),
        small,
        Text('100 примеров', style: type(36)),
        gap,
        panel([
          Row(
            children: [
              Expanded(
                child: Text('Уровень ${active.index + 1}', style: type(20)),
              ),
              for (var i = 0; i < 5; i++)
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
          const SizedBox(height: 24),
          if (a == null) ...[
            Text('По одному примеру', style: type(17)),
            Text(mode.label, style: type(16, muted, FontWeight.w400)),
          ] else ...[
            Text(a.mode.label, style: type(16, muted)),
            Text(
              '${a.correcting ? "Исправления" : "Пример"} № ${a.current.number}',
              style: type(20),
            ),
            line('Прошло со штрафами', clock(a.total)),
          ],
          gap,
          line('Личный рекорд', best == null ? '—' : clock(best)),
        ], color: mint),
        gap,
        button(a == null ? 'Начать' : 'Продолжить', start),
        small,
        button('Настроить', settings, light: true),
        gap,
        Text(
          finished && a == null
              ? 'Сотня на сегодня выполнена. Повтор не меняет рекорд.'
              : 'За каждую ошибку добавляется 5 секунд. В конце решите ошибочные примеры ещё раз.',
          style: type(15, muted, FontWeight.w400),
        ),
        gap,
        if (history.isNotEmpty) button('История результатов', log, light: true),
      ],
    );
  }
}

class Settings extends StatelessWidget {
  const Settings(
    this.level,
    this.mode,
    this.changeMode,
    this.paused,
    this.select,
    this.back, {
    super.key,
  });
  final AnswerMode mode;
  final ValueChanged<AnswerMode> changeMode;
  final Level level;
  final bool paused;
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
          'Изменения вступят в силу со следующей сотни.',
          style: type(16, muted),
        ),
      Text('Способ ответа', style: type(18)),
      for (final m in AnswerMode.values) ...[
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
          onTap: () => changeMode(m),
        ),
      ],
      gap,
      Text('Сложность', style: type(18)),
      for (final l in Level.values) ...[
        small,
        ListTile(
          enableFeedback: false,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          tileColor: level == l ? mint : Colors.white,
          title: Text('Уровень ${l.index + 1}', style: type(17)),
          subtitle: Text(shapes[l.index], style: type(16, muted)),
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
  const Play(this.a, this.mistake, this.input, this.pause, {super.key});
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
                      : '№ ${a.current.number} / 100',
                  style: type(18),
                ),
              ),
            ),
            Text(clock(a.total), style: type(22)),
            IconButton(
              tooltip: 'Пауза',
              enableFeedback: false,
              onPressed: pause,
              icon: const Icon(Icons.pause_rounded, color: pine),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: a.correcting ? 1 : a.answers.length / 100,
          color: pine,
          backgroundColor: mint,
          minHeight: 6,
          borderRadius: BorderRadius.circular(5),
        ),
        Expanded(
          flex: 4,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(a.current.expression.text, style: type(46)),
          ),
        ),
        if (a.mode == AnswerMode.keyboard)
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
              child: mistake == null
                  ? const SizedBox.shrink()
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
        if (a.mode == AnswerMode.choice) ...[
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
                children: row.split('').map(digitButton).toList(),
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

class History extends StatelessWidget {
  const History(this.rows, this.select, this.back, {super.key});
  final List<Json> rows;
  final ValueChanged<Json> select;
  final VoidCallback back;

  @override
  Widget build(BuildContext context) => ListView.builder(
    padding: inset,
    itemCount: rows.length + 1,
    itemBuilder: (_, i) {
      if (i == 0)
        return Column(
          children: [
            heading('История', back),
            gap,
            if (rows.isEmpty) const Text('Здесь появятся завершённые сотни.'),
          ],
        );
      final r = rows[i - 1];
      final date = DateTime.parse(r['end']);
      return ListTile(
        enableFeedback: false,
        onTap: () => select(r),
        title: Text(
          '${date.day}.${date.month}.${date.year}  ·  Ур. ${r["level"] + 1}',
        ),
        subtitle: Text(
          '${r["practice"] ? "Свободная" : "Основная"} · ${r["accuracy"]}%',
        ),
        trailing: Text(clock(r['total']), style: type(18)),
      );
    },
  );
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
        heading('100 примеров', back),
        gap,
        panel([
          Text('Итоговое время', style: type(16, muted)),
          Text(clock(total), style: type(48)),
          Text(
            r['practice']
                ? 'Свободная тренировка'
                : record
                ? 'Новый личный рекорд'
                : 'Сотня завершена',
            style: type(17),
          ),
        ], color: mint),
        gap,
        panel([
          line('Уровень', '${r["level"] + 1}'),
          line('Время решения', clock(r['elapsed'])),
          line('Ошибки', '${r["errors"]}'),
          line('Штраф', '+${r["errors"] * 5} сек.'),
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
