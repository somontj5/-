/// Поле с фишками. Клетки статичны, фишки прыгают по клеткам, а подсветка
/// рисуется отдельным слоем, чтобы анимация не перерисовывала всё поле.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../models/board.dart';
import '../models/models.dart';
import '../sfx.dart';
import '../art/stickman.dart';
import '../theme.dart';
import 'fx.dart';

/// Поле 10 × 7: занимает всё отведённое место.
class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.match,
    required this.targets,
    required this.onTap,
  });

  final Match match;
  final Set<int> targets;
  final ValueChanged<int> onTap;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  /// Где фишки стояли и какой был бросок: модель меняется на месте.
  final Map<String, int> _at = {};
  final Map<String, List<int>> _paths = {};
  int _steps = 0;

  @override
  void initState() {
    super.initState();
    for (final p in widget.match.players) {
      _at[p.id] = p.position;
      _paths[p.id] = [p.position];
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final m = widget.match;
    for (final p in m.players) {
      final from = _at[p.id] ?? p.position;
      if (from != p.position) {
        final walked = p.id == m.current.id && m.moved
            ? Board.path(from, p.position, _steps)
            : null;
        // телепорт, смерть и отмена — один длинный прыжок
        _paths[p.id] = walked ?? [from, p.position];
        _at[p.id] = p.position;
      }
    }
    _steps = m.dice?.fold<int>(0, (a, b) => a + b) ?? 0;

    if (widget.targets.isNotEmpty && !noMotion(context)) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 1;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth / Board.columns;
        final h = box.maxHeight / Board.rows;
        Offset corner(int id) =>
            Offset(Board.nodes[id].x * w, Board.nodes[id].y * h);

        // фишки мелкие: все четыре встают в клетке в ряд, не перекрываясь
        final slot = w * 0.23;
        final man = min(h * 0.46, slot * 1.35);
        final spots = <String, Offset>{};
        for (final p in match.players) {
          final here =
              match.players.where((q) => q.position == p.position).toList();
          final i = here.indexOf(p);
          spots[p.id] = Offset(
            w / 2 + (i - (here.length - 1) / 2) * slot - man / 2,
            h - man - 4,
          );
        }
        // ходящий рисуется поверх остальных
        final order = [...match.players]
          ..sort(
            (a, b) =>
                (a.id == match.current.id ? 1 : 0) -
                (b.id == match.current.id ? 1 : 0),
          );

        return SizedBox(
          width: box.maxWidth,
          height: box.maxHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(painter: _Roads(w, h)),
                      ),
                      for (final n in Board.nodes)
                        Positioned(
                          left: n.x * w,
                          top: n.y * h,
                          width: w,
                          height: h,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: _cell(n, min(w, h * 1.3)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _Glow(
                        _pulse,
                        w,
                        h,
                        widget.targets,
                        Board.chestNode(match.chestNo),
                      ),
                    ),
                  ),
                ),
              ),
              for (final p in order)
                _Token(
                  key: ValueKey('token-${p.id}'),
                  path: _paths[p.id]!,
                  corner: corner,
                  spot: spots[p.id]!,
                  size: man,
                  color: p.color,
                  active: p.id == match.current.id,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _cell(BoardNode n, double w) {
    final active = n.chestNo == widget.match.chestNo;
    final target = widget.targets.contains(n.id);
    const blank = Color(0xFFF2C879);
    final (Color bg, IconData? icon, String text) = switch (n.cell) {
      Cell.start => (const Color(0xFF2FAE5B), Icons.flag, ''),
      Cell.checkpoint => (const Color(0xFF1C9BD1), Icons.outlined_flag, ''),
      Cell.empty => (blank, null, ''),
      Cell.plus1 => (const Color(0xFF2FAE5B), null, '+1'),
      Cell.plus2 => (const Color(0xFF1F9150), null, '+2'),
      Cell.minus1 => (const Color(0xFFE2673D), null, '-1'),
      Cell.minus2 => (const Color(0xFFC94A2C), null, '-2'),
      Cell.card => (const Color(0xFFB04FD0), Icons.card_giftcard, ''),
      Cell.damage => (const Color(0xFFD93654), Icons.heart_broken, ''),
      Cell.chest =>
        active
            ? (Pal.gold, Icons.inventory_2, '${n.chestNo}')
            : (const Color(0xFF8A6A45), Icons.inventory_2_outlined, '${n.chestNo}'),
    };
    final fg = n.cell == Cell.chest && active ? Pal.ink : Colors.white;
    final radius = BorderRadius.circular(12);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(color: shade(bg, 0.5), offset: const Offset(0, 3)),
        ],
      ),
      child: Material(
        key: ValueKey('cell-${n.id}'),
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: Pal.ink, width: 2),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: target ? () => widget.onTap(n.id) : null,
          child: FractionallySizedBox(
            alignment: Alignment.topCenter,
            heightFactor: 0.56,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) Icon(icon, size: w * 0.36, color: fg),
                  if (text.isNotEmpty)
                    Text(
                      text,
                      style: TextStyle(
                        fontFamily: titleFont,
                        color: fg,
                        fontSize: w * (icon == null ? 0.36 : 0.28),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Фишка: проходит путь по клеткам, подпрыгивая на каждом шаге.
class _Token extends StatefulWidget {
  const _Token({
    super.key,
    required this.path,
    required this.corner,
    required this.spot,
    required this.size,
    required this.color,
    required this.active,
  });

  final List<int> path;
  final Offset Function(int node) corner;
  final Offset spot;
  final double size;
  final int color;
  final bool active;

  @override
  State<_Token> createState() => _TokenState();
}

class _TokenState extends State<_Token> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    value: 1,
  )..addListener(_stepSound);
  int _step = 0;

  void _stepSound() {
    final step = (_c.value * (widget.path.length - 1)).floor();
    if (step > _step) Sfx.play('step');
    _step = step;
  }

  @override
  void didUpdateWidget(_Token old) {
    super.didUpdateWidget(old);
    if (identical(old.path, widget.path)) return;
    if (noMotion(context)) {
      _c.value = 1;
      return;
    }
    final steps = widget.path.length - 1;
    _c.duration = Duration(
      milliseconds: steps == 1 ? 450 : min(230 * steps, 2000),
    );
    _step = 0;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = widget.size;
    final piece = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(dot),
        painter: _Piece(Color(widget.color), widget.active),
      ),
    );

    return AnimatedBuilder(
      animation: _c,
      child: IgnorePointer(child: piece),
      builder: (_, child) {
        final path = widget.path;
        var at = widget.corner(path.last);
        var jump = 0.0;
        if (_c.value < 1 && path.length > 1) {
          final x = _c.value * (path.length - 1);
          final i = x.floor();
          at = Offset.lerp(
            widget.corner(path[i]),
            widget.corner(path[i + 1]),
            x - i,
          )!;
          jump = sin((x - i) * pi) * dot * 0.8;
        }
        return Positioned(
          left: at.dx + widget.spot.dx,
          top: at.dy + widget.spot.dy - jump,
          child: child!,
        );
      },
    );
  }
}

