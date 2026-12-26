import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../art/stickman.dart';
import '../models/games.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'items.dart';
import 'setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();

    return Backdrop(
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              child: Column(
                children: [
                  const TitleText('1234', size: 90, color: Pal.gold),
                  const TitleText('СТИКМЕН ПАТИ', size: 30),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 4; i++)
                        Stickman(
                          color: Pal.playerColors[i],
                          size: 90,
                          pose: [
                            Pose.cheer,
                            Pose.run,
                            Pose.jump,
                            Pose.cheer,
                          ][i],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: SizedBox(
                  width: 280,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (ctrl.match != null) ...[
                        BigButton(
                          'Продолжить',
                          color: const Color(0xFF2DB85A),
                          icon: Icons.play_arrow,
                          onTap: ctrl.resumeMatch,
                        ),
                        const SizedBox(height: 14),
                      ],
                      BigButton(
                        'Новая игра',
                        icon: Icons.map,
                        size: 22,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SetupScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      BigButton(
                        'Правила',
                        color: const Color(0xFF9B5DE5),
                        icon: Icons.help,
                        onTap: () => showRules(context),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void showRules(BuildContext context) {
  final s = context.read<AppController>().settings;
  const head = TextStyle(fontSize: 17);
  const body = TextStyle(fontSize: 13);
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Правила'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ход: при желании возьмите предмет из сундучка, бросьте '
                'кубик. Фишка идёт сама, на развилке путь выбираете вы. '
                'Назад идти нельзя — ни в этот ход, ни в следующий.\n'
                'Клад: стоит на одной из точек 1-6. Пройдите через неё с '
                '${s.chestCost} ключами и откройте — клад переедет в другое '
                'место. Побеждает тот, кто откроет ${s.chestsToWin}.\n'
                'Когда все сходили, выпадает игра. Ключи за места: '
                '${s.placePoints.take(4).join(' / ')}. Лучшие места (до '
                '${s.cardWinners}) получают предмет, последнее теряет '
                'жизнь.\n'
                'Без жизней фишка уходит на чекпоинт и теряет предметы.',
                style: body,
              ),
              const SizedBox(height: 12),
              const Text('Предметы', style: head),
              for (final c in CardType.values)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      ItemImage(c, size: 36),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('${c.title}. ${c.rule}', style: body),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              const Text('Игры', style: head),
              for (final g in liveGames)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('${g.name}. ${g.rules}', style: body),
                ),
            ],
          ),
        ),
      ),
      actions: [BigButton('Понятно', onTap: () => Navigator.pop(ctx))],
    ),
  );
}
