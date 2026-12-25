import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../art/stickman.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'setup_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));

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
                            pose: [Pose.cheer, Pose.run, Pose.jump, Pose.aim][i]),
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
                        BigButton('Продолжить',
                            color: const Color(0xFF2DB85A),
                            icon: Icons.play_arrow,
                            onTap: ctrl.resumeMatch),
                        const SizedBox(height: 14),
                      ],
                      BigButton('Большая игра',
                          icon: Icons.map,
                          size: 20,
                          onTap: () => open(const SetupScreen(board: true))),
                      const SizedBox(height: 14),
                      BigButton('Мини-игры',
                          color: const Color(0xFF2F7DF6),
                          icon: Icons.sports_esports,
                          size: 20,
                          onTap: () => open(const SetupScreen(board: false))),
                      const SizedBox(height: 14),
                      BigButton('Правила',
                          color: const Color(0xFF9B5DE5),
                          icon: Icons.help,
                          onTap: () => showRules(context)),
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
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Правила'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Text(
            'Большая игра: по очереди бросайте кубик и жмите на подсвеченную клетку. '
            'После всех ходов — мини-игра. Очки за места: '
            '${s.placePoints.take(4).join(' / ')}. Последнее место теряет жизнь, '
            'двое лучших берут карточку.\n\n'
            'Сундук стоит ${s.chestCost} очков. Побеждает тот, кто первым откроет '
            'нужное число сундуков.\n\n'
            'Карточки:\n'
            '${CardType.values.map((c) => '• ${c.title}: ${c.rule}').join('\n')}\n\n'
            'Мини-игры: у каждого своя кнопка в углу экрана.',
          ),
        ),
      ),
      actions: [BigButton('Понятно', onTap: () => Navigator.pop(ctx))],
    ),
  );
}
