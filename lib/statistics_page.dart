import 'package:flutter/material.dart';
import 'exercises.dart';
import 'hundred/attempt.dart';
import 'program.dart';
import 'storage.dart';
import 'statistics.dart';
import 'progress_chart.dart';

const months = [
  'Январь',
  'Февраль',
  'Март',
  'Апрель',
  'Май',
  'Июнь',
  'Июль',
  'Август',
  'Сентябрь',
  'Октябрь',
  'Ноябрь',
  'Декабрь',
];
const heat = [
  Color(0x00000000),
  Color(0xffe1ecd2),
  Color(0xffb3d294),
  Color(0xff79a65c),
  Color(0xff345b1c),
];

History readHistory(
  LocalData daily,
  LocalData free,
  Program program,
  bool practice,
) => History(
  [
    for (final entry in exercises.entries)
      for (final db in [daily, if (practice) free])
        for (final r in entry.value.history(db))
          Score(entry.key, r, offset: entry.value.levelOffset),
  ],
  practice,
  civil(program.date),
  program.plans,
);

class StatisticsPage extends StatefulWidget {
  const StatisticsPage(this.daily, this.practice, this.program, {super.key});
  final LocalData daily, practice;
  final Program program;
  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  bool free = false, volume = false;
  late bool yearly = widget.program.yearly;
  int page = 0;
  late final histories = {
    for (final f in [false, true])
      f: readHistory(widget.daily, widget.practice, widget.program, f),
  };
  History get h => histories[free]!;
  DateTime get today => h.today;
  DateTime month(int offset) => DateTime.utc(today.year, today.month + offset);
  String heading(DateTime d) => '${months[d.month - 1]} ${d.year}';
  String status(DateTime d) {
    final a = h.days[d];
    if (free)
      return a == null ? 'Нет завершённых упражнений' : 'Свободные тренировки';
    if (a?.complete == true) return 'Программа выполнена';
    if (a?.unknown == true) return 'Состав программы не сохранён';
    if (a?.rows.isNotEmpty == true) return 'Выполнено частично';
    if (d == today) return 'Сегодня · пока нет результатов';
    if (d.isAfter(today) || h.first == null || d.isBefore(h.first!))
      return 'Нет данных';
    return a?.protected == true ? 'Защищённый пропуск' : 'Пропуск';
  }

