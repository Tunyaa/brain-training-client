import 'percentages.dart';
import 'fractions/math.dart';
import 'fractions/page.dart';
import 'buy_page.dart';
import 'buy_settings.dart';
import 'package:flutter/material.dart';
import 'hundred/attempt.dart';
import 'main.dart' show Training;
import 'program.dart';
import 'search_page.dart';
import 'session.dart';
import 'storage.dart';
import 'views.dart';

class Exercise {
  const Exercise(
    this.title,
    this.group,
    this.icon,
    this.subtitle,
    this.history,
    this.play,
    this.settings, {
    this.levelOffset = 0,
  });
  final String title, group;
  final IconData icon;
  final int levelOffset;
  final String Function(LocalData, bool) subtitle;
  final List<Json> Function(LocalData) history;
  final Widget Function(LocalData, Session) play;
  final Widget Function(LocalData, bool) settings;
}

final exercises = <String, Exercise>{
  arithmetic: Exercise(
    '100 примеров',
    'Арифметика',
    Icons.calculate_outlined,
    (d, free) {
      final a = d.draft;
      final n = a?.tasks.length ?? (free ? d.count : 100);
      final progress = a == null || a.onPaper
          ? ''
          : ' · ${a.submitted.clamp(0, n)}/$n';
      return '${free ? "$n примеров · " : ""}Уровень ${(a?.level ?? d.level).index + 1}$progress';
    },
    (d) => d.history,
    (d, s) => Training(
      d,
      d.level,
      d.draft,
      d.history,
      count: s.free ? d.count : 100,
      mode: d.mode,
      display: d.display,
      session: s,
    ),
    (d, free) => ArithmeticSettings(d, free),
    levelOffset: 1,
  ),
  price: Exercise(
    'Расчёт стоимости килограмма',
    'Покупки',
    Icons.scale_outlined,
    (data, free) {
      final d = data.kg;
      final a = d.draft;
      final n = a?.tasks.length ?? (free ? d.count : 10);
      final progress = a == null || a.onPaper
          ? ''
          : ' · ${a.submitted.clamp(0, n)}/$n';
      return 'Уровень ${(a?.level ?? d.level).index + 1} · $n заданий$progress';
    },
    (d) => d.kg.history,
    (data, s) {
      final d = data.kg;
      return Training(
        d,
        d.level,
        d.draft,
        d.history,
        count: s.free ? d.count : 10,
        mode: d.mode,
        display: d.display,
        session: s,
        kilograms: true,
      );
    },
    (d, free) => ArithmeticSettings(d.kg, free, kilograms: true),
    levelOffset: 1,
  ),
  'best-buy': Exercise(
    'Сравнение выгодности покупки',
    'Покупки',
    Icons.shopping_bag_outlined,
    (d, free) {
      final a = free ? null : d.buy.dailyDraft;
      final level = free ? d.buy.freeLevel : a?.level ?? d.buy.dailyLevel;
      return 'Уровень $level · ${free ? d.buy.length : 10} сравнений${a == null ? "" : " · ${a.done}/10"}';
    },
    (d) => d.buy.history,
    (d, s) => BuyPage(d.buy, session: s),
    (d, free) => BuySettings(d.buy, free),
  ),
  digits: Exercise(
    'Поиск цифр',
    'Внимание',
    Icons.grid_view_rounded,
    (d, _) => 'Уровень ${d.search.draft?.level ?? d.search.level}',
    (d) => d.search.history,
    (d, s) => SearchPage(d.search, session: s),
    (d, _) => Scaffold(
      appBar: AppBar(title: const Text('Поиск цифр')),
      body: Builder(
        builder: (context) => ListView(
          children: [
            for (var i = 1; i <= 3; i++)
              ListTile(
                title: Text('Уровень $i'),
                subtitle: Text(['5 × 6', '7 × 9', '8 × 12'][i - 1]),
                trailing: i == d.search.level ? const Icon(Icons.check) : null,
                onTap: () async {
                  d.search.level = i;
                  await d.search.save();
                  if (context.mounted) Navigator.pop(context);
                },
              ),
          ],
        ),
      ),
    ),
  ),
  for (final k in Percent.values)
    k.id: Exercise(
      k.title,
      'Проценты',
      Icons.percent_rounded,
      (data, free) {
        final d = data.percentages[k]!;
        final a = free ? null : d.draft;
        final n = free ? d.count : d.dailyCount;
        return 'Уровень ${a?.level ?? d.level} · $n примеров${a == null ? "" : " · ${a.round == 0 ? a.pos : n - a.ids.length}/$n"}';
      },
      (d) => d.percentages[k]!.history,
      (d, s) => FractionPage(d.percentages[k]!, s),
      (d, free) => FractionSettings(d.percentages[k]!, free),
    ),
  for (final k in Kind.values)
    k.id: Exercise(
      k.title,
      'Дроби',
      Icons.horizontal_rule_rounded,
      (data, free) {
        final d = data.fractions[k]!;
        final a = free ? null : d.draft;
        return 'Уровень ${a?.level ?? d.level} · ${free ? d.count : 15} заданий${a == null ? "" : " · ${a.round == 0 ? a.pos : 15 - a.ids.length}/15"}';
      },
      (d) => d.fractions[k]!.history,
      (d, s) => FractionPage(d.fractions[k]!, s),
      (d, free) => FractionSettings(d.fractions[k]!, free),
    ),
};
final catalog = Catalog(exercises.map((id, e) => MapEntry(id, e.group)));
String label(String rule) =>
    exercises[rule]?.title ??
    (rule == '?' ? 'Случайное упражнение' : 'Случайное · ${rule.substring(1)}');

class ArithmeticSettings extends StatefulWidget {
  const ArithmeticSettings(
    this.data,
    this.free, {
    this.kilograms = false,
    super.key,
  });
  final TrainingData data;
  final bool kilograms;
  final bool free;
  @override
  State<ArithmeticSettings> createState() => _ArithmeticSettingsState();
}

class _ArithmeticSettingsState extends State<ArithmeticSettings> {
  TrainingData get d => widget.data;
  late var count = widget.free
      ? d.count
      : widget.kilograms
      ? 10
      : 100;
  late var level = d.level;
  late var mode = d.mode;
  late var display = d.display;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: Settings(
              count,
              (v) => setState(() => count = v),
              level,
              mode,
              display,
              (v) => setState(() => display = v),
              (v) => setState(() => mode = v),
              d.draft != null,
              (v) => setState(() => level = v),
              () => Navigator.pop(context),
              fixed: !widget.free,
              kilograms: widget.kilograms,
            ),
          ),
          FilledButton(
            onPressed: () async {
              await d.save(
                level,
                d.draft,
                count: count,
                mode: mode,
                display: display,
              );
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Сохранить'),
          ),
          small,
        ],
      ),
    ),
  );
}