/// Пульсирующие рамки доступных клеток и свечение активного сундука.
class _Glow extends CustomPainter {
  _Glow(this.pulse, this.w, this.h, this.targets, this.chest)
    : super(repaint: pulse);
  final Animation<double> pulse;
  final double w;
  final double h;
  final Set<int> targets;
  final int chest;

  @override
  void paint(Canvas canvas, Size size) {
    final v = pulse.value;
    RRect cell(int id, double grow) {
      final n = Board.nodes[id];
      return RRect.fromRectAndRadius(
        Rect.fromLTWH(n.x * w, n.y * h, w, h).deflate(3 - grow),
        const Radius.circular(12),
      );
    }

    final ring = Paint()..style = PaintingStyle.stroke;
    canvas.drawRRect(
      cell(chest, 2),
      ring
        ..strokeWidth = 2
        ..color = Pal.gold.withValues(alpha: 0.4 + 0.6 * v),
    );
    for (final id in targets) {
      canvas.drawRRect(
        cell(id, v * 2),
        ring
          ..strokeWidth = 3 + v * 1.5
          ..color = Colors.white.withValues(alpha: 0.6 + 0.4 * v),
      );
    }
  }

  @override
  bool shouldRepaint(_Glow old) =>
      old.w != w || old.chest != chest || old.targets != targets;
}

class _Roads extends CustomPainter {
  _Roads(this.w, this.h);
  final double w;
  final double h;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF8A5A2B)
      ..strokeWidth = 14;
    Offset center(BoardNode n) => Offset((n.x + .5) * w, (n.y + .5) * h);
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

class _Piece extends CustomPainter {
  _Piece(this.color, this.active);
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final feet = Offset(size.width / 2, size.height * 0.95);
    canvas.drawOval(
        Rect.fromCenter(
            center: feet, width: size.width * 0.6, height: size.height * 0.16),
        Paint()..color = active ? Colors.white : const Color(0x55000000));
    drawStickman(canvas, feet, size.height * 0.92, color,
        pose: active ? Pose.cheer : Pose.stand);
    if (active) {
      // жёлтый указатель над тем, кто ходит
      final mark = Path()
        ..moveTo(size.width * 0.32, -size.height * 0.3)
        ..lineTo(size.width * 0.68, -size.height * 0.3)
        ..lineTo(size.width * 0.5, -size.height * 0.04)
        ..close();
      canvas.drawPath(mark, Paint()..color = Pal.gold);
      canvas.drawPath(
          mark,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = Pal.ink);
    }
  }

  @override
  bool shouldRepaint(_Piece old) => old.color != color || old.active != active;
}
