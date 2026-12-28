import 'package:flutter/material.dart';
import 'best_buy.dart';
import 'shopping.dart';

class BuySettings extends StatefulWidget {
  const BuySettings(this.data, this.free, {super.key});
  final BuyData data;
  final bool free;
  @override
  State<BuySettings> createState() => _BuySettingsState();
}

class _BuySettingsState extends State<BuySettings> {
  late int level = widget.free ? widget.data.freeLevel : widget.data.dailyLevel;
  late int count = widget.data.length;
  bool saving = false;
  Future<void> commit() async {
    final d = widget.data;
    setState(() => saving = true);
    final old = (d.freeLevel, d.dailyLevel, d.length);
    if (widget.free) {
      d.freeLevel = level;
      d.length = count;
    } else {
      d.dailyLevel = level;
    }
    try {
      await d.save();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      d.freeLevel = old.$1;
      d.dailyLevel = old.$2;
      d.length = old.$3;
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось сохранить настройки')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Покупки')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Сравнение выгодности покупки',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          const Text('Выберите упаковку с самой низкой ценой за килограмм.'),
          for (int n = 1; n <= 3; n++)
            ListTile(
              title: Text('Уровень $n'),
              subtitle: Text(['2 упаковки', '3 упаковки', '4 упаковки'][n - 1]),
              trailing: level == n ? const Icon(Icons.check) : null,
              onTap: saving ? null : () => setState(() => level = n),
            ),
          if (!widget.free && widget.data.dailyDraft != null)
            const Text('Новый уровень применится со следующей попытки.'),
          const SizedBox(height: 16),
          if (widget.free) ...[
            const Text('Количество сравнений'),
            Wrap(
              spacing: 8,
              children: [
                for (final n in shoppingLengths)
                  ChoiceChip(
                    label: Text('$n'),
                    selected: count == n,
                    onSelected: saving
                        ? null
                        : (_) => setState(() => count = n),
                  ),
              ],
            ),
          ] else
            const Text('10 сравнений'),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: saving ? null : commit,
            child: const Text('Сохранить'),
          ),
        ],
      ),
    ),
  );
}
