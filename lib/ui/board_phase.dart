import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/board.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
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
          borderWidth: 2,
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
                        child: DiceFace(value: v, size: 34),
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
                    style: FilledButton.styleFrom(backgroundColor: Pal.gold),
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

/// Поле. На телефоне карта повёрнута: 7 клеток в ширину, 10 в высоту.
class BoardView extends StatelessWidget {
  const BoardView(
      {super.key,
      required this.match,
      required this.targets,
      required this.onTap});

  final Match match;
  final Set<int> targets;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth / Board.rows;
      final h = w * 0.84;
      return SizedBox(
        width: box.maxWidth,
        height: h * Board.columns,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _Roads(w, h))),
            for (final n in Board.nodes)
              Positioned(
                left: n.y * w,
                top: n.x * h,
                width: w,
                height: h,
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: _cell(n, w),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _cell(BoardNode n, double w) {
    final active = n.chestNo == match.chestNo;
    final target = targets.contains(n.id);
    final here = match.players.where((p) => p.position == n.id).toList();
    final (Color bg, Color fg, IconData? icon, String text) = switch (n.cell) {
      Cell.start => (Pal.paperLight, Pal.ink, Icons.flag, ''),
      Cell.checkpoint => (Pal.accentSoft, Pal.accent, Icons.outlined_flag, ''),
      Cell.empty => (Pal.paperLight, Pal.ink, null, ''),
      Cell.plus1 => (Pal.goodSoft, Pal.good, null, '+1'),
      Cell.plus2 => (Pal.goodSoft, Pal.good, null, '+2'),
      Cell.minus1 => (Pal.dangerSoft, Pal.danger, null, '−1'),
      Cell.minus2 => (Pal.dangerSoft, Pal.danger, null, '−2'),
      Cell.card => (Pal.accentSoft, Pal.accent, Icons.card_giftcard, ''),
      Cell.damage => (Pal.dangerSoft, Pal.danger, Icons.heart_broken, ''),
      Cell.chest => active
          ? (const Color(0xFFFFD36B), Pal.ink, Icons.inventory_2, '${n.chestNo}')
          : (Pal.paperDark, Pal.inkSoft, Icons.inventory_2_outlined,
              '${n.chestNo}'),
    };
    // до трёх фишек в ряд, остальные переносятся во второй
    final dot = w * (here.length > 2 ? 0.24 : 0.32);

    return Material(
      key: ValueKey('cell-${n.id}'),
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
            color: target ? Pal.accent : Pal.line, width: target ? 3 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: target ? () => onTap(n.id) : null,
        child: Stack(
          alignment: Alignment.center,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) Icon(icon, size: w * 0.34, color: fg),
                  if (text.isNotEmpty)
                    Text(text,
                        style: TextStyle(
                            color: fg,
                            fontSize: w * (icon == null ? 0.34 : 0.2),
                            fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            if (here.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 1,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (final p in here)
                      Container(
                        width: dot,
                        height: dot,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Color(p.color),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: p.id == match.current.id
                                  ? Pal.ink
                                  : Colors.white,
                              width: p.id == match.current.id ? 2 : 1),
                        ),
                        child: Text(
                          '${match.players.indexOf(p) + 1}',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: dot * 0.55,
                              height: 1,
                              fontWeight: FontWeight.w800),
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
}

class _Roads extends CustomPainter {
  _Roads(this.w, this.h);
  final double w;
  final double h;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Pal.line
      ..strokeWidth = 8;
    Offset center(BoardNode n) => Offset((n.y + .5) * w, (n.x + .5) * h);
    for (final a in Board.nodes) {
      for (final b in Board.links[a.id]) {
        if (b > a.id) {
          canvas.drawLine(center(a), center(Board.nodes[b]), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Roads old) => old.w != w || old.h != h;
}
