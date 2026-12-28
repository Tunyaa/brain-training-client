import 'dart:async';
import 'package:flutter/material.dart';
import 'editor.dart';
import 'exercises.dart';
import 'hundred/attempt.dart';
import 'program.dart';
import 'session.dart';
import 'storage.dart';
import 'views.dart';

const dailyTitle = 'Ежедневная тренировка', freeTitle = 'Свободная тренировка';
const cream = Color(0xfffffaf2), sage = Color(0xff345b1c);

bool practice(Json r) => r['practice'] ?? r['free'] ?? false;
String resultDay(Json r) => r['program'] ?? r['start'].substring(0, 10);

void clearExpired(LocalData data, DateTime now) {
  if (data.kg.draft?.resumable(now) == false) data.kg.draft = null;
  if (data.draft?.resumable(now) == false) data.draft = null;
  if (data.search.draft != null && day(data.search.draft!.start) != day(now))
    data.search.draft = null;
}

class Shell extends StatelessWidget {
  const Shell(this.daily, this.free, this.program, {super.key});
  final LocalData daily, free;
  final Program program;
  static Future<Shell> open(
    LocalData data, {
    String path = 'practice.db',
  }) async {
    final free = await LocalData.open(path: path);
    free.temporaryDrafts = true;
    free.kg.temporaryDrafts = true;
    free.kg.draft = null;
    free.search.temporaryDrafts = true;
    free.draft = null;
    free.search.draft = null;
    final p = Program(data.db, catalog);
    final now = DateTime.now();
    clearExpired(data, now);
    final legacy = [
      for (final e in exercises.entries)
        if (e.value
            .history(data)
            .any((r) => !practice(r) && resultDay(r) == day(now)))
          e.key,
    ];
    if (data.draft?.resumable(now) == true && !legacy.contains(arithmetic))
      legacy.add(arithmetic);
    if (data.search.draft != null &&
        day(data.search.draft!.start) == day(now) &&
        !legacy.contains(digits))
      legacy.add(digits);
    if (data.kg.draft?.resumable(now) == true && !legacy.contains(price))
      legacy.add(price);
    final buy = data.buy.dailyDraft;
    if (buy != null &&
        day(buy.start) == day(now) &&
        !legacy.contains('best-buy'))
      legacy.add('best-buy');
    await p.load(now, legacy: legacy);
    return Shell(data, free, p);
  }

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'MindKata',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: sage,
          primary: sage,
          surface: cream,
        ),
        scaffoldBackgroundColor: cream,
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: ink,
          titleTextStyle: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: ink,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 56),
            shape: shape,
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 56),
            shape: shape,
            side: const BorderSide(color: sage, width: 1.6),
            textStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
      ),
      home: Dashboard(this),
    );
  }
}

class Dashboard extends StatefulWidget {
  const Dashboard(this.shell, {super.key});
  final Shell shell;
  @override
  State<Dashboard> createState() => _DashboardState();
}

enum Section { home, daily, free, exercise, summary, stats }

class _DashboardState extends State<Dashboard> with WidgetsBindingObserver {
  Shell get shell => widget.shell;
  Program get p => shell.program;
  LocalData get daily => shell.daily;
  LocalData get free => shell.free;
  Section page = Section.home;
  bool launching = false, freeStats = false;
  String? single;
  Json? last;
  Timer? midnight;
  int attempt = 0;
  // A result may enter memory before its database transaction commits.
  // Keep the same widget alive until the session acknowledges that commit.
  int activeIndex = 0;
  List<String> get ids => p.order ?? p.rules;
  List<Json> get results {
    final rows = <Json>[];
    if (!p.started) return rows;
    for (final id in ids) {
      final r = exercises[id]!
          .history(daily)
          .where((r) => !practice(r) && resultDay(r) == p.date)
          .firstOrNull;
      if (r == null) break;
      rows.add(r);
    }
    return rows;
  }

