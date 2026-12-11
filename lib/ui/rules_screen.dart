import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'board_view.dart';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppController>().settings;
    final points = [
      for (var i = 0; i < 4; i++) '${i + 1} место — ${s.pointsForPlace(i)}'
    ].join(', ');

    return Scaffold(
      appBar: AppBar(title: const Text('ПРАВИЛА')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Block('Цель', [
              'Первым открыть ${s.chestsToWin} '
                  '${_chests(s.chestsToWin)}. Сундук открывается за очки — '
                  'это «ключи». Очки тратятся при открытии.',
            ]),
            _Block('Раунд', [
              '1. Каждый ходит по карте: бросает кубик, идёт по клеткам и '
                  'выполняет эффект клетки. Если встал на сундук и хватает '
                  'очков — открывает.',
              '2. Кто сходил последним, становится «водой» в следующей игре.',
              '3. Колесо фортуны выбирает подвижную игру.',
              '4. После игры выбираете, кто какое место занял.',
              '5. Очки: $points. Последнее место теряет 1 жизнь.',
              '6. Лучшие ${s.itemWinners} получают случайный предмет.',
            ]),
            _Block('Жизни', [
              'У каждого по ${s.maxLives} жизни. Жизнь теряется за последнее '
                  'место, клетку урона и предмет «Истребитель». На нуле игрока '
                  'убивают: его фишка переносится на чекпоинт, жизни '
                  'восстанавливаются до ${s.respawnLives}'
                  '${s.loseItemsOnDeath ? ', предметы сгорают' : ''}.',
            ]),
            const SizedBox(height: 4),
            const Heading('Клетки карты', size: 17, color: Pal.accent),
            const SizedBox(height: 6),
            Panel(
              child: Column(
                children: [
                  for (final t in TileType.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          SizedBox(
                              width: 70,
                              child: TileGlyph(type: t, compact: true)),
                          const SizedBox(width: 12),
                          Expanded(child: Text(t.legend)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Heading('Предметы', size: 17, color: Pal.accent),
            const SizedBox(height: 6),
            Panel(
              child: Column(
                children: [
                  for (final it in ItemType.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(itemIcon(it), size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Heading(it.title, size: 16),
                                Text(it.rule),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => showBoardMap(context),
              icon: const Icon(Icons.map_outlined),
              label: const Text('ПОКАЗАТЬ КАРТУ'),
            ),
          ],
        ),
      ),
    );
  }

  static String _chests(int n) {
    final m10 = n % 10, m100 = n % 100;
    if (m10 == 1 && m100 != 11) return 'сундук';
    if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return 'сундука';
    return 'сундуков';
  }
}

class _Block extends StatelessWidget {
  const _Block(this.title, this.lines);
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Heading(title, size: 17, color: Pal.accent),
            const SizedBox(height: 6),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < lines.length; i++)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                      child: Text(lines[i]),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}
