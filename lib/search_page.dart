import 'session.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'digits.dart';
import 'hundred/attempt.dart' show Json, clock, day;
import 'views.dart';

class SearchPage extends StatefulWidget {
  const SearchPage(this.data, {super.key, this.watch, this.session});
  final Session? session;
  final SearchData data;
  final Stopwatch? watch;
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> with WidgetsBindingObserver {
  SearchData get data => widget.data;
  late final watch = widget.watch ?? Stopwatch();
  Timer? timer;
  final flashes = <Timer>{};
  int counter = 0, base = 0;
  bool active = false, failed = false, saving = false;
  Json? result;
  int get ms => base + watch.elapsedMilliseconds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    expire();
    if (widget.session != null) start();
  }

  void expire() {
    final a = data.draft;
    if (widget.session == null &&
        a != null &&
        day(a.start) != day(DateTime.now())) {
      data.draft = null;
      save();
    }
  }

  void stop() {
    timer?.cancel();
    for (final t in flashes) {
      t.cancel();
    }
    flashes.clear();
    watch.stop();
    active = false;
  }

  @override
  void dispose() {
    stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (autoResume) {
        autoResume = false;
        start();
      } else if (!active)
        setState(expire);
    } else if (active) {
      autoResume = widget.session != null;
      pause();
    }
  }

  bool autoResume = false;
  Future<void> leave({bool discard = false}) async {
    if (result != null) return;
    if (discard || widget.session!.free) {
      if (!await confirmExit(context, free: widget.session!.free) || !mounted)
        return;
      data.draft = null;
    }
    await save();
    if (mounted && !failed) {
      if (discard) {
        widget.session!.discard();
      } else {
        widget.session!.leave();
      }
    }
  }

  int revision = 0;
  Future<void> save() async {
    final id = ++revision;
    saving = true;
    bool error = false;
    try {
      await data.save(result);
    } catch (_) {
      error = true;
    }
    if (mounted && id == revision) {
      setState(() {
        failed = error;
        saving = false;
        if (error && active) {
          if (counter == 0) data.draft!.elapsed = ms;
          stop();
        }
      });
      if (!failed && result != null) widget.session?.finish(result!);
    }
  }

  void start() {
    if (active) return;
    expire();
    data.draft ??= SearchAttempt.generate(
      data.level,
      widget.session?.free ?? data.free,
      Random(),
    );
    base = data.draft!.elapsed;
    watch.reset();
    setState(() {
      active = true;
      counter = 3;
    });
    save();
    timer = Timer.periodic(const Duration(milliseconds: 500), (t) {
      setState(() {
        if (--counter == 0) {
          t.cancel();
          widget.session?.reveal();
          watch.start();
          timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
            final a = data.draft!;
            if (ms ~/ 1000 != a.elapsed ~/ 1000) {
              setState(() => a.elapsed = ms);
              save();
            }
          });
        }
      });
    });
  }

  void pause() {
    if (!active) return;
    stop();
    final a = data.draft!;
    if (counter == 0) a.elapsed = ms;
    a.redUntil.clear();
    setState(() {});
    save();
  }

  void tap(int i) {
    if (!active || counter != 0) return;
    final a = data.draft!;
    if (!a.tap(i, ms)) return;
    if (a.done) {
      stop();
      result = a.summary..['finished'] = DateTime.now().toIso8601String();
      if (widget.session?.date != null) {
        result!['program'] = widget.session!.date;
        result!['free'] = false;
      }
      data.history.insert(0, result!);
      data.draft = null;
    } else if (!a.found.contains(i)) {
      final deadline = a.redUntil[i];
      late final Timer flash;
      flash = Timer(const Duration(milliseconds: 500), () {
        flashes.remove(flash);
        if (a.redUntil[i] == deadline) setState(() => a.redUntil.remove(i));
      });
      flashes.add(flash);
    }
    setState(() {});
    save();
  }

  Future<void> discard() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Прервать поиск?'),
        content: const Text('Находки и время этой попытки будут потеряны.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Сбросить попытку'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      setState(() => data.draft = null);
      save();
    }
  }

  Widget board(SearchAttempt a) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Text(clock(ms), style: type(21)),
          Text('Ошибки: ${a.errors}', style: type(16)),
          IconButton(
            enableFeedback: false,
            tooltip: 'Пауза',
            onPressed: pause,
            icon: const Icon(Icons.pause_rounded),
          ),
        ],
      ),
      Expanded(
        flex: 2,
        child: FittedBox(
          child: Text(
            '${a.target}',
            semanticsLabel: 'Найди все цифры ${a.target}',
            style: type(64, pine),
          ),
        ),
      ),
      Expanded(
        flex: 12,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Center(
            child: AspectRatio(
              aspectRatio: a.columns * a.columns / a.cells.length,
              child: Column(
                children: [
                  for (int row = 0; row < a.cells.length; row += a.columns)
                    Expanded(
                      child: Row(
                        children: [
                          for (int col = 0; col < a.columns; col++)
                            Expanded(child: cell(a, row + col)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Widget cell(SearchAttempt a, int i) {
    final green = a.found.contains(i);
    final wrong = a.redUntil.containsKey(i);
    return Semantics(
      selected: green,
      button: true,
      child: GestureDetector(
        key: ValueKey('cell-$i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => tap(i),
        child: Container(
          decoration: BoxDecoration(
            color: green
                ? pine
                : wrong
                ? red
                : Colors.white,
            border: Border.all(width: 0.5, color: const Color(0xffafc5b7)),
          ),
          padding: const EdgeInsets.all(3),
          child: FittedBox(
            child: Text(
              '${a.cells[i]}',
              style: type(32, green || wrong ? Colors.white : ink),
            ),
          ),
        ),
      ),
    );
  }

  String mode(bool free) =>
      free ? 'Свободная тренировка' : 'Основная тренировка';
  String time(int value) =>
      '${clock(value)}.${(value % 1000).toString().padLeft(3, "0")}';
  Widget menu() {
    final a = data.draft;
    final r = result;
    final best = data.best;
    return ListView(
      padding: inset,
      children: [
        heading('Поиск цифр', back),
        gap,
        if (failed) button('Ошибка записи. Повторить', save),
        if (r != null) ...[
          Text('Готово', style: type(28)),
          Text(time(r['elapsed']), style: type(36, pine)),
          line('Уровень', "${r['level']}"),
          line('Ошибки', "${r['errors']}"),
          Text(mode(r['free']), style: type(16)),
          gap,
          button('К настройкам', saving || failed ? null : back),
        ] else ...[
          Text(a == null ? mode(data.free) : 'Пауза', style: type(20)),
          gap,
          if (a == null) ...[
            Text(
              'Найди в таблице все цифры, совпадающие с образцом над ней.',
              style: type(16, muted),
            ),
            gap,
            Text('Уровень', style: type(17)),
            small,
            Row(
              children: [
                for (int n = 1; n <= 3; n++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: button('$n', () {
                        setState(() => data.level = n);
                        save();
                      }, light: data.level != n),
                    ),
                  ),
              ],
            ),
          ] else ...[
            line('Уровень', '${a.level}'),
            line('Время', clock(a.elapsed)),
            line('Ошибки', '${a.errors}'),
          ],
          gap,
          button(a == null ? 'Начать' : 'Продолжить', failed ? null : start),
          if (a != null)
            TextButton(onPressed: discard, child: const Text('Прервать')),
        ],
        gap,
        line('Рекорд · ур. ${data.level}', best == null ? '—' : time(best)),
        gap,
        Text('История поиска', style: type(20)),
        if (data.history.isEmpty) const Text('Пока нет результатов'),
        for (final row in data.history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              "${row['start'].substring(0, 10)} · ур. ${row['level']}",
            ),
            subtitle: Text("${mode(row['free'])}\nОшибки: ${row['errors']}"),
            trailing: Text(time(row['elapsed']), style: type(15)),
          ),
      ],
    );
  }

  void back() {
    if (active) {
      pause();
      return;
    }
    if (widget.session != null) {
      leave();
      return;
    }
    if (failed || saving) return;
    if (result != null) {
      setState(() => result = null);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop:
        widget.session == null &&
        !active &&
        result == null &&
        !failed &&
        !saving,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) back();
    },
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: !active
                ? widget.session == null
                      ? menu()
                      : failed
                      ? TextButton(
                          onPressed: save,
                          child: const Text('Повторить сохранение'),
                        )
                      : result != null
                      ? const SizedBox.shrink()
                      : pausedSession(
                          widget.session!,
                          start,
                          leave,
                          () => leave(discard: true),
                        )
                : counter > 0
                ? Center(child: Text('$counter', style: type(112)))
                : board(data.draft!),
          ),
        ),
      ),
    ),
  );
}
