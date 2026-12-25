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
