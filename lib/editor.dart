import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'exercises.dart';
import 'program.dart';
import 'views.dart';

String quantity(int n) =>
    '$n ${n == 1
        ? "упражнение"
        : n >= 2 && n <= 4
        ? "упражнения"
        : "упражнений"}';

class Editor extends StatefulWidget {
  const Editor(this.program, {super.key});
  final Program program;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  late final rows = List.of(widget.program.future);
  bool standard = false, saving = false;
  bool get changed =>
      !listEquals(rows, widget.program.future) ||
      standard && widget.program.custom != null;
  void close() => Navigator.pop(context);
  Future<void> save() async {
    if (saving || !catalog.valid(rows)) return;
    saving = true;
    try {
      if (changed) await widget.program.edit(standard ? null : rows);
      if (mounted) close();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить программу')),
        );
    } finally {
      saving = false;
    }
  }

  Future<void> back() async {
    if (!changed) {
      close();
      return;
    }
    final answer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Сохранить изменения?'),
        actions: [
          TextButton(
            onPressed: rows.isEmpty ? null : () => Navigator.pop(ctx, true),
            child: const Text('Сохранить'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Не сохранять'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
        ],
      ),
    );
    if (!mounted || answer == null) return;
    if (answer) {
      await save();
    } else {
      close();
    }
  }

  Future<void> add() async {
    final items = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(builder: (_) => Picker(rows)),
    );
    if (mounted && items != null)
      setState(() {
        standard = false;
        rows.addAll(items);
      });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !changed,
    onPopInvokedWithResult: (p, _) {
      if (!p) back();
    },
    child: Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: back),
        title: const Text('Настройка программы'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(quantity(rows.length), style: type(20, pine)),
              if (widget.program.started)
                const Text('Изменения вступят в силу завтра'),
              gap,
              Expanded(
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  itemCount: rows.length,
                  onReorder: (i, j) => setState(() {
                    standard = false;
                    rows.insert(j > i ? j - 1 : j, rows.removeAt(i));
                  }),
                  itemBuilder: (_, i) => ListTile(
                    key: ValueKey('$i-${rows[i]}'),
                    contentPadding: EdgeInsets.zero,
                    leading: ReorderableDragStartListener(
                      index: i,
                      child: const SizedBox.square(
                        dimension: 44,
                        child: Icon(Icons.menu, color: pine),
                      ),
                    ),
                    title: Text(label(rows[i]), style: type(17)),
                    trailing: IconButton(
                      tooltip: 'Удалить',
                      icon: const Icon(Icons.remove_circle_outline, color: red),
                      onPressed: () => setState(() {
                        standard = false;
                        rows.removeAt(i);
                      }),
                    ),
                  ),
                  footer: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      gap,
                      OutlinedButton.icon(
                        onPressed: catalog.valid([...rows, '?']) ? add : null,
                        icon: const Icon(Icons.add),
                        label: const Text('Добавить упражнение'),
                      ),
                      gap,
                      const Text(
                        'Перетащите строки, чтобы изменить порядок',
                        textAlign: TextAlign.center,
                      ),
                      gap,
                      TextButton(
                        onPressed: () => setState(() {
                          standard = true;
                          rows
                            ..clear()
                            ..addAll(catalog.standard);
                        }),
                        child: const Text('Восстановить стандартную программу'),
                      ),
                    ],
                  ),
                ),
              ),
              FilledButton(
                onPressed: rows.isEmpty ? null : save,
                child: const Text('Сохранить'),
              ),
              TextButton(onPressed: close, child: const Text('Отмена')),
            ],
          ),
        ),
      ),
    ),
  );
}

class Picker extends StatefulWidget {
  const Picker(this.rows, {super.key});
  final List<String> rows;
  @override
  State<Picker> createState() => _PickerState();
}

class _PickerState extends State<Picker> {
  final selected = <String>[];
  bool available(String r) => catalog.valid([...widget.rows, r]);
  Widget option(String r) {
    final i = selected.indexOf(r);
    return CheckboxListTile(
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(
        r.startsWith('?') && r != '?' ? 'Случайное из категории' : label(r),
      ),
      value: i >= 0,
      secondary: i < 0 ? null : Text('${i + 1}', style: type(18, pine)),
      onChanged: i < 0 && !catalog.valid([...widget.rows, ...selected, r])
          ? null
          : (_) => setState(() {
              if (i < 0) {
                selected.add(r);
              } else {
                selected.removeAt(i);
              }
            }),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Добавить упражнения')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              children: [
                option('?'),
                for (final c in catalog.categories.values.toSet())
                  if (available('?$c'))
                    ExpansionTile(
                      title: Text(c, style: type(18)),
                      children: [
                        option('?$c'),
                        for (final id in exercises.keys)
                          if (exercises[id]!.group == c && available(id))
                            option(id),
                      ],
                    ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(context, selected),
                child: Text('Добавить (${selected.length})'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
