import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

/// Колесо фортуны. Победитель выбирается заранее, а затем колесо
/// прокручивается так, чтобы остановиться ровно на нём.
class FortuneWheel extends StatefulWidget {
  const FortuneWheel({
    super.key,
    required this.games,
    required this.onResult,
    this.enabled = true,
  });

  final List<MiniGame> games;
  final ValueChanged<MiniGame> onResult;
  final bool enabled;

  @override
  State<FortuneWheel> createState() => FortuneWheelState();
}

class FortuneWheelState extends State<FortuneWheel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  final _rng = Random();
  double _from = 0;
  double _to = 0;
  double _rest = 0;

  double get _angle => _c.isAnimating
      ? _from + (_to - _from) * Curves.easeOutQuart.transform(_c.value)
      : _rest;
  bool spinning = false;
  int? _picked;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 5200))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          spinning = false;
          _rest = _to;
          final i = _picked;
          if (i != null && i < widget.games.length) {
            widget.onResult(widget.games[i]);
          }
          if (mounted) setState(() {});
        }
      });
  }

  @override
  void didUpdateWidget(covariant FortuneWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!spinning && oldWidget.games.length != widget.games.length) {
      _rest = 0;
      _picked = null;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void spin() {
    final n = widget.games.length;
    if (spinning || n == 0) return;
    final pick = _rng.nextInt(n);
    final slice = 2 * pi / n;
    // Сектор i занимает [i*slice - pi/2 ... ], указатель сверху (-pi/2).
    // Чтобы центр сектора оказался под указателем, нужен поворот:
    final centerOffset = (pick + 0.5) * slice;
    // небольшой случайный сдвиг внутри сектора, чтобы не вставало ровно по центру
    final jitter = (_rng.nextDouble() - 0.5) * slice * 0.6;
    final base = -centerOffset + jitter;
    final turns = 5 + _rng.nextInt(3);
    var target = base - 2 * pi * turns;
    // всегда крутим в одну сторону дальше текущего угла
    while (target > _angle - 2 * pi * 4) {
      target -= 2 * pi;
    }
    setState(() {
      _picked = pick;
      _from = _angle;
      _to = target;
      spinning = true;
    });
    _c
      ..reset()
      ..forward();
  }

  @override
  Widget build(BuildContext context) {
    final games = widget.games;
    return LayoutBuilder(builder: (context, box) {
      final size = min(box.maxWidth, 360.0);
      return Center(
        child: SizedBox(
          width: size,
          height: size + 18,
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              Positioned(
                top: 18,
                child: SizedBox(
                  width: size,
                  height: size,
                  child: GestureDetector(
                    onTap: widget.enabled ? spin : null,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedBuilder(
                          animation: _c,
                          builder: (_, disc) =>
                              Transform.rotate(angle: _angle, child: disc),
                          child: RepaintBoundary(
                            child: CustomPaint(
                                painter: _WheelPainter([...games])),
                          ),
                        ),
                        const RepaintBoundary(
                            child: CustomPaint(painter: _RimPainter())),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                // указатель щёлкает по секторам
                child: AnimatedBuilder(
                  animation: _c,
                  child: const _Pointer(),
                  builder: (_, child) {
                    final ticks = _angle / (2 * pi / max(1, games.length));
                    return Transform.rotate(
                      alignment: Alignment.topCenter,
                      angle: _c.isAnimating
                          ? (ticks - ticks.floor()) * 0.35
                          : 0,
                      child: child,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _Pointer extends StatelessWidget {
  const _Pointer();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(34, 40), painter: _PointerPainter());
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Pal.gold);
    canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.games);
  final List<MiniGame> games;

  static const _fills = [
    Color(0xFFE5484D),
    Color(0xFF3B82F6),
    Color(0xFF1F9150),
    Color(0xFFC77B00),
    Color(0xFF9B5DE5),
    Color(0xFF0E8C88),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: r);
    final n = games.length;
    if (n == 0) return;

    final slice = 2 * pi / n;
    for (var i = 0; i < n; i++) {
      final start = -pi / 2 + i * slice;
      // последний сектор не должен совпасть по цвету с первым
      final color = i == n - 1 && n % _fills.length == 1
          ? _fills[2]
          : _fills[i % _fills.length];
      canvas.drawArc(rect, start, slice, true, Paint()..color = color);
      canvas.drawArc(
          rect,
          start,
          slice,
          true,
          Paint()
            ..color = const Color(0x80FFFFFF)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);

      // подпись вдоль радиуса
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(start + slice / 2);
      final fontSize = n > 10 ? 12.0 : (n > 7 ? 13.0 : 15.0);
      final tp = TextPainter(
        text: TextSpan(
          text: games[i].name,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        maxLines: 2,
        ellipsis: '…',
        textAlign: TextAlign.right,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: r * 0.66);
      tp.paint(canvas, Offset(r - 16 - tp.width, -tp.height / 2));
      tp.dispose();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => !listEquals(old.games, games);
}

/// Неподвижные обод с лампочками и ступица.
class _RimPainter extends CustomPainter {
  const _RimPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 5;
    Paint ring(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    canvas.drawCircle(center, r, ring(Pal.gold, 10));
    final lamp = Paint()..color = Colors.white;
    for (var i = 0; i < 20; i++) {
      final a = i * pi / 10;
      canvas.drawCircle(center + Offset(cos(a), sin(a)) * r, 2.6, lamp);
    }
    canvas.drawCircle(center, 28, Paint()..color = Pal.gold);
    canvas.drawCircle(center, 28, ring(Colors.white, 3));
    final label = TextPainter(
      text: const TextSpan(
          text: 'Крути',
          style: TextStyle(
              fontFamily: titleFont, fontSize: 11, color: Pal.dark)),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, center - Offset(label.width / 2, label.height / 2));
    label.dispose();
  }

  @override
  bool shouldRepaint(_RimPainter old) => false;
}
