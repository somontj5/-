import 'package:flutter/material.dart';

import '../art/stickman.dart';
import '../theme.dart';

/// Экран с мультяшным фоном.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            const Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: _Scene()))),
            Positioned.fill(
                child: SafeArea(
                    child: Padding(
                        padding: const EdgeInsets.all(10), child: child))),
          ],
        ),
      );
}

/// Лужайка под картой: заливает весь экран, включая вырез камеры.
class Meadow extends StatelessWidget {
  const Meadow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.grass,
        body: CustomPaint(
          painter: const _Tufts(),
          child: SafeArea(child: child),
        ),
      );
}

class _Tufts extends CustomPainter {
  const _Tufts();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Pal.grassDark.withValues(alpha: 0.35);
    for (var i = 0; i < 70; i++) {
      // равномерная «случайная» россыпь кустиков
      final at = Offset(
          size.width * ((i * 0.618) % 1), size.height * ((i * 0.381 + 0.1) % 1));
      canvas.drawOval(
          Rect.fromCenter(center: at, width: 26, height: 12), paint);
    }
  }

  @override
  bool shouldRepaint(_Tufts old) => false;
}

class _Scene extends CustomPainter {
  const _Scene();
  @override
  void paint(Canvas canvas, Size size) => drawScenery(canvas, size);
  @override
  bool shouldRepaint(_Scene old) => false;
}

/// Стикмен как виджет.
class Stickman extends StatelessWidget {
  const Stickman(
      {super.key, required this.color, this.size = 60, this.pose = Pose.stand});
  final int color;
  final double size;
  final Pose pose;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(size * 0.8, size), painter: _Man(Color(color), pose));
}

class _Man extends CustomPainter {
  _Man(this.color, this.pose);
  final Color color;
  final Pose pose;
  @override
  void paint(Canvas canvas, Size size) => drawStickman(
      canvas, Offset(size.width / 2, size.height * 0.95), size.height * 0.92, color,
      pose: pose);
  @override
  bool shouldRepaint(_Man old) => old.color != color || old.pose != pose;
}

class TitleText extends StatelessWidget {
  const TitleText(this.text, {super.key, this.size = 40, this.color = Colors.white});
  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Text(text,
              style: TextStyle(
                  fontSize: size,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = size * 0.2
                    ..strokeJoin = StrokeJoin.round
                    ..color = Pal.ink)),
          Text(text, style: TextStyle(fontSize: size, color: color)),
        ],
      );
}
