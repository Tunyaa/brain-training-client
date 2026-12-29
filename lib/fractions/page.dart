import '../percentages.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../hundred/attempt.dart';
import '../ink_reader.dart';
import '../session.dart';
import '../views.dart';
import 'math.dart';
import 'state.dart';

class FractionSettings extends StatefulWidget {
  const FractionSettings(this.data, this.free, {super.key});
  final FractionData data;
  final bool free;
  @override
  State<FractionSettings> createState() => _Settings();
}

class _Settings extends State<FractionSettings> {
  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final percent = d.kind is Percent;
    final locked = !widget.free && d.draft != null;
    Widget section<T>(
      String title,
      List<T> options,
      T selected,
      String Function(T) label,
      ValueChanged<T> change,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: type(18)),
        small,
        Wrap(
          spacing: 8,
          children: [
            for (final option in options)
              ChoiceChip(
                label: Text(label(option)),
                selected: option == selected,
                onSelected: locked
                    ? null
                    : (_) async {
                        if (option == AnswerMode.recognition &&
                            await showDialog<bool>(
                                  context: context,
                                  builder: (_) => const ModelSetup(),
                                ) !=
                                true)
                          return;
                        if (!mounted) return;
                        setState(() => change(option));
                        await d.save();
                      },
              ),
          ],
        ),
        gap,
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(d.kind.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (locked)
              const Text(
                'Чтобы изменить настройки, завершите или сбросьте начатую попытку.',
              ),
            section(
              'Уровень',
              [1, 2, 3],
              d.level,
              (n) => '  $n  ',
              (n) => d.level = n,
            ),
            if (widget.free)
              section(
                'Количество заданий',
                percent ? [5, 10, 20] : [5, 15, 30],
                d.count,
                (n) => '$n',
                (n) => d.count = n,
              )
            else ...[
              Text('${d.dailyCount} заданий ежедневно', style: type(16)),
              gap,
            ],
            section(
              'Показ заданий',
              DisplayMode.values,
              d.display,
              (v) => v.label,
              (v) => d.display = v,
            ),
            if (d.kind != Kind.compare)
              section(
                'Способ ответа',
                AnswerMode.values,
                d.mode,
                (v) => v.label,
                (v) => d.mode = v,
              )
            else
              const Text('Выберите знак   <   или   >'),
            if (percent) ...[
              Text(
                [
                  'Только целые числа',
                  'До одного знака после запятой',
                  'До двух знаков после запятой',
                ][d.level - 1],
              ),
              Text(
                'Если точная запись невозможна, допускается отклонение до ${[5, 3, 1][d.level - 1]}%.',
              ),
              if (d.level > 1)
                const Text('Можно использовать точку или запятую.'),
              if (d.kind == Percent.change)
                const Text(
                  'При уменьшении поставьте минус. При росте плюс необязателен.',
                ),
              if ((d.kind as Percent).unit.isNotEmpty)
                const Text('Знак % добавляется автоматически.'),
            ],
            if (!percent &&
                d.mode == AnswerMode.keyboard &&
                d.kind != Kind.compare)
              const Text(
                '«Цел.» или пробел отделяет целую часть. Нажмите / для перехода к знаменателю. Сократите дробь до конца и подтвердите ответ клавишей Enter или ✓.',
              ),
            if (!percent &&
                (d.mode == AnswerMode.recognition ||
                    d.mode == AnswerMode.handwriting))
              const Text(
                'Пишите число целиком. Сокращайте дробь до конца. Проведите дробную черту отдельным штрихом. Оставляйте небольшой зазор между цифрами.',
              ),
            gap,
            button('Готово', () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }
}

Widget number(String value, double size) {
  Widget digit(String s) =>
      Text(s.isEmpty ? '·' : s, style: type(size).copyWith(height: 1.08));
  final parts = value.split(' ');
  final pair = parts.last.split('/');
  return Semantics(
    label: value,
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (parts.length == 2) ...[
          digit(parts.first),
          const SizedBox(width: 4),
        ],
        if (pair.length == 1)
          digit(pair.first)
        else
          IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: digit(pair.first)),
                Container(
                  height: 2,
                  color: ink,
                  margin: const EdgeInsets.symmetric(vertical: 3),
                ),
                Center(child: digit(pair.last)),
              ],
            ),
          ),
      ],
    ),
  );
}

