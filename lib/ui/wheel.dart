import 'dart:math';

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
  double _angle = 0;
  bool spinning = false;
  int? _picked;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 5200))
      ..addListener(() {
        setState(() {
          _angle = _from + (_to - _from) * Curves.easeOutQuart.transform(_c.value);
        });
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          spinning = false;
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
      _angle = 0;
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
                    child: CustomPaint(
                      painter: _WheelPainter(games, _angle),
                    ),
                  ),
                ),
              ),
              const Positioned(top: 0, child: _Pointer()),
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
    canvas.drawPath(path, Paint()..color = Pal.accent);
    canvas.drawPath(
        path,
        Paint()
          ..color = Pal.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.games, this.angle);
  final List<MiniGame> games;
  final double angle;

  static const _fills = [
    Color(0xFFF3ECDB),
    Color(0xFFE0D3AE),
    Color(0xFFD9C79A),
    Color(0xFFEADFC2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: r);
    final n = games.length;

    // тень в стиле карты
    canvas.drawCircle(center + const Offset(4, 4), r, Paint()..color = Pal.ink);

    if (n == 0) {
      canvas.drawCircle(center, r, Paint()..color = Pal.paperLight);
      canvas.drawCircle(
          center,
          r,
          Paint()
            ..color = Pal.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3);
      final tp = TextPainter(
        text: const TextSpan(
            text: 'Нет игр',
            style: TextStyle(fontFamily: 'Oswald', fontSize: 22, color: Pal.ink)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
      return;
    }

    final slice = 2 * pi / n;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.translate(-center.dx, -center.dy);

    for (var i = 0; i < n; i++) {
      final start = -pi / 2 + i * slice;
      final fill = Paint()..color = _fills[i % _fills.length];
      if (n > 1 && n.isOdd && i == n - 1) {
        fill.color = const Color(0xFFCDB98A);
      }
      canvas.drawArc(rect, start, slice, true, fill);
      canvas.drawArc(
          rect,
          start,
          slice,
          true,
          Paint()
            ..color = Pal.ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round);

      // подпись вдоль радиуса
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(start + slice / 2);
      final maxW = r * 0.66;
      final fontSize = n > 10 ? 12.0 : (n > 7 ? 14.0 : 16.0);
      final tp = TextPainter(
        text: TextSpan(
          text: games[i].name,
          style: TextStyle(
            fontFamily: 'Oswald',
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.4,
            color: Pal.ink,
          ),
        ),
        maxLines: 2,
        ellipsis: '…',
        textAlign: TextAlign.right,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxW);
      tp.paint(canvas, Offset(r - 14 - tp.width, -tp.height / 2));
      canvas.restore();
    }
    canvas.restore();

    // обод и ступица не вращаются
    canvas.drawCircle(
        center,
        r,
        Paint()
          ..color = Pal.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    canvas.drawCircle(
        center,
        r - 7,
        Paint()
          ..color = Pal.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    canvas.drawCircle(center, 22, Paint()..color = Pal.paperLight);
    canvas.drawCircle(
        center,
        22,
        Paint()
          ..color = Pal.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    final star = TextPainter(
      text: const TextSpan(
          text: 'КРУТИ',
          style: TextStyle(
              fontFamily: 'Oswald',
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Pal.accent)),
      textDirection: TextDirection.ltr,
    )..layout();
    star.paint(canvas, center - Offset(star.width / 2, star.height / 2));
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.angle != angle || old.games != games || old.games.length != games.length;
}
