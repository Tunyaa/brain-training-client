import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hundred/attempt.dart';
import 'hundred/generator.dart';
import 'ink_reader.dart';
import 'storage.dart';
import 'search_page.dart';
import 'views.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await launch();
}

Future<void> launch() async {
  try {
    final data = await LocalData.open();
    runApp(
      Training(
        data,
        data.level,
        data.draft,
        data.history,
        count: data.count,
        mode: data.mode,
        display: data.display,
      ),
    );
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: TextButton(
              onPressed: launch,
              child: const Text('Не удалось открыть историю. Повторить'),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> openPricePerKg(
  BuildContext context, {
  required bool practice,
}) async {
  final data = await LocalData.open(
    path: practice ? 'kg-free.db' : 'kg-daily.db',
  );
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Training(
        data,
        data.level,
        practice ? null : data.draft,
        data.history,
        kgPractice: practice,
        count: practice && data.count != 100 ? data.count : 10,
        mode: data.mode,
        display: data.display,
      ),
    ),
  );
}

enum Screen { home, settings, countdown, play, history, result }

class Training extends StatefulWidget {
  const Training(
    this.store,
    this.level,
    this.draft,
    this.history, {
    super.key,
    this.kgPractice,
    this.count = 100,
    this.stopwatch,
    this.mode = AnswerMode.keyboard,
    this.display = DisplayMode.single,
  });
  final bool? kgPractice;
  final int count;
  final Stopwatch? stopwatch;
  final AnswerMode mode;
  final DisplayMode display;
  final Storage store;
  final Level level;
  final Attempt? draft;
  final List<Json> history;
  @override
  State<Training> createState() => _TrainingState();
}

class _TrainingState extends State<Training> with WidgetsBindingObserver {
  bool get kg => widget.kgPractice != null;
  Future<void> exitKg() async {
    if (widget.kgPractice == true && attempt != null) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Выйти из тренировки?'),
          content: const Text('Прогресс свободной тренировки будет потерян.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Остаться'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Выйти'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    if (mounted) Navigator.pop(context);
  }

  late Level level = widget.level;
  late AnswerMode mode = widget.mode;
  late DisplayMode display = widget.display;
  late Attempt? attempt = widget.draft;
  late final history = widget.history;
  Screen screen = Screen.home;
  Json? result;
  bool fromHistory = false;
  bool failed = false;
  Json? pending;
  Timer? timer;
  Timer? feedback;
  int counter = 3;
  String? mistake;
  PaperMetrics? metrics;
  late final watch = widget.stopwatch ?? Stopwatch();
  late int count = widget.count;
  int base = 0;
  bool get busy => screen == Screen.play || screen == Screen.countdown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(keyboard);
    expire();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(keyboard);
    timer?.cancel();
    feedback?.cancel();
    super.dispose();
  }

  void expire() {
    if (attempt != null && !attempt!.resumable(DateTime.now())) {
      attempt = null;
      save();
    }
  }

  Future<void> save() async {
    final snapshot = pending;
    try {
      await widget.store.save(
        level,
        widget.kgPractice == true ? null : attempt,
        result: snapshot,
        count: count,
        mode: mode,
        display: display,
      );
      if (identical(snapshot, pending)) pending = null;
      if (mounted && failed) setState(() => failed = false);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && busy) pause();
    if (state == AppLifecycleState.resumed && !busy) setState(expire);
  }

  bool keyboard(KeyEvent event) {
    if (!busy) return false;
    if (event is! KeyDownEvent || screen != Screen.play) return true;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      pause();
    } else if (attempt!.mode != AnswerMode.keyboard) {
      return true;
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      input('↵');
    } else if (key == LogicalKeyboardKey.backspace) {
      input('⌫');
    } else if (event.character == '-') {
      input('−');
    } else if (RegExp(r'^[0-9]$').hasMatch(event.character ?? '')) {
      input(event.character!);
    }
    return true;
  }

  bool get completedToday => history.any(
    (r) => !r['practice'] && r['start'].startsWith(day(DateTime.now())),
  );

  void start(BuildContext inner, Size available) {
    if (busy || pending != null) return;
    if (attempt != null && !attempt!.resumable(DateTime.now())) {
      setState(expire);
      return;
    }
    if (widget.kgPractice == false && completedToday) return;
    attempt ??= kg
        ? Attempt.kilograms(
            level,
            DateTime.now(),
            widget.kgPractice!,
            count,
            mode,
          )
        : Attempt(
            level,
            DateTime.now(),
            completedToday,
            generate(level, count: count),
            mode: mode,
          );
    if (attempt!.onPaper) {
      metrics = PaperMetrics.measure(inner, attempt!);
      attempt!.book ??= metrics!.prepare(
        available,
        display,
        attempt!.tasks.length,
      );
    }
    save();
    setState(() {
      counter = 3;
      screen = Screen.countdown;
    });
    timer = Timer.periodic(const Duration(milliseconds: 500), (tick) {
      if (--counter > 0) {
        setState(() {});
        return;
      }
      tick.cancel();
      setState(() => screen = Screen.play);
      final active = attempt!;
      if (active.automatic) {
        for (var i = 0; i < active.passPosition; i++) {
          recognize(active, i);
        }
        if (finishCleanPass(active)) return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && screen == Screen.play && identical(active, attempt))
          startClock();
      });
    });
  }

  void startClock() {
    if (watch.isRunning || attempt!.reviewing) return;
    base = attempt!.elapsed;
    watch
      ..reset()
      ..start();
    timer = Timer.periodic(const Duration(milliseconds: 200), (t) {
      final old = attempt!.elapsed ~/ 1000;
      syncTime();
      if (old != attempt!.elapsed ~/ 1000) {
        setState(() {});
        if (attempt!.elapsed ~/ 1000 % 5 == 0) save();
      }
    });
  }

  void syncTime() {
    if (watch.isRunning) attempt!.elapsed = base + watch.elapsedMilliseconds;
  }

  void pause() {
    timer?.cancel();
    feedback?.cancel();
    syncTime();
    watch.stop();
    mistake = null;
    setState(() {
      screen = Screen.home;
      expire();
    });
    save();
  }

  bool finishCleanPass(Attempt a) {
    if (screen != Screen.play ||
        !a.reviewing ||
        a.waiting ||
        a.reviewRows.isNotEmpty)
      return false;
    input('confirm');
    return true;
  }

  Future<void> recognize(Attempt a, int i) async {
    if (a.readings.containsKey(i) || !a.inFlight.add(i)) return;
    final offset = a.submitted - a.passPosition;
    final value = await InkReader.read(a.drawingAt(i));
    if (!mounted || !identical(a, attempt) || !a.receive(offset, i, value)) {
      return;
    }
    if (finishCleanPass(a)) return;
    setState(() {});
    save();
  }

  void input(String key) {
    if (screen != Screen.play) return;
    final a = attempt!;
    syncTime();
    if (a.mode == AnswerMode.choice) {
      if (!a.options.contains(int.tryParse(key))) return;
      a.input = key;
      key = '↵';
    }
    if (a.onPaper) {
      if (!a.paperAction(key)) return;
      if (a.reviewing) {
        timer?.cancel();
        watch.stop();
      }
    } else if (a.handwritten) {
      if (key == 'next') {
        if (!a.submitInk()) return;
        if (a.automatic) recognize(a, a.passPosition - 1);
        if (a.reviewing) {
          timer?.cancel();
          watch.stop();
        }
      } else if (key == 'confirm') {
        if (!a.confirmReview()) return;
      }
    } else if (key != '↵') {
      a.edit(key);
    } else {
      final submitted = a.input;
      final number = a.current.number;
      final correct = a.confirm();
      if (correct == null) return;
      feedback?.cancel();
      mistake = null;
      if (!correct) {
        mistake = '№ $number  ·  $submitted   ·   Ошибка';
        feedback = Timer(const Duration(milliseconds: 1100), () {
          setState(() => mistake = null);
        });
      }
    }
    if (!a.done && !a.reviewing) startClock();
    if (a.done) {
      timer?.cancel();
      watch.stop();
      result = a.summary(
        DateTime.now(),
        recordFor(history, a.level, a.tasks.length),
      );
      history.insert(0, result!);
      pending = result;
      attempt = null;
      fromHistory = false;
      screen = Screen.result;
    }
    setState(() {});
    save();
  }

  void back() {
    if (busy) {
      pause();
    } else {
      setState(
        () => screen = screen == Screen.result && fromHistory
            ? Screen.history
            : Screen.home,
      );
    }
  }

  Widget page(BuildContext inner, BoxConstraints box) => switch (screen) {
    Screen.home => Home(
      count,
      level,
      mode,
      display,
      attempt,
      widget.kgPractice ?? completedToday,
      history,
      () => start(inner, box.biggest),
      () {
        if (attempt == null || screen != Screen.home) return;
        setState(() {
          attempt = null;
          screen = Screen.settings;
        });
        save();
      },
      () => setState(() => screen = Screen.settings),
      () => setState(() => screen = Screen.history),
      kgPractice: widget.kgPractice,
      exit: kg ? exitKg : null,
      locked: widget.kgPractice == false && completedToday,
      shopping: !kg && widget.store is LocalData
          ? () async {
              final practice = await showModalBottomSheet<bool>(
                context: inner,
                builder: (ctx) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final free in [false, true])
                        ListTile(
                          title: Text(
                            free
                                ? 'Свободная тренировка'
                                : 'Ежедневная тренировка',
                          ),
                          onTap: () => Navigator.pop(ctx, free),
                        ),
                    ],
                  ),
                ),
              );
              if (practice != null && inner.mounted)
                await openPricePerKg(inner, practice: practice);
            }
          : null,
      search: !kg && widget.store is LocalData
          ? () => Navigator.of(inner).push(
              MaterialPageRoute(
                builder: (_) => SearchPage((widget.store as LocalData).search),
              ),
            )
          : null,
    ),
    Screen.settings => Settings(
      count,
      (value) {
        setState(() => count = value);
        save();
      },
      level,
      mode,
      display,
      (next) {
        setState(() => display = next);
        save();
      },
      (next) {
        setState(() => mode = next);
        save();
      },
      attempt != null,
      (value) {
        setState(() {
          level = value;
          if (!kg) screen = Screen.home;
        });
        save();
      },
      back,
      kgPractice: widget.kgPractice,
    ),
    Screen.countdown => Center(child: Text('$counter', style: type(112))),
    Screen.play when attempt!.onPaper => NotebookView(
      attempt!,
      input,
      pause,
      metrics!,
    ),
    Screen.play =>
      attempt!.reviewing
          ? Review(attempt!, input, pause)
          : Play(
              attempt!,
              mistake,
              input,
              pause,
              attempt!.handwritten && attempt!.correcting
                  ? DisplayMode.table
                  : display,
            ),
    Screen.history => History(
      history,
      (row) => setState(() {
        result = row;
        screen = Screen.result;
        fromHistory = true;
      }),
      back,
    ),
    Screen.result => Summary(result!, back, fromHistory),
  };

  @override
  Widget build(BuildContext context) => kg
      ? body()
      : MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'MindKata',
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: pine, primary: pine),
            scaffoldBackgroundColor: paper,
          ),
          home: body(),
        );
  Widget body() => PopScope(
    canPop: !kg && screen == Screen.home,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) {
        if (kg && screen == Screen.home) {
          exitKg();
        } else {
          back();
        }
      }
    },
    child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (failed)
              TextButton(
                onPressed: save,
                child: const Text('Не удалось сохранить. Повторить'),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1280),
                  child: LayoutBuilder(
                    builder: (inner, box) {
                      final view = page(inner, box);
                      if (screen == Screen.play && attempt!.onPaper)
                        return view;
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: view,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
