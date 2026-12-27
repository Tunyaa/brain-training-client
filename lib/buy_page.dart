import 'dart:async';
import 'package:flutter/material.dart';
import 'best_buy.dart';
import 'shopping.dart';
import 'hundred/attempt.dart' show Json, clock, day;
import 'views.dart';

class BuyPage extends StatefulWidget {
  const BuyPage(this.data, {super.key});
  final BuyData data;
  @override
  State<BuyPage> createState() => _BuyPageState();
}

class _BuyPageState extends State<BuyPage> with WidgetsBindingObserver {
  BuyData get data => widget.data;
  final watch = Stopwatch();
  Timer? timer;
  int counter = 0, base = 0, revision = 0;
  int? selected;
  bool right = false, active = false, saving = false, failed = false;
  Json? result;
  BuyAttempt? running;
  int get ms => base + watch.elapsedMilliseconds;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    expire();
  }

  void expire() {
    final a = data.dailyDraft;
    if (a != null && !a.free && day(a.start) != day(DateTime.now())) {
      data.dailyDraft = null;
      save();
    }
  }

  Future<void> save() async {
    final id = ++revision;
    saving = true;
    bool error = false;
    try {
      await data.save(result);
    } catch (_) {
      error = true;
    }
    if (mounted && id == revision)
      setState(() {
        saving = false;
        failed = error;
        if (error && active) stop();
      });
  }

  void stop() {
    watch.stop();
    timer?.cancel();
    if (running != null) running!.elapsed = ms;
    active = false;
    selected = null;
  }

  @override
  void dispose() {
    timer?.cancel();
    watch.stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!active) setState(expire);
    } else if (active) {
      pause();
    }
  }

  void start() {
    if (active || failed) return;
    expire();
    if (!data.free && data.completed) {
      setState(() {});
      return;
    }
    final a = running = data.begin();
    base = a.elapsed;
    watch.reset();
    setState(() {
      active = true;
      counter = 3;
      result = null;
    });
    save();
    timer = Timer.periodic(const Duration(milliseconds: 500), (t) {
      setState(() => counter--);
      if (counter == 0) {
        t.cancel();
        tick();
      }
    });
  }

  void tick() {
    watch.start();
    timer = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => setState(() {}),
    );
  }

  void pause() {
    setState(stop);
    if (result == null) save();
  }

  void choose(int i) {
    if (!active || selected != null || counter > 0) return;
    timer?.cancel();
    watch.stop();
    final a = running!;
    setState(() {
      selected = i;
      right = a.choose(i);
      a.elapsed = ms;
      if (a.done == a.rounds.length) {
        result = {...a.summary, 'finished': DateTime.now().toIso8601String()};
        data.history.insert(0, result!);
        data.draft = null;
      }
    });
    save();
    timer = Timer(const Duration(milliseconds: 500), () {
      setState(() {
        selected = null;
        if (result != null) {
          stop();
        } else {
          tick();
        }
      });
    });
  }

  Future<void> discard() async {
    final free = data.free;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(free ? 'Выйти из упражнения?' : 'Удалить попытку?'),
        content: const Text('Прогресс этой попытки будет потерян.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Завершить без сохранения'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      setState(() => data.draft = null);
      await save();
      if (free && mounted && !failed) Navigator.pop(context);
    }
  }

  void back() {
    if (active) {
      pause();
      return;
    }
    if (failed || saving) return;
    if (result != null) {
      setState(() => result = null);
      return;
    }
    if (data.free && data.draft != null) {
      discard();
      return;
    }
    Navigator.pop(context);
  }

  Widget options(List<int> values, int value, ValueChanged<int> update) => Row(
    children: [
      for (final n in values)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: button('$n', () {
              setState(() => update(n));
              save();
            }, light: value != n),
          ),
        ),
    ],
  );
  Widget menu() {
    final a = data.draft, r = result;
    return ListView(
      padding: inset,
      children: [
        heading('Покупки', back),
        gap,
        Text('Сравнение выгодности покупки', style: type(24)),
        gap,
        if (failed) ...[
          Text('Не удалось сохранить результат', style: type(16, red)),
          button('Сохранить снова', saving ? null : save),
        ] else if (r != null) ...[
          panel([
            Text('Готово', style: type(24)),
            line('Сравнений', "${r['count']}"),
            line('Время', clock(r['elapsed'])),
            line('Ошибки', "${r['errors']}"),
          ]),
          gap,
          if (data.free) button('Повторить', saving ? null : start),
          small,
          button(
            'К списку упражнений',
            saving ? null : () => Navigator.pop(context),
            light: true,
          ),
        ] else if (a != null) ...[
          panel([
            Text('Пауза', style: type(24)),
            line('Выполнено', '${a.done} из ${a.rounds.length}'),
            line('Ошибки', '${a.errors}'),
            line('Время', clock(a.elapsed)),
          ]),
          gap,
          button('Продолжить', start),
          if (!a.free) ...[
            small,
            button(
              'Свободная тренировка',
              () => setState(() => data.free = true),
              light: true,
            ),
          ],
          small,
          button(a.free ? 'Выйти' : 'Удалить попытку', discard, light: true),
        ] else ...[
          Text(
            'Выберите упаковку с самой низкой ценой за килограмм.',
            style: type(17, muted),
          ),
          gap,
          Wrap(
            spacing: 8,
            children: [
              for (final free in [false, true])
                ChoiceChip(
                  label: Text(free ? 'Свободная' : 'Ежедневная'),
                  selected: data.free == free,
                  onSelected: (_) => setState(() {
                    data.free = free;
                    expire();
                  }),
                ),
            ],
          ),
          gap,
          panel([
            Text('Уровень', style: type(16)),
            small,
            options([1, 2, 3], data.level, (n) => data.level = n),
            gap,
            if (data.free) ...[
              Text('Сравнений', style: type(16)),
              small,
              options(shoppingLengths, data.length, (n) => data.length = n),
            ] else
              line('Сравнений', '10'),
            line('Личный рекорд', data.best == null ? '—' : clock(data.best!)),
          ]),
          gap,
          if (!data.free && data.completed)
            button('Сегодня выполнено', null)
          else
            button('Начать', start),
          gap,
          Text('История', style: type(19)),
          for (final h in data.history.where((h) => h['free'] == data.free))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text("${h['start'].substring(0, 10)} · ур. ${h['level']}"),
              subtitle: Text(
                "Сравнений: ${h['count']} · Ошибки: ${h['errors']}",
              ),
              trailing: Text(clock(h['elapsed']), style: type(16)),
            ),
        ],
      ],
    );
  }

  Widget board() {
    final a = running!;
    final index = a.done - (selected == null ? 0 : 1);
    final offers = a.rounds[index];
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(clock(ms), style: type(21)),
              ),
            ),
            Text('${index + 1} / ${a.rounds.length}', style: type(16)),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Ошибки: ${a.errors}', style: type(15)),
              ),
            ),
            IconButton(
              tooltip: 'Пауза',
              onPressed: pause,
              icon: const Icon(Icons.pause_rounded),
            ),
          ],
        ),
        LinearProgressIndicator(
          value: a.done / a.rounds.length,
          color: pine,
          backgroundColor: mint,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (_, box) {
                final width = (box.maxWidth - 12) / 2;
                final height = ((box.maxHeight - 12) / 2).clamp(0.0, 180.0);
                return Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (int i = 0; i < offers.length; i++)
                        SizedBox(
                          width: width,
                          height: height,
                          child: Material(
                            color: selected == i
                                ? (right ? pine : red)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: ValueKey('offer-$i'),
                              enableFeedback: false,
                              onTap: selected == null ? () => choose(i) : null,
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${offers[i].price} ₽',
                                        style: type(
                                          36,
                                          selected == i ? Colors.white : ink,
                                        ),
                                      ),
                                      small,
                                      Text(
                                        '${offers[i].grams} г',
                                        style: type(
                                          23,
                                          selected == i ? Colors.white : muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop:
        !active &&
        !saving &&
        !failed &&
        result == null &&
        !(data.free && data.draft != null),
    onPopInvokedWithResult: (popped, _) {
      if (!popped) back();
    },
    child: Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: !active
                ? menu()
                : counter > 0
                ? Center(child: Text('$counter', style: type(112)))
                : board(),
          ),
        ),
      ),
    ),
  );
}
