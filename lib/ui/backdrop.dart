import 'package:flutter/material.dart';

import '../art/stickman.dart';
import '../theme.dart';

const mapImage = AssetImage('assets/map/map.jpg');

/// Экран на фоне карты; [dim] — насколько её притушить.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child, this.dim = 0.45});
  final Widget child;
  final double dim;

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    backgroundColor: Pal.ink,
    body: Stack(
      children: [
        Positioned.fill(
          child: Image(
            image: mapImage,
            fit: BoxFit.cover,
            color: Colors.black.withValues(alpha: dim),
            colorBlendMode: BlendMode.srcATop,
          ),
        ),
        Positioned.fill(
          child: SafeArea(
            child: Padding(padding: const EdgeInsets.all(8), child: child),
          ),
        ),
      ],
    ),
  );
}

/// Стикмен как виджет.
class Stickman extends StatelessWidget {
  const Stickman({
    super.key,
    required this.color,
    this.size = 60,
    this.pose = Pose.stand,
  });
  final int color;
  final double size;
  final Pose pose;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size * 0.8, size),
    painter: _Man(Color(color), pose),
  );
}

class _Man extends CustomPainter {
  _Man(this.color, this.pose);
  final Color color;
  final Pose pose;
  @override
  void paint(Canvas canvas, Size size) => drawStickman(
    canvas,
    Offset(size.width / 2, size.height * 0.95),
    size.height * 0.92,
    color,
    pose: pose,
  );
  @override
  bool shouldRepaint(_Man old) => old.color != color || old.pose != pose;
}

class TitleText extends StatelessWidget {
  const TitleText(
    this.text, {
    super.key,
    this.size = 40,
    this.color = Colors.white,
  });
  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: size,
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = size * 0.2
            ..strokeJoin = StrokeJoin.round
            ..color = Pal.ink,
        ),
      ),
      Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: size, color: color),
      ),
    ],
  );
}
