/// Нарисованная карта на весь экран. Клетки — часть картинки; поверх неё
/// лежат только клад, подсказки пути и фишки.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../art/stickman.dart';
import '../models/board.dart';
import '../models/models.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'fx.dart';
import 'items.dart';

/// Где на картинке лежат клетки и как картинка встаёт на экран.
class MapGeometry {
  MapGeometry._(this.image);

  static const aspect = 2400 / 1029;
  static const _left = 362 / 1568, _stepX = 95.33 / 1568;
  static const _top = 61 / 672, _stepY = 91.83 / 672;

  /// Ширина поля клеток относительно ширины картинки.
  static const _board = 9 * _stepX + 80 / 1568;

  /// Сколько места остаётся сбоку от поля, когда картинка на весь экран.
  static double spare(Size screen) =>
      (screen.width - max(screen.width, screen.height * aspect) * _board) / 2;

  /// Картинка заполняет экран, но поле не заезжает под боковые панели.
  factory MapGeometry(Size screen, double panel) {
    final cover = max(screen.width, screen.height * aspect);
    final w = min(cover, (screen.width - 2 * panel) / _board);
    return MapGeometry._(
      Rect.fromCenter(
        center: screen.center(Offset.zero),
        width: w,
        // на 16:9 чуть тянем по высоте (не больше 15%), чтобы не было полос
        height: min(w / aspect * 1.15, max(screen.height, w / aspect)),
      ),
    );
  }

  final Rect image;

  /// Расстояние между соседними клетками по горизонтали.
  double get step => image.width * _stepX;

  /// Точка в координатах сетки (можно дробные).
  Offset at(double x, double y) => Offset(
    image.left + image.width * (_left + _stepX * x),
    image.top + image.height * (_top + _stepY * y),
  );

  Offset node(int id) =>
      at(Board.nodes[id].x.toDouble(), Board.nodes[id].y.toDouble());

  Rect grid(double x0, double y0, double x1, double y1) =>
      Rect.fromPoints(at(x0, y0), at(x1, y1));
}

class MapView extends StatefulWidget {
  const MapView({
    super.key,
    required this.geo,
    required this.match,
    required this.options,
    required this.finishes,
    required this.cost,
    required this.onStep,
  });

  final MapGeometry geo;
  final Match match;

  /// Клетки, куда можно шагнуть (показываем только на развилке).
  final List<int> options;
  final Set<int> finishes;
  final int cost;
  final ValueChanged<int> onStep;

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    value: 0.5,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (noMotion(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final geo = widget.geo;
    final m = widget.match;
    final s = geo.step;
    final fork = widget.options.length > 1;
    final treasure = geo.node(Board.chestNode(m.chestNo));
    final spots = _spots();
    // кто ниже на экране — тот ближе; ходящий поверх всех
    final order = [...m.players]
      ..sort((a, b) {
        if (a.id == m.current.id) return 1;
        if (b.id == m.current.id) return -1;
        return spots[a.id]!.$1.dy.compareTo(spots[b.id]!.$1.dy);
      });

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // на планшетах (16:10, 4:3) вокруг карты — она же, притушенная
        Positioned.fill(
          child: RepaintBoundary(
            child: Image(
              image: mapImage,
              fit: BoxFit.cover,
              color: Colors.black.withValues(alpha: 0.35),
              colorBlendMode: BlendMode.srcATop,
            ),
          ),
        ),
        Positioned.fromRect(
          rect: geo.image,
          child: const RepaintBoundary(
            child: Image(image: mapImage, fit: BoxFit.fill),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _Marks(
                  _pulse,
                  geo,
                  treasure,
                  fork ? widget.options : const [],
                  fork ? widget.finishes : const {},
                ),
              ),
            ),
          ),
        ),
        _Treasure(
          key: ValueKey('treasure-${m.chestNo}'),
          center: treasure,
          size: s * 0.95,
          cost: widget.cost,
          pulse: _pulse,
        ),
        for (final p in order)
          _Token(
            key: ValueKey('token-${p.id}'),
            feet: spots[p.id]!.$1,
            height: spots[p.id]!.$2,
            color: p.color,
            active: p.id == m.current.id,
            stepsLeft: p.id == m.current.id && m.walking ? m.stepsLeft : null,
          ),
        if (fork)
          for (final id in widget.options)
            Positioned(
              key: ValueKey('cell-$id'),
              left: geo.node(id).dx - s / 2,
              top: geo.node(id).dy - s / 2,
              width: s,
              height: s,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onStep(id),
              ),
            ),
      ],
    );
  }

  /// Где стоят ноги каждой фишки и какого она роста: все, кто на одной
  /// клетке, помещаются внутри неё.
  Map<String, (Offset, double)> _spots() {
    final geo = widget.geo;
    final s = geo.step;
    final out = <String, (Offset, double)>{};
    final byCell = <int, List<Player>>{};
    for (final p in widget.match.players) {
      byCell.putIfAbsent(p.position, () => []).add(p);
    }
    for (final entry in byCell.entries) {
      final here = entry.value;
      final n = here.length;
      final perRow = n <= 2 ? n : (n <= 4 ? 2 : 3);
      final rows = (n / perRow).ceil();
      final h = s * (n == 1 ? 0.9 : (n == 2 ? 0.76 : 0.62));
      final gapX = s * (perRow == 3 ? 0.30 : 0.40);
      const rowStep = 0.36;
      final center = geo.node(entry.key);
      for (var i = 0; i < n; i++) {
        final row = i ~/ perRow;
        final inRow = min(perRow, n - row * perRow);
        final col = i - row * perRow;
        final dx = (col - (inRow - 1) / 2) * gapX;
        final block = h + (rows - 1) * s * rowStep;
        final dy = -block / 2 + h + row * s * rowStep;
        out[here[i].id] = (center + Offset(dx, dy), h);
      }
    }
    return out;
  }
}

