import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../main.dart' show progress, puzzles;
import 'ai_screen.dart';
import 'line_screen.dart';
import 'theme.dart';

/// Вкладка «Прогресс»: что выучено, что пора повторить, сброс.
class ProgressTab extends StatelessWidget {
  const ProgressTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([progress, puzzles]),
      builder: (context, _) {
        final due = progress.dueLines;
        int total(LineKind k) => allLines.where((l) => l.kind == k).length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            _row('Дебюты', progress.learnedOf(LineKind.opening),
                total(LineKind.opening), C.green),
            const SizedBox(height: 8),
            _row('Ловушки', progress.learnedOf(LineKind.trap),
                total(LineKind.trap), C.gold),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: C.surface, borderRadius: BorderRadius.circular(12)),
              child: Text(
                  'Задачи: рейтинг ${puzzles.rating.round()} · '
                  'решено ${puzzles.solvedTotal} · ошибок ${puzzles.failedTotal}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 8),
            Material(
              color: C.surface,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                leading: const Icon(Icons.auto_awesome, color: C.gold),
                title: const Text('Комментарии ИИ',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AiScreen())),
              ),
            ),
            const SizedBox(height: 18),
            Text(due.isEmpty ? 'Повторять пока нечего.' : 'Пора повторить',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            for (final l in due)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule, color: C.gold),
                title: Text(l.title),
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => TrainScreen(line: l))),
              ),
            const SizedBox(height: 28),
            TextButton.icon(
              icon: const Icon(Icons.delete_outline, color: C.sub),
              label: const Text('Сбросить весь прогресс',
                  style: TextStyle(color: C.sub)),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Сбросить прогресс?'),
                    content: const Text(
                        'Все серии и выученные линии будут обнулены.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: const Text('Нет')),
                      TextButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: const Text('Сбросить',
                              style: TextStyle(color: C.red))),
                    ],
                  ),
                );
                if (ok == true) progress.reset();
              },
            ),
          ],
        );
      },
    );
  }

  Widget _row(String name, int n, int total, Color c) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: C.surface, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$name: $n из $total выучено',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: total == 0 ? 0 : n / total,
                minHeight: 8,
                backgroundColor: C.surface2,
                color: c),
          ),
        ]),
      );
}