  void open(String id, [Score? score]) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => ProgressChart(h, id, selected: score)),
  );
  void panel(DateTime d) {
    final a = h.days[d] ?? DayStats(null);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .75,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          children: [
            Text(formatDate(d), style: Theme.of(ctx).textTheme.headlineSmall),
            Text(status(d)),
            if (!free) ...[
              if (a.plan != null)
                Text('Завершено ${a.rows.length} из ${a.plan!.length}'),
              Text(
                a.protected ? 'Защита использована' : 'Защита не использована',
              ),
            ],
            if (a.rows.isNotEmpty) Text('Общее время · ${clock(a.elapsed)}'),
            const Divider(),
            for (final s in a.rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(exercises[s.exercise]!.title),
                subtitle: Text('${timeLabel(s)} · Ошибки: ${s.errors}'),
                trailing: Text(clock(s.elapsed)),
                onTap: () {
                  Navigator.pop(ctx);
                  open(s.exercise, s);
                },
              ),
            for (final id in a.plan ?? <String>[])
              if (!a.rows.any((s) => s.exercise == id))
                ListTile(
                  title: Text(exercises[id]?.title ?? id),
                  trailing: const Text('—'),
                ),
          ],
        ),
      ),
    );
  }

  Widget metric(String title, Object value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(child: Text(title)),
        Text(
          '$value',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
      ],
    ),
  );
  Widget summary() => Card(
    elevation: 0,
    margin: const EdgeInsets.symmetric(vertical: 16),
    color: const Color(0xffedf1e4),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'За всё время',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          if (!free) ...[
            metric('Текущая серия', h.streak),
            Text(
              h.available(today)
                  ? 'Защита доступна'
                  : h.streak < 7
                  ? 'До защиты · ${7 - h.streak} дн.'
                  : 'Возврат защиты · ${formatDate(h.recharge!)}',
            ),
            metric('Лучшая серия', h.best),
          ],
          metric('Решено примеров', h.solved),
          if (!free)
            metric(
              'Среднее время тренировки',
              h.average == null ? '—' : clock(h.average!),
            ),
          metric('Общее время', clock(h.total)),
          if (free) ...[
            metric('Выполнено упражнений', h.attempts),
            metric('Дней активности', h.days.length),
          ],
          if (!free && h.days.values.any((d) => d.unknown))
            const Text(
              'Дни без сохранённого плана не подтверждают серию и не входят в среднее время.',
            ),
        ],
      ),
    ),
  );

  Color color(DateTime d) {
    final a = h.days[d];
    if (yearly)
      return heat[intensity((volume ? a?.count : a?.elapsed) ?? 0, volume)];
    if (free) return a == null ? Colors.transparent : heat[2];
    if (a?.complete == true) return heat[2];
    if (a?.unknown == true) return const Color(0xffe3dcef);
    if (a?.rows.isNotEmpty == true) return const Color(0xfff6df99);
    if (a?.protected == true) return const Color(0xffbcdff4);
    if (d == today) return Colors.transparent;
    if (d.isAfter(today) || h.first == null || d.isBefore(h.first!))
      return const Color(0xffeceae5);
    return const Color(0xfff2c6bb);
  }

  Widget grid(DateTime m) {
    final length = DateTime.utc(m.year, m.month + 1, 0).day;
    final start = m.weekday - 1;
    return Column(
      children: [
        if (yearly) Text(heading(m), style: const TextStyle(fontSize: 12)),
        if (!yearly)
          Row(
            children: [
              for (final name in ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'])
                Expanded(child: Center(child: Text(name))),
            ],
          ),
        for (int w = 0; w < start + length; w += 7)
          Row(
            children: [
              for (int i = w; i < w + 7; i++)
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: i < start || i >= length + start
                        ? null
                        : cell(DateTime.utc(m.year, m.month, i - start + 1)),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget cell(DateTime d) {
    final a = h.days[d];
    final c = color(d);
    return Semantics(
      label: '${formatDate(d)} · ${status(d)}',
      button: true,
      child: GestureDetector(
        key: ValueKey(day(d)),
        onTap: () => panel(d),
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: EdgeInsets.all(yearly ? 1 : 2),
          decoration: BoxDecoration(
            color: c,
            borderRadius: BorderRadius.circular(yearly ? 3 : 9),
            border: d == today
                ? Border.all(
                    color: Theme.of(context).colorScheme.primary,
                    width: 2,
                  )
                : yearly && c == Colors.transparent
                ? Border.all(color: Colors.black12)
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!yearly) Text('${d.day}'),
              if (!yearly && a?.protected == true && a!.rows.isNotEmpty)
                const Positioned(
                  top: 0,
                  right: 0,
                  child: Icon(Icons.shield, size: 11, color: Colors.blue),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget calendar() {
    final end = month(-page * (yearly ? 12 : 1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Месяц')),
            ButtonSegment(value: true, label: Text('Год')),
          ],
          selected: {yearly},
          onSelectionChanged: (v) {
            setState(() {
              yearly = v.single;
              page = 0;
            });
            widget.program.setYearly(yearly);
          },
        ),
        if (yearly)
          DropdownButton<bool>(
            value: volume,
            isExpanded: true,
            items: const [
              DropdownMenuItem(value: false, child: Text('Время тренировок')),
              DropdownMenuItem(value: true, child: Text('Решённые примеры')),
            ],
            onChanged: (v) => setState(() => volume = v!),
          ),
        Row(
          children: [
            IconButton(
              tooltip: 'Назад',
              onPressed: () => setState(() => page++),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                yearly
                    ? '${heading(month(-page * 12 - 11))} — ${heading(end)}'
                    : heading(end),
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              tooltip: 'Вперёд',
              onPressed: page == 0 ? null : () => setState(() => page--),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        if (page > 0)
          TextButton(
            onPressed: () => setState(() => page = 0),
            child: const Text('К текущему месяцу'),
          ),
        if (yearly) ...[
          for (int i = 11; i > 0; i -= 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: grid(month(-page * 12 - i))),
                  const SizedBox(width: 12),
                  Expanded(child: grid(month(-page * 12 - i + 1))),
                ],
              ),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 1; i < 5; i++)
                Container(
                  color: heat[i],
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    (volume
                        ? ['1+', '50+', '100+', '150+']
                        : ['>0', '5+', '10+', '20+ мин'])[i - 1],
                    style: TextStyle(
                      color: i == 4 ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
            ],
          ),
        ] else
          grid(end),
      ],
    );
  }

  Widget exercise(String id) {
    final s = h.byExercise[id]?.lastOrNull;
    final best = h.records[s?.group];
    return InkWell(
      onTap: () => open(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exercises[id]!.title),
                  if (s != null)
                    Text(
                      s.settings,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            SizedBox(
              width: 76,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      child: Text(s == null ? '—' : clock(s.elapsed)),
                    ),
                  ),
                  if (s != null && s.errors > 0)
                    Text(
                      ' ${s.errors}',
                      style: const TextStyle(color: Colors.red, fontSize: 12),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: 60,
              child: Text(
                best == null ? '—' : clock(best),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: false, label: Text('Ежедневные')),
          ButtonSegment(value: true, label: Text('Свободные')),
        ],
        selected: {free},
        onSelectionChanged: (v) => setState(() => free = v.single),
      ),
      summary(),
      calendar(),
      const SizedBox(height: 24),
      const Row(
        children: [
          Expanded(child: Text('Упражнения')),
          SizedBox(
            width: 76,
            child: Text(
              'Последний',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12),
            ),
          ),
          SizedBox(
            width: 60,
            child: Text('Рекорд', textAlign: TextAlign.center),
          ),
        ],
      ),
      for (final group in catalog.categories.values.toSet())
        ExpansionTile(
          key: PageStorageKey(group),
          tilePadding: EdgeInsets.zero,
          title: Text(group),
          children: [
            for (final e in exercises.entries)
              if (e.value.group == group) exercise(e.key),
          ],
        ),
      const SizedBox(height: 20),
    ],
  );
}