Widget equation(Json t, double size) => t['prompt'] != null
    ? Text(t['prompt'], style: type(size))
    : Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          number(t['left'], size),
          if (t['right'] != null) ...[
            Text('  ${t["op"]}  ', style: type(size)),
            number(t['right'], size),
          ],
        ],
      );

class FractionPage extends StatefulWidget {
  const FractionPage(this.data, this.session, {super.key});
  final FractionData data;
  final Session session;
  @override
  State<FractionPage> createState() => _Page();
}

class _Page extends State<FractionPage> with WidgetsBindingObserver {
  late final Run r;
  bool get percent => r.kind is Percent;
  String get unit => percent ? (r.kind as Percent).unit : '';
  Session get session => widget.session;
  final watch = Stopwatch();
  final focus = FocusNode();
  late ScrollController scroll;
  Timer? timer;
  int countdown = 3;
  bool paused = false, closing = false, failed = false;
  String hint = '';
  int get elapsed => r.elapsed + watch.elapsedMilliseconds;
  void stop() {
    watch.stop();
    r.elapsed = elapsed;
    watch.reset();
    if (scroll.hasClients) r.offset = scroll.offset;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    r = widget.data.begin(session.date);
    scroll = ScrollController(
      initialScrollOffset: r.offset,
      keepScrollOffset: false,
    );
    timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (mounted && watch.isRunning) setState(() {});
    });
    start();
  }

  Timer? countTimer;
  bool launched = false;
  String feedback = '';
  void start() {
    countdown = 3;
    countTimer?.cancel();
    countTimer = Timer.periodic(const Duration(milliseconds: 500), (t) {
      if (paused || closing) {
        t.cancel();
        return;
      }
      setState(() => countdown--);
      if (countdown > 0) return;
      t.cancel();
      reveal();
    });
  }

  void reveal() {
    if (!launched) {
      launched = true;
      session.reveal();
      if (r.auto) {
        for (final i in r.ids) {
          if (r.tasks[i]['ink'] != null && r.tasks[i]['read'] == null)
            recognize(i);
        }
      }
    }
    if (!r.ended) watch.start();
    persist();
    if (r.ended && !r.review) advance();
  }

  @override
  void dispose() {
    countTimer?.cancel();
    timer?.cancel();
    watch.stop();
    focus.dispose();
    scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) pause();
  }

  Future<void> persist() async {
    if (session.free || closing) return;
    r.elapsed = elapsed;
    watch.reset();
    try {
      await widget.data.save();
    } catch (_) {
      if (mounted && !closing) {
        stop();
        setState(() {
          failed = true;
          paused = true;
        });
      }
    }
  }

  void pause() {
    if (paused || closing) return;
    countTimer?.cancel();
    stop();
    setState(() => paused = true);
    persist();
  }

  void resume() {
    setState(() {
      paused = false;
      failed = false;
    });
    scroll.dispose();
    scroll = ScrollController(
      initialScrollOffset: r.offset,
      keepScrollOffset: false,
    );
    start();
  }

  Future<void> leave({bool reset = false}) async {
    if (closing) return;
    if ((session.free || reset) &&
        !await confirmExit(context, free: session.free))
      return;
    if (!mounted) return;
    closing = true;
    if (!session.free) {
      if (reset) widget.data.draft = null;
      try {
        await widget.data.save();
      } catch (_) {
        widget.data.draft = r;
        setState(() {
          closing = false;
          failed = true;
        });
        return;
      }
    }
    if (mounted) (reset ? session.discard : session.leave)();
  }

  Future<void> recognize(int i) async {
    var text = '?';
    try {
      text =
          await InkReader.channel
              .invokeMethod<String>(
                percent ? 'decimal' : 'fraction',
                r.tasks[i]['ink'],
              )
              .timeout(const Duration(seconds: 50)) ??
          '?';
    } catch (_) {}
    if (!mounted || closing) return;
    r.recognize(i, text);
    if (!paused && countdown == 0 && r.ended)
      advance();
    else
      persist();
  }

  void advance({bool confirmed = false}) {
    if (closing || paused) return;
    if (r.ended) {
      stop();
      r.settle(confirmed: confirmed);
      if (r.ids.isEmpty) {
        finish();
        return;
      }
      if (!r.ended) watch.start();
    }
    setState(() {});
    persist();
  }

  Future<void> finish() async {
    setState(() => closing = true);
    final result = r.result..['finished'] = DateTime.now().toIso8601String();
    try {
      await widget.data.save(result: result);
    } catch (_) {
      if (mounted)
        setState(() {
          closing = false;
          paused = true;
          failed = true;
        });
      return;
    }
    if (mounted) session.finish(result);
  }

  void submit([String? value]) {
    if (closing || paused || r.ended || countdown > 0) return;
    if (r.written && r.ink.isEmpty) return;
    final i = r.id;
    final answer = value ?? r.raw;
    final v = r.submit(answer);
    if (v.retryWithoutError) {
      setState(() => hint = v.label);
      return;
    }
    hint = '';
    feedback = v == Verdict.wrong ? 'Ошибка · № ${i + 1}' : '';
    if (r.auto) recognize(i);
    advance();
  }

  void input(String key) {
    if (r.ended ||
        paused ||
        closing ||
        countdown > 0 ||
        r.mode != AnswerMode.keyboard ||
        r.kind == Kind.compare)
      return;
    if (key == '✓') {
      submit();
      return;
    }
    var s = r.raw;
    if (key == '⌫') {
      if (s.isNotEmpty) s = s.substring(0, s.length - 1);
    } else if (percent) {
      if ((key == '−' || key == '-' || key == '+') &&
          r.kind == Percent.change) {
        final sign = key == '+' ? '+' : '−';
        final digits = s.replaceFirst(RegExp(r'^[+−]'), '');
        s = s.startsWith(sign) ? digits : '$sign$digits';
      } else if ((key == ',' || key == '.') &&
          r.level > 1 &&
          !s.contains(',')) {
        if (s.isEmpty || s == '−' || s == '+') s += '0';
        s += ',';
      } else if (RegExp(r'^[0-9]$').hasMatch(key) && s.length < 12) {
        s += key;
      } else {
        return;
      }
    } else if (key == 'Цел.') {
      if (!RegExp(r'^[0-9]+$').hasMatch(s)) return;
      s += ' ';
    } else if (key == '/') {
      if (s.isEmpty || s.endsWith(' ') || s.contains('/')) return;
      s += '/';
    } else if (RegExp(r'^[0-9]$').hasMatch(key) && s.length < 23) {
      s += key;
    } else {
      return;
    }
    setState(() {
      r.raw = s;
      hint = '';
    });
    persist();
  }

  KeyEventResult hardware(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent ||
        paused ||
        r.ended ||
        r.mode != AnswerMode.keyboard ||
        r.kind == Kind.compare)
      return KeyEventResult.ignored;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter)
      input('✓');
    else if (key == LogicalKeyboardKey.space)
      input('Цел.');
    else if (key == LogicalKeyboardKey.backspace)
      input('⌫');
    else if (RegExp(
      percent ? r'^[0-9.,+−-]$' : r'^[0-9/]$',
    ).hasMatch(e.character ?? ''))
      input(e.character!);
    else
      return KeyEventResult.ignored;
    return KeyEventResult.handled;
  }

  Widget grid() {
    final table = r.display == DisplayMode.table;
    final rows = table ? (r.ids.length + 1) ~/ 2 : r.ids.length;
    const height = 82.0;
    Widget cell(int j) {
      if (j >= r.ids.length) return const Spacer();
      final i = r.ids[j];
      final active = !r.sheet && r.pos == j;
      return Expanded(
        child: Container(
          height: height - 6,
          margin: const EdgeInsets.all(3),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: active ? mint : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: active ? Border.all(color: pine) : null,
          ),
          child: Row(
            children: [
              Text('${i + 1}', style: type(12, muted)),
              small,
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: equation(r.tasks[i], 22),
                  ),
                ),
              ),
              if (!r.sheet && j < r.pos)
                r.tasks[i]['error'] == true && !r.auto
                    ? const Icon(Icons.close, color: red, size: 16)
                    : const Icon(Icons.done, size: 14),
            ],
          ),
        ),
      );
    }

    if (!r.sheet) {
      final index = r.pos;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !scroll.hasClients ||
            r.ended ||
            r.pos != index ||
            paused)
          return;
        final target = (index % rows) * height;
        final p = scroll.position;
        if (target < p.pixels ||
            target + height > p.pixels + p.viewportDimension)
          scroll.jumpTo(target.clamp(0.0, p.maxScrollExtent));
      });
    }
    return ListView(
      controller: scroll,
      children: [
        for (int j = 0; j < rows; j++)
          Row(children: [cell(j), if (table) cell(j + rows)]),
        if (r.sheet) button('Готово', () => submit()),
      ],
    );
  }

  Widget controls() {
    if (r.written)
      return Row(
        children: [
          Expanded(
            child: WritingPad.fraction(r.ink, (key) {
              if (key == 'next') {
                submit();
              } else {
                persist();
              }
            }, key: ValueKey((r.round, r.pos))),
          ),
          if (unit.isNotEmpty) Text(unit, style: type(24)),
        ],
      );
    if (r.mode == AnswerMode.paper) return button('Далее', () => submit());
    if (r.kind == Kind.compare || r.mode == AnswerMode.choice) {
      final options = r.kind == Kind.compare
          ? ['<', '>']
          : List<String>.from(r.tasks[r.id]['choices']);
      return Row(
        children: [
          for (final option in options)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: SizedBox(
                  height: 84,
                  child: FilledButton.tonal(
                    onPressed: () => submit(option),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.all(6),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: number('$option$unit', 25),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }
    return Column(
      children: [
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: number(r.raw.isEmpty ? '□$unit' : '${r.raw}$unit', 24),
            ),
          ),
        ),
        if (hint.isNotEmpty)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(hint, style: type(15, red)),
          ),
        for (final row
            in percent
                ? [
                    ['1', '2', '3', '⌫'],
                    ['4', '5', '6', if (r.kind == Percent.change) '−'],
                    ['7', '8', '9', if (r.kind == Percent.change) '+'],
                    ['0', if (r.level > 1) ',', '✓'],
                  ]
                : [
                    ['1', '2', '3', '⌫'],
                    ['4', '5', '6', 'Цел.'],
                    ['7', '8', '9', '/'],
                    ['0', '✓'],
                  ])
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final k in row)
                  Expanded(
                    flex: k == '✓' ? 3 : 1,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: FilledButton(
                        onPressed: () => input(k),
                        style: FilledButton.styleFrom(
                          backgroundColor: k == '✓' ? pine : mint,
                          foregroundColor: k == '✓' ? Colors.white : ink,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(k, style: TextStyle(fontSize: 21)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget review() {
    return Column(
      children: [
        Text(
          r.auto ? 'Проверьте распознавание' : 'Сверьте ответы',
          style: type(21),
        ),
        Text(
          r.auto
              ? 'Нажмите на запись, если написали верно.'
              : 'Нажмите на задание, чтобы отметить ошибку.',
          textAlign: TextAlign.center,
        ),
        Expanded(
          child: ListView(
            controller: scroll,
            children: [
              for (final i in r.ids.where(r.needsReview)) reviewRow(i),
            ],
          ),
        ),
        button('Подтвердить', () => advance(confirmed: true)),
      ],
    );
  }

  Widget reviewRow(int i) {
    final t = r.tasks[i];
    final marked = t['error'] == true || t['fix'] == true;
    final v = r.auto ? r.verdict(i, t['read']) : Verdict.correct;
    return Card(
      color: marked ? const Color(0xffffeee3) : mint,
      child: InkWell(
        onTap: () {
          setState(() => r.toggle(i));
          persist();
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Text('№ ${i + 1}'),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          if (percent)
                            Text(t['solution'], style: type(20))
                          else
                            equation(t, 20),
                          if (!percent) ...[
                            const Text('   =   '),
                            number(t['answer'], 20),
                            if (mixedForm(t['answer']) case final mixed?) ...[
                              const Text('   =   '),
                              number(mixed, 20),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (t['range'] != null)
                Text(t['range'], style: type(16), textAlign: TextAlign.center),
              if (r.written)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    SizedBox(
                      width: 120,
                      height: 78,
                      child: CustomPaint(
                        painter: StrokePainter(drawing(t['ink']), fitInk: true),
                      ),
                    ),
                    if (r.auto)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: number('${t["read"]}$unit', 20),
                        ),
                      ),
                  ],
                ),
              Text(
                marked
                    ? (t['fix'] == true
                          ? (v == Verdict.wrong ? 'Исправить запись' : v.label)
                          : 'Ошибка')
                    : 'Правильно',
                style: type(16, marked ? red : pine),
              ),
              if (t['fix'] == true) const Text('Переписать без ошибки'),
              if (r.auto)
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () {
                        setState(() {
                          t['fix'] = true;
                          t['error'] = false;
                        });
                        persist();
                      },
                      child: const Text('Переписать'),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          t['fix'] = false;
                          t['error'] = true;
                        });
                        persist();
                      },
                      child: const Text('Моя ошибка'),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          t['fix'] = false;
                          t['error'] = false;
                        });
                        persist();
                      },
                      child: const Text('Написано верно'),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget body() {
    if (closing) return const Center(child: CircularProgressIndicator());
    if (paused)
      return Column(
        children: [
          if (failed) const Text('Не удалось сохранить. Повторите попытку.'),
          Expanded(
            child: pausedSession(
              session,
              resume,
              () => leave(),
              () => leave(reset: true),
            ),
          ),
        ],
      );
    if (countdown > 0)
      return Center(child: Text('$countdown', style: type(84)));
    if (r.review) return review();
    if (r.ended) return const Center(child: Text('Проверяем почерк…'));
    final single = r.display == DisplayMode.single;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                r.sheet
                    ? 'Решите в тетради'
                    : r.round == 0
                    ? '${r.pos + 1} из ${r.ids.length}'
                    : 'Повтор · № ${r.id + 1}   (${r.pos + 1}/${r.ids.length})',
                style: type(16),
              ),
            ),
            Text(clock(elapsed), style: type(18)),
          ],
        ),
        if (feedback.isNotEmpty)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              feedback,
              style: type(15, feedback.startsWith('Ошибка') ? red : pine),
            ),
          ),
        small,
        Expanded(
          flex: r.written ? 5 : 4,
          child: single
              ? Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: equation(r.tasks[r.id], 42),
                  ),
                )
              : grid(),
        ),
        if (!r.sheet) ...[
          small,
          if (r.written ||
              r.mode == AnswerMode.keyboard && r.kind != Kind.compare)
            Expanded(flex: r.written ? 4 : 7, child: controls())
          else
            controls(),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !paused) pause();
    },
    child: Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(r.kind.title, style: type(18), maxLines: 2),
        actions: [
          if (!paused && !closing)
            IconButton(
              tooltip: 'Пауза',
              onPressed: pause,
              icon: const Icon(Icons.pause_circle_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Focus(
                focusNode: focus,
                autofocus: true,
                onKeyEvent: hardware,
                child: body(),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
