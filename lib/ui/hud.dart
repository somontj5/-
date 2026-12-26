/// Табличка игрока у края экрана: жизни, ключи, клады и сундучок.
library;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'items.dart';

class PlayerPanel extends StatelessWidget {
  const PlayerPanel({
    super.key,
    required this.player,
    required this.settings,
    required this.active,
    required this.alignment,
  });

  final Player player;
  final Settings settings;
  final bool active;

  /// Угол экрана, к которому прижата табличка.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final p = player;
    final color = Color(p.color);
    return Align(
      alignment: alignment,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: GestureDetector(
          key: ValueKey('panel-${p.id}'),
          onTap: () => showBag(context, p.id),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 164,
            decoration: BoxDecoration(
              color: active ? const Color(0xFFFFF0B8) : Pal.paper,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: active ? Pal.gold : Pal.ink,
                width: active ? 4 : 2,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Stickman(color: p.color, size: 26),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      if (p.shield)
                        const Icon(Icons.shield, size: 18, color: Colors.white),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 3, 6, 0),
                  child: Row(
                    children: [
                      for (var i = 0; i < settings.maxLives; i++)
                        Icon(
                          i < p.lives ? Icons.favorite : Icons.favorite_border,
                          size: 20,
                          color: Pal.danger,
                        ),
                      const Spacer(),
                      const Icon(
                        Icons.vpn_key,
                        size: 17,
                        color: Color(0xFFD99100),
                      ),
                      const SizedBox(width: 2),
                      Text('${p.points}', style: const TextStyle(fontSize: 17)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      const Text('Клады', style: TextStyle(fontSize: 11)),
                      const Spacer(),
                      for (var i = 0; i < settings.chestsToWin; i++)
                        Opacity(
                          opacity: i < p.chests ? 1 : 0.22,
                          child: const ItemImage.chest(size: 22),
                        ),
                    ],
                  ),
                ),
                Container(
                  margin: const EdgeInsets.all(4),
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFF8A5A2B),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [for (final c in CardType.values) _slot(c)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// У каждого предмета своё место в сундучке.
  Widget _slot(CardType card) {
    final n = player.cards.where((c) => c == card).length;
    return SizedBox(
      width: 28,
      height: 30,
      child: Stack(
        children: [
          Center(
            child: Opacity(
              opacity: n > 0 ? 1 : 0.18,
              child: ItemImage(card, size: 27),
            ),
          ),
          if (n > 1)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: Pal.ink,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '$n',
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
