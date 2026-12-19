import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../logic/engine.dart';

const kLight = Color(0xFFEEEED2);
const kDark = Color(0xFF769656);

/// Клетки, на которые может пойти фигура с [sq].
Set<String> legalTargets(ch.Chess g, String sq) =>
    g.generate_moves({'square': sq}).map((m) => m.toAlgebraic).toSet();

class BoardView extends StatelessWidget {
  final ch.Chess game;
  final bool flipped;
  final String? selected;
  final Set<String> targets;
  final Set<String> lastMove;
  final Set<String> hint;
  final String? error;
  final List<String>? arrow; // [откуда, куда]
  final void Function(String square) onTap;

  const BoardView({
    super.key,
    required this.game,
    required this.onTap,
    this.flipped = false,
    this.selected,
    this.targets = const {},
    this.lastMove = const {},
    this.hint = const {},
    this.error,
    this.arrow,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFF3E5A2B), width: 2),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                for (var r = 0; r < 8; r++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var c = 0; c < 8; c++)
                          Expanded(child: _square(r, c)),
                      ],
                    ),
                  ),
              ],
            ),
            if (arrow != null)
              IgnorePointer(
                child: CustomPaint(painter: _ArrowPainter(arrow!, flipped)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _square(int r, int c) {
    final file = flipped ? 7 - c : c;
    final rank = flipped ? r : 7 - r;
    final sq = '${'abcdefgh'[file]}${rank + 1}';
    final dark = (file + rank) % 2 == 0;
    var color = dark ? kDark : kLight;
    if (lastMove.contains(sq)) {
      color = Color.alphaBlend(const Color(0x80F6F669), color);
    }
    if (hint.contains(sq)) {
      color = Color.alphaBlend(const Color(0xB03D8BFF), color);
    }
    if (selected == sq) {
      color = Color.alphaBlend(const Color(0xA0FFD54F), color);
    }
    if (error == sq) {
      color = Color.alphaBlend(const Color(0xC0E53935), color);
    }
    final piece = game.get(sq);
    final txt = dark ? kLight : kDark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(sq),
      child: Container(
        color: color,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (piece != null)
              Padding(
                padding: const EdgeInsets.all(1),
                child: SvgPicture.asset(
                  'assets/pieces/${piece.color == ch.Color.WHITE ? 'w' : 'b'}${piece.type.name.toUpperCase()}.svg',
                ),
              ),
            if (targets.contains(sq))
              Center(
                child: FractionallySizedBox(
                  widthFactor: piece == null ? 0.3 : 0.9,
                  heightFactor: piece == null ? 0.3 : 0.9,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: piece == null
                          ? const Color(0x66000000)
                          : null,
                      border: piece == null
                          ? null
                          : Border.all(color: const Color(0x66000000), width: 3),
                    ),
                  ),
                ),
              ),
            if (c == 0)
              Positioned(
                left: 2,
                top: 1,
                child: Text('${rank + 1}',
                    style: TextStyle(fontSize: 9, color: txt, fontWeight: FontWeight.bold)),
              ),
            if (r == 7)
              Positioned(
                right: 2,
                bottom: 0,
                child: Text('abcdefgh'[file],
                    style: TextStyle(fontSize: 9, color: txt, fontWeight: FontWeight.bold)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Общая логика выбора фигуры и хода касанием.
mixin BoardTapper<T extends StatefulWidget> on State<T> {
  ch.Chess get game;
  String? selected;
  Set<String> targets = {};

  bool get canMove;

  /// Вызывается, когда игрок выбрал ход.
  void onUserMove(ch.Move move);

  void handleTap(String sq) {
    if (!canMove) return;
    if (selected != null && targets.contains(sq)) {
      final m = moveFromSquares(game, selected!, sq);
      selected = null;
      targets = {};
      if (m != null) onUserMove(m);
      return;
    }
    final p = game.get(sq);
    if (p != null && p.color == game.turn) {
      setState(() {
        selected = sq;
        targets = legalTargets(game, sq);
      });
    } else {
      setState(() {
        selected = null;
        targets = {};
      });
    }
  }
}

class _ArrowPainter extends CustomPainter {
  final List<String> a;
  final bool flipped;
  _ArrowPainter(this.a, this.flipped);

  Offset _c(String sq, double cell) {
    final f = 'abcdefgh'.indexOf(sq[0]);
    final r = int.parse(sq[1]) - 1;
    final col = flipped ? 7 - f : f;
    final row = flipped ? r : 7 - r;
    return Offset((col + 0.5) * cell, (row + 0.5) * cell);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    final p1 = _c(a[0], cell), p2 = _c(a[1], cell);
    final d = p2 - p1;
    final len = d.distance;
    if (len == 0) return;
    final u = d / len;
    final n = Offset(-u.dy, u.dx);
    final w = cell * 0.13, head = cell * 0.42;
    final tip = p2 - u * (cell * 0.12);
    final base = tip - u * head;
    final path = Path()
      ..moveTo(p1.dx + n.dx * w, p1.dy + n.dy * w)
      ..lineTo(base.dx + n.dx * w, base.dy + n.dy * w)
      ..lineTo(base.dx + n.dx * w * 2.3, base.dy + n.dy * w * 2.3)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(base.dx - n.dx * w * 2.3, base.dy - n.dy * w * 2.3)
      ..lineTo(base.dx - n.dx * w, base.dy - n.dy * w)
      ..lineTo(p1.dx - n.dx * w, p1.dy - n.dy * w)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xCC1565C0));
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter o) =>
      o.a[0] != a[0] || o.a[1] != a[1] || o.flipped != flipped;
}