/// Кольца на развилке, точки «где можно закончить» и свечение под кладом.
class _Marks extends CustomPainter {
  _Marks(this.pulse, this.geo, this.treasure, this.options, this.finishes)
    : super(repaint: pulse);
  final Animation<double> pulse;
  final MapGeometry geo;
  final Offset treasure;
  final List<int> options;
  final Set<int> finishes;

  @override
  void paint(Canvas canvas, Size size) {
    final v = pulse.value;
    final s = geo.step;
    canvas.drawCircle(
      treasure,
      s * (0.5 + 0.12 * v),
      Paint()..color = Pal.gold.withValues(alpha: 0.45 + 0.3 * v),
    );
    for (final id in finishes) {
      final c = geo.node(id) + Offset(s * 0.3, -s * 0.3);
      canvas.drawCircle(c, s * 0.12, Paint()..color = Pal.ink);
      canvas.drawCircle(c, s * 0.08, Paint()..color = Colors.white);
    }
    final ring = Paint()..style = PaintingStyle.stroke;
    for (final id in options) {
      final c = geo.node(id);
      final r = s * (0.46 + 0.08 * v);
      canvas.drawCircle(
        c,
        r,
        ring
          ..strokeWidth = s * 0.16
          ..color = Pal.ink,
      );
      canvas.drawCircle(
        c,
        r,
        ring
          ..strokeWidth = s * 0.09
          ..color = Color.lerp(Colors.white, Pal.gold, v)!,
      );
    }
  }

  @override
  bool shouldRepaint(_Marks old) => true;
}

/// Клад падает на новую точку и мягко покачивается.
class _Treasure extends StatelessWidget {
  const _Treasure({
    super.key,
    required this.center,
    required this.size,
    required this.cost,
    required this.pulse,
  });
  final Offset center;
  final double size;
  final int cost;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) => Positioned(
    left: center.dx - size / 2,
    top: center.dy - size * 0.65,
    width: size,
    child: IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: noMotion(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.bounceOut,
        builder: (_, t, child) => Transform.translate(
          offset: Offset(0, -(1 - t) * size * 3),
          child: child,
        ),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: pulse,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, -pulse.value * size * 0.1),
              child: child,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ItemImage.chest(size: size),
                FittedBox(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: Pal.ink,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.vpn_key, size: 11, color: Pal.gold),
                        Text(
                          ' $cost',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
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

/// Фишка: при каждой смене места перепрыгивает туда дугой.
class _Token extends StatefulWidget {
  const _Token({
    super.key,
    required this.feet,
    required this.height,
    required this.color,
    required this.active,
    required this.stepsLeft,
  });
  final Offset feet;
  final double height;
  final int color;
  final bool active;
  final int? stepsLeft;

  @override
  State<_Token> createState() => _TokenState();
}

class _TokenState extends State<_Token> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late Offset _from = widget.feet;

  Offset get _now => Offset.lerp(_from, _to, _c.value)!;
  late Offset _to = widget.feet;

  @override
  void didUpdateWidget(_Token old) {
    super.didUpdateWidget(old);
    if (_to == widget.feet) return;
    _from = _now;
    _to = widget.feet;
    if (noMotion(context)) {
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final piece = IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(h, h),
          painter: _Piece(Color(widget.color), widget.active, widget.stepsLeft),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _c,
      child: piece,
      builder: (_, child) {
        final at = _now;
        final jump = sin(_c.value * pi) * h * 0.45;
        return Positioned(
          left: at.dx - h / 2,
          top: at.dy - h * 0.95 - jump,
          child: child!,
        );
      },
    );
  }
}

class _Piece extends CustomPainter {
  _Piece(this.color, this.active, this.stepsLeft);
  final Color color;
  final bool active;
  final int? stepsLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final feet = Offset(size.width / 2, h * 0.95);
    final base = Rect.fromCenter(
      center: feet,
      width: h * 0.56,
      height: h * 0.18,
    );
    canvas.drawOval(
      base,
      Paint()..color = active ? Colors.white : const Color(0x77000000),
    );
    drawStickman(
      canvas,
      feet,
      h * 0.94,
      color,
      pose: active ? Pose.cheer : Pose.stand,
    );
    if (!active) return;
    final top = Offset(size.width / 2, -h * 0.2);
    final n = stepsLeft;
    if (n != null && n > 0) {
      // сколько шагов осталось
      canvas.drawCircle(top, h * 0.21, Paint()..color = Pal.ink);
      canvas.drawCircle(top, h * 0.17, Paint()..color = Pal.gold);
      final tp = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: '$n',
          style: TextStyle(
            fontFamily: titleFont,
            fontSize: h * 0.26,
            color: Pal.ink,
          ),
        ),
      )..layout();
      tp.paint(canvas, top - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    } else {
      final mark = Path()
        ..moveTo(top.dx - h * 0.18, top.dy - h * 0.1)
        ..lineTo(top.dx + h * 0.18, top.dy - h * 0.1)
        ..lineTo(top.dx, top.dy + h * 0.14)
        ..close();
      canvas.drawPath(mark, Paint()..color = Pal.gold);
      canvas.drawPath(
        mark,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Pal.ink,
      );
    }
  }

  @override
  bool shouldRepaint(_Piece old) =>
      old.color != color || old.active != active || old.stepsLeft != stepsLeft;
}