  int get done => results.length;
  bool get complete => done == ids.length;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    schedule();
  }

  void schedule() {
    midnight?.cancel();
    final n = DateTime.now();
    midnight = Timer(DateTime(n.year, n.month, n.day + 1).difference(n), () {
      refresh();
      schedule();
    });
  }

  @override
  void dispose() {
    midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      schedule();
      refresh();
    }
  }

  Future<void> refresh() async {
    if (page == Section.exercise ||
        page == Section.summary ||
        p.date == day(DateTime.now()))
      return;
    clearExpired(daily, DateTime.now());
    await p.load(DateTime.now());
    if (mounted) setState(() {});
  }

  void go(Section next) {
    setState(() => page = next);
    refresh();
  }

  Future<void> push(Widget child) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => child));
    if (mounted) {
      setState(() {});
      refresh();
    }
  }

  void later(String title, IconData icon) => push(
    Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 68, color: sage),
            gap,
            Text('В разработке', style: type(22)),
          ],
        ),
      ),
    ),
  );
  void settings(String id, bool practice) =>
      push(exercises[id]!.settings(practice ? free : daily, practice));
  Future<void> run([String? id]) async {
    if (launching) return;
    launching = true;
    try {
      if (id == null && !complete) await p.start();
      if (!mounted) return;
      single = id;
      activeIndex = done;
      attempt++;
      go(id == null && complete ? Section.summary : Section.exercise);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось начать тренировку')),
        );
    } finally {
      launching = false;
    }
  }

  Widget exercise() {
    final index = activeIndex;
    final id = single ?? ids[index];
    final current = attempt;
    final practice = single != null;
    void leave() => go(practice ? Section.free : Section.daily);
    final session = Session(
      practice ? null : p.date,
      () {
        if (!practice && index >= p.shown) {
          p.shown = index + 1;
          p.save();
        }
      },
      (r) {
        if (!mounted || current != attempt || page != Section.exercise) return;
        attempt++;
        last = r;
        activeIndex = done;
        go(practice || complete ? Section.summary : Section.exercise);
      },
      leave,
      () {
        leave();
        settings(id, practice);
      },
    );
    return KeyedSubtree(
      key: ValueKey(current),
      child: exercises[id]!.play(practice ? free : daily, session),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (page == Section.exercise) return exercise();
    final title = switch (page) {
      Section.daily => dailyTitle,
      Section.free => freeTitle,
      Section.summary => 'Итоги тренировки',
      Section.stats => 'Статистика',
      _ => '',
    };
    void back() => go(
      page == Section.summary && single != null ? Section.free : Section.home,
    );
    return PopScope(
      canPop: page == Section.home,
      onPopInvokedWithResult: (pop, _) {
        if (!pop) back();
      },
      child: Scaffold(
        appBar: title.isEmpty
            ? null
            : AppBar(
                leading: BackButton(onPressed: back),
                title: FittedBox(child: Text(title)),
              ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                child: switch (page) {
                  Section.daily => program(),
                  Section.free => practiceCatalog(),
                  Section.stats => stats(),
                  Section.summary => summary(),
                  _ => home(),
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget home() => LayoutBuilder(
    builder: (_, box) => SingleChildScrollView(
      child: SizedBox(
        height: box.maxHeight.clamp(570.0, double.infinity),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Artwork(true),
                    const SizedBox(width: 6),
                    Text('MindKata', style: type(27, Colors.black)),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Помощь',
                    icon: const Icon(Icons.help_outline, color: sage),
                    onPressed: () => later('Помощь', Icons.help_outline),
                  ),
                ),
              ],
            ),
            Expanded(
              child: Semantics(
                button: true,
                label: 'Бонсай',
                child: GestureDetector(
                  onTap: () => later('Бонсай', Icons.park_outlined),
                  child: const Center(child: Artwork(false)),
                ),
              ),
            ),
            gap,
            FilledButton(
              onPressed: () => go(Section.daily),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(child: Text('$dailyTitle${complete ? " ✓" : ""}')),
                  if (p.started)
                    Text(
                      'Выполнено $done из ${ids.length}',
                      style: const TextStyle(fontSize: 14),
                    ),
                ],
              ),
            ),
            gap,
            OutlinedButton(
              onPressed: () => go(Section.free),
              child: const FittedBox(child: Text(freeTitle)),
            ),
            gap,
            OutlinedButton(
              onPressed: () => later('Настройки', Icons.settings_outlined),
              child: const Text('Настройки'),
            ),
            gap,
            const Divider(),
            Row(
              children: [
                for (final (name, icon) in [
                  ('Статистика', Icons.bar_chart),
                  ('Достижения', Icons.workspace_premium_outlined),
                  ('Профиль', Icons.person_outline),
                ])
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        if (name == 'Статистика') {
                          freeStats = false;
                          go(Section.stats);
                        } else {
                          later(name, icon);
                        }
                      },
                      child: Column(
                        children: [
                          Icon(icon, size: 32),
                          FittedBox(child: Text(name)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  Widget program() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Icon(Icons.calendar_today_outlined, color: sage),
          const SizedBox(width: 12),
          Text('Сегодня', style: type(21, sage)),
          const Spacer(),
          Text('$done из ${ids.length}', style: type(20, sage)),
        ],
      ),
      gap,
      LinearProgressIndicator(
        value: done / ids.length,
        minHeight: 12,
        borderRadius: BorderRadius.circular(8),
      ),
      gap,
      Expanded(
        child: ListView(
          children: [
            for (int i = 0; i < ids.length; i++) dailyRow(i),
            small,
            const Text(
              'Нажмите на упражнение, чтобы настроить его',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
      FilledButton(
        onPressed: () => run(),
        child: Text(
          complete
              ? 'Посмотреть итоги'
              : p.started
              ? 'Продолжить'
              : 'Начать',
        ),
      ),
      TextButton.icon(
        onPressed: () => push(Editor(p)),
        icon: const Icon(Icons.tune),
        label: const Text('Настроить'),
      ),
    ],
  );
  Widget dailyRow(int i) {
    final id = i < p.shown || i < done ? ids[i] : p.rules[i];
    final e = exercises[id];
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: mint,
            child: Icon(e?.icon ?? Icons.shuffle, color: sage),
          ),
          title: Text(label(id), style: type(18)),
          subtitle: e == null
              ? null
              : Text(
                  i < done
                      ? clock(results[i]['elapsed'])
                      : e.subtitle(daily, false),
                ),
          trailing: Icon(
            i < done
                ? Icons.check
                : e == null
                ? null
                : Icons.chevron_right,
            color: sage,
          ),
          onTap: e == null ? null : () => settings(id, false),
        ),
        const Divider(),
      ],
    );
  }

  Widget practiceCatalog() => ListView(
    children: [
      for (final group in catalog.categories.values.toSet())
        ExpansionTile(
          key: PageStorageKey(group),
          title: Text(group, style: type(20, sage)),
          leading: Icon(
            exercises.values.firstWhere((e) => e.group == group).icon,
          ),
          children: [
            for (final MapEntry(key: id, value: e) in exercises.entries)
              if (e.group == group)
                ListTile(
                  title: Text(e.title),
                  subtitle: Text(e.subtitle(free, true)),
                  onTap: () => run(id),
                  trailing: IconButton(
                    tooltip: 'Настройки упражнения',
                    onPressed: () => settings(id, true),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ),
          ],
        ),
    ],
  );
  Widget summary() {
    final rows = single == null ? results : [last!];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        gap,
        Text(
          'Общее время',
          style: type(18, muted),
          textAlign: TextAlign.center,
        ),
        Text(
          clock(totalTime(rows)),
          style: type(44, sage),
          textAlign: TextAlign.center,
        ),
        gap,
        Expanded(
          child: ListView(
            children: [
              for (var i = 0; i < rows.length; i++)
                detail(single ?? ids[i], rows[i], expanded: single != null),
            ],
          ),
        ),
        FilledButton(
          onPressed: single == null
              ? () => go(Section.home)
              : () => run(single),
          child: Text(single == null ? 'Главное меню' : 'Повторить'),
        ),
        TextButton(
          onPressed: () {
            freeStats = false;
            go(single == null ? Section.stats : Section.free);
          },
          child: Text(single == null ? 'Статистика' : 'К списку упражнений'),
        ),
      ],
    );
  }

  Widget detail(
    String id,
    Json r, {
    bool historical = false,
    bool expanded = false,
  }) {
    final e = exercises[id]!;
    return ExpansionTile(
      initiallyExpanded: expanded,
      tilePadding: EdgeInsets.zero,
      title: Text(e.title, style: type(17)),
      subtitle: historical
          ? Text(r['start'].substring(0, 16).replaceAll('T', ' '))
          : null,
      trailing: Text(clock(r['elapsed']), style: type(17, sage)),
      children: [
        line('Уровень', '${r["level"] + e.levelOffset}'),
        line('Ошибки', '${r["errors"]}'),
        if (r['count'] != null)
          line(
            id == price
                ? 'Заданий'
                : r['exercise'] == 'best-buy'
                ? 'Сравнений'
                : 'Примеров',
            '${r["count"]}',
          ),
        if (r['accuracy'] != null)
          line('Точность первого прохода', '${r["accuracy"]}%'),
        if (r['previous'] != null) line('Прежний рекорд', clock(r['previous'])),
        small,
      ],
    );
  }

  Widget stats() {
    final rows = <(String, Json)>[];
    for (final MapEntry(key: id, value: e) in exercises.entries) {
      for (final r in [
        ...e.history(daily),
        if (freeStats) ...e.history(free),
      ]) {
        if (practice(r) == freeStats) rows.add((id, r));
      }
    }
    rows.sort((a, b) => b.$2['start'].compareTo(a.$2['start']));
    final best = <String, int>{};
    for (final (id, r) in rows) {
      if (r['errors'] != 0) continue;
      final e = exercises[id]!;
      final name =
          '${r["count"] == null
              ? e.title
              : id == price
              ? "${e.title} · ${r["count"]} заданий"
              : id == 'best-buy'
              ? "${e.title} · ${r["count"]} сравнений"
              : "${r["count"]} примеров"} · ур. ${r["level"] + e.levelOffset}';
      if (!best.containsKey(name) || best[name]! > r['elapsed'])
        best[name] = r['elapsed'];
    }
    return Column(
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Ежедневные')),
            ButtonSegment(value: true, label: Text('Свободные')),
          ],
          selected: {freeStats},
          onSelectionChanged: (v) => setState(() => freeStats = v.single),
        ),
        gap,
        Expanded(
          child: ListView.builder(
            key: ValueKey(freeStats),
            itemCount: rows.length + 1,
            itemBuilder: (_, i) {
              if (i == 0)
                return Column(
                  children: [
                    if (rows.isEmpty) const Text('Пока нет результатов'),
                    if (best.isNotEmpty)
                      ExpansionTile(
                        title: const Text('Рекорды'),
                        children: [
                          for (final b in best.entries)
                            line(b.key, clock(b.value)),
                        ],
                      ),
                  ],
                );
              final (id, r) = rows[i - 1];
              return detail(id, r, historical: true);
            },
          ),
        ),
      ],
    );
  }
}

class Artwork extends StatelessWidget {
  const Artwork(this.logo, {super.key});
  final bool logo;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: logo ? 54 : 360,
    child: AspectRatio(
      aspectRatio: logo ? 1 : 627 / 560,
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          alignment: logo ? Alignment.bottomRight : Alignment.topRight,
          child: SizedBox(
            width: logo ? 282 : 627,
            height: logo ? 282 : 560,
            child: OverflowBox(
              alignment: logo ? Alignment.bottomRight : Alignment.topRight,
              minWidth: 1254,
              maxWidth: 1254,
              minHeight: 1254,
              maxHeight: 1254,
              child: Transform.translate(
                offset: logo ? const Offset(36, 29) : Offset.zero,
                child: Image.asset(
                  logo ? 'assets/6.png' : 'assets/4.png',
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
