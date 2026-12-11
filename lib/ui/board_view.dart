import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

IconData itemIcon(ItemType t) => switch (t) {
      ItemType.teleport => Icons.swap_horiz,
      ItemType.fighter => Icons.flight,
      ItemType.medkit => Icons.medical_services_outlined,
      ItemType.dice => Icons.casino_outlined,
      ItemType.shield => Icons.shield_outlined,
    };

/// Плитка клетки, повторяющая значки с физической карты.
class TileGlyph extends StatelessWidget {
  const TileGlyph({
    super.key,
    required this.type,
    this.compact = false,
    this.onTap,
  });

  final TileType type;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final negative = type == TileType.minus1 || type == TileType.minus2;
    final bg = negative
        ? const Color(0xFFE7D2C4)
        : type == TileType.empty
            ? Pal.paper
            : Pal.paperLight;

    Widget icon;
    switch (type) {
      case TileType.plus1:
      case TileType.plus2:
      case TileType.minus1:
      case TileType.minus2:
        final d = type.pointsDelta;
        icon = Text(
          d > 0 ? '+$d' : '−${d.abs()}',
          style: TextStyle(
            fontFamily: 'Oswald',
            fontSize: compact ? 22 : 30,
            fontWeight: FontWeight.w700,
            color: negative ? Pal.accent : Pal.good,
            height: 1,
          ),
        );
      case TileType.item:
        icon = Icon(Icons.card_giftcard, size: compact ? 24 : 32);
      case TileType.damage:
        icon = Icon(Icons.heart_broken,
            size: compact ? 24 : 32, color: Pal.accent);
      case TileType.chest:
        icon = Icon(Icons.inventory_2_outlined,
            size: compact ? 24 : 32, color: Pal.gold);
      case TileType.empty:
        icon = Icon(Icons.more_horiz, size: compact ? 24 : 32, color: Pal.inkSoft);
    }

    final body = Container(
      padding: EdgeInsets.symmetric(vertical: compact ? 5 : 10, horizontal: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Pal.ink, width: 2),
        boxShadow: onTap == null || compact
            ? null
            : const [BoxShadow(color: Pal.ink, offset: Offset(2, 2))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          SizedBox(height: compact ? 1 : 4),
          Text(
            type.label,
            style: TextStyle(
              fontFamily: 'Oswald',
              fontSize: compact ? 10.5 : 12.5,
              letterSpacing: 0.6,
              color: Pal.ink,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return body;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: body,
    );
  }
}

/// Полноэкранная карта с приближением.
void showBoardMap(BuildContext context) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('КАРТА')),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 6,
                  boundaryMargin: const EdgeInsets.all(40),
                  child: Center(
                    child: RotatedBox(
                      quarterTurns: MediaQuery.of(context).orientation ==
                              Orientation.portrait
                          ? 1
                          : 0,
                      child: Image.asset('assets/images/board.png',
                          fit: BoxFit.contain),
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Щипком можно приблизить. Номера в кружках — точки появления сундука.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Pal.inkSoft, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
