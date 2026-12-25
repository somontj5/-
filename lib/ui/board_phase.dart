import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'board_view.dart';
import 'dice.dart';
import 'phases.dart' show pickPlayer;

/// Ход по полю на экране: кубик, выбор клетки, карточки, сундук.
class DigitalBoardPhase extends StatelessWidget {
  const DigitalBoardPhase({super.key, required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = match;
    final p = m.current;
    final dice = m.dice;
    final last = m.turn == m.order.length - 1 && p.extraTurns == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.all(12),
          borderColor: Color(p.color),
          borderWidth: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PlayerDot(color: p.color, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Heading('Ходит ${p.name}', size: 19)),
                  if (p.shield)
                    const Icon(Icons.shield, color: Pal.accent, size: 20),
                  if (dice != null)
                    for (final v in dice)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: RollingDice(value: v, size: 42),
                      ),
                ],
              ),
              const SizedBox(height: 8),
              if (m.event != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(m.event!),
                ),
              if (ctrl.canOpenBoardChest)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FilledButton.icon(
                    style: gameButtonStyle(const Color(0xFFD99100)),
                    onPressed: ctrl.openBoardChest,
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: Text('Открыть сундук за ${ctrl.chestCost}'),
                  ),
                ),
              if (dice == null)
                FilledButton.icon(
                  onPressed: ctrl.rollMove,
                  icon: const Icon(Icons.casino_outlined),
                  label: const Text('Бросить кубик'),
                )
              else if (!m.moved)
                const Text('Нажмите на подсвеченную клетку.',
                    style: TextStyle(
                        color: Pal.accent, fontWeight: FontWeight.w700))
              else
                FilledButton.icon(
                  onPressed: ctrl.endTurn,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(p.extraTurns > 0
                      ? 'Ходить ещё раз'
                      : last
                          ? 'Все сходили, к колесу'
                          : 'Передать ход'),
                ),
              if (p.cards.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in CardType.values)
                      if (p.cards.contains(c))
                        ActionChip(
                          avatar: Icon(cardIcon(c), size: 18),
                          label: Text(
                              '${c.title} ×${p.cards.where((e) => e == c).length}'),
                          onPressed: ctrl.canUseCard(c)
                              ? () => _play(context, c)
                              : null,
                        ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        BoardView(
          match: m,
          targets: ctrl.moveTargets,
          onTap: ctrl.moveTo,
        ),
      ],
    );
  }

  Future<void> _play(BuildContext context, CardType card) async {
    final ctrl = context.read<AppController>();
    final me = match.current.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(card.title),
        content: Text(card.rule),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Разыграть')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    String? target;
    if (card.needsTarget) {
      target = await pickPlayer(
          context, ctrl.match!.players.where((p) => p.id != me).toList(),
          title: 'На кого');
      if (target == null) return;
    }
    ctrl.useCard(card, targetId: target);
  }
}

IconData cardIcon(CardType c) => switch (c) {
      CardType.teleport => Icons.swap_horiz,
      CardType.fighter => Icons.flight,
      CardType.medkit => Icons.medical_services_outlined,
      CardType.dice => Icons.casino_outlined,
      CardType.shield => Icons.shield_outlined,
    };
