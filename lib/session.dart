import 'package:flutter/material.dart';
import 'hundred/attempt.dart';

class Session {
  const Session(this.date, this.reveal, this.finish, this.leave, this.discard);
  final String? date;
  bool get free => date == null;
  final VoidCallback reveal, leave, discard;
  final ValueChanged<Json> finish;
}

Future<bool> confirmExit(BuildContext context, {bool free = true}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(free ? 'Выйти из упражнения?' : 'Сбросить попытку?'),
        content: const Text('Прогресс этой попытки будет потерян.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(free ? 'Остаться' : 'Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(free ? 'Выйти' : 'Сбросить попытку'),
          ),
        ],
      ),
    ) ??
    false;

Widget pausedSession(
  Session session,
  VoidCallback resume,
  VoidCallback leave,
  VoidCallback discard,
) => Center(
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('Пауза', style: TextStyle(fontSize: 26)),
      const SizedBox(height: 24),
      FilledButton(onPressed: resume, child: const Text('Продолжить')),
      TextButton(
        onPressed: leave,
        child: Text(session.free ? 'Выйти' : 'К программе'),
      ),
      if (!session.free)
        TextButton(onPressed: discard, child: const Text('Сбросить попытку')),
    ],
  ),
);
