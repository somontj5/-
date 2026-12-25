import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'phases.dart' show TileButton;

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppController>().settings;
    final points = [
      for (var i = 0; i < 4; i++) '${i + 1} место: ${s.pointsForPlace(i)}'
    ].join(', ');

    return GameScaffold(
      appBar: AppBar(title: const Text('Правила')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _Block('Что это', [
              'Игра-ходилка с подвижными играми на одном телефоне. Поле, '
                  'фишки, кубик и карточки есть в приложении. Можно и по-старому: '
                  'выключите «Поле и карточки в игре» перед партией и играйте '
                  'на бумажной карте.',
            ]),
            _Block('Цель', [
              'Первым открыть ${s.chestsToWin} ${_chests(s.chestsToWin)}. '
                  'Сундук стоит ${s.chestCost} очков («ключей»), очки тратятся '
                  'при открытии.',
            ]),
            _Block('Раунд', [
              '1. Каждый по очереди бросает кубик и нажимает на одну из '
                  'подсвеченных клеток. На развилке путь выбираете сами, '
                  'разворачиваться посреди хода нельзя.',
              '2. Действие клетки срабатывает само. На бумажной карте: на '
                  'экране «Ходы» нажмите на игрока, потом на иконку клетки.',
              '3. Кто сходил последним, становится «водой» в следующей игре.',
              '4. Колесо выбирает подвижную игру.',
              '5. После игры отметьте, кто какое место занял. Очки: $points.',
              '6. Последнее место теряет 1 жизнь.',
              '7. Лучшие ${s.cardWinners} получают карточку.',
            ]),
            _Block('Карточки', [
              for (final c in CardType.values) '${c.title}. ${c.rule}',
              'Разыграть карточку можно только в свой ход. Карточку дают '
                  'клетка с подарком и хорошее место в игре.',
            ]),
            const _Block('Сундук на поле', [
              'Сундук стоит на одной из шести точек, она подсвечена жёлтым. '
                  'Дойдите до неё и откройте, после этого сундук переедет.',
            ]),
            _Block('Жизни', [
              'У каждого по ${s.maxLives} жизни. На нуле игрока «убивают»: '
                  'фишка идёт на чекпоинт, жизни возвращаются до '
                  '${s.respawnLives}.',
            ]),
            const SizedBox(height: 4),
            const Heading('Иконки для бумажной карты', size: 17),
            const SizedBox(height: 6),
            Panel(
              child: Column(
                children: [
                  for (final t in TileType.values)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 96,
                            height: 70,
                            child: TileButton(
                                type: t,
                                chestCost: s.chestCost,
                                onTap: null,
                                enabled: true),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(t.legend(s.chestCost))),
                        ],
                      ),
                    ),
                ],
              ),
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
            Heading(title, size: 17),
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
