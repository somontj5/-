/// Стикмены рисуются кодом, чтобы красить их в цвет игрока.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

enum Pose { stand, run, jump, fall, cheer, aim, hold }

/// Стикмен. [feet] — точка между ступнями, [h] — рост.
void drawStickman(
  Canvas canvas,
  Offset feet,
  double h,
  Color color, {
  Pose pose = Pose.stand,
  double t = 0,
  int facing = 1,
  double tilt = 0,
}) {
  canvas.save();
  canvas.translate(feet.dx, feet.dy);
  canvas.scale(facing.toDouble(), 1);
  canvas.rotate(tilt);

  final hip = Offset(0, -h * 0.34);
  final neck = Offset(0, -h * 0.62);
  final head = Offset(0, -h * 0.79);
  final s = sin(t * 14);

  Offset at(double x, double y) => Offset(x * h, y * h);
  late final List<List<Offset>> limbs;
  switch (pose) {
    case Pose.run:
      limbs = [
        [
          hip,
          at(0.14 * s + 0.05, -0.19),
          at(0.22 * s + 0.01, -0.02 - max(0, s) * 0.08),
        ],
        [
          hip,
          at(-0.14 * s - 0.01, -0.19),
          at(-0.22 * s - 0.11, -0.02 - max(0, -s) * 0.08),
        ],
        [neck, at(-0.16 * s, -0.47), at(-0.24 * s + 0.06, -0.52)],
        [neck, at(0.16 * s, -0.47), at(0.24 * s + 0.06, -0.52)],
      ];
    case Pose.jump:
      limbs = [
        [hip, at(0.17, -0.24), at(0.05, -0.1)],
        [hip, at(-0.17, -0.24), at(-0.05, -0.1)],
        [neck, at(0.2, -0.6), at(0.28, -0.78)],
        [neck, at(-0.2, -0.6), at(-0.28, -0.78)],
      ];
    case Pose.fall:
      limbs = [
        [hip, at(0.2, -0.3), at(0.3, -0.14)],
        [hip, at(-0.12, -0.16), at(-0.3, -0.1)],
        [neck, at(0.24, -0.66), at(0.36, -0.54)],
        [neck, at(-0.24, -0.5), at(-0.34, -0.66)],
      ];
    case Pose.cheer:
      limbs = [
        [hip, at(0.1, -0.18), at(0.15, 0)],
        [hip, at(-0.1, -0.18), at(-0.15, 0)],
        [neck, at(0.2, -0.66), at(0.2 + 0.04 * s, -0.9)],
        [neck, at(-0.2, -0.66), at(-0.2 - 0.04 * s, -0.9)],
      ];
    case Pose.hold:
    case Pose.aim:
      limbs = [
        [hip, at(0.11, -0.18), at(0.17, 0)],
        [hip, at(-0.11, -0.18), at(-0.17, 0)],
        [neck, at(0.18, -0.55), at(0.38, -0.58)],
        [neck, at(-0.1, -0.46), at(-0.06, -0.32)],
      ];
    case Pose.stand:
      limbs = [
        [hip, at(0.09, -0.18), at(0.13, 0)],
        [hip, at(-0.09, -0.18), at(-0.13, 0)],
        [neck, at(0.15, -0.5), at(0.19, -0.34)],
        [neck, at(-0.15, -0.5), at(-0.19, -0.34)],
      ];
  }

  Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  final path = Path()
    ..moveTo(hip.dx, hip.dy)
    ..lineTo(neck.dx, neck.dy);
  for (final l in limbs) {
    path
      ..moveTo(l[0].dx, l[0].dy)
      ..lineTo(l[1].dx, l[1].dy)
      ..lineTo(l[2].dx, l[2].dy);
  }
  canvas.drawPath(path, stroke(Pal.ink, h * 0.13));
  canvas.drawPath(path, stroke(color, h * 0.072));

  final r = h * 0.19;
  canvas.drawCircle(head, r, Paint()..color = color);
  canvas.drawCircle(head, r, stroke(Pal.ink, h * 0.032));
  for (final dx in [0.02, 0.62]) {
    final eye = head + Offset(r * dx, -r * 0.12);
    canvas.drawCircle(eye, r * 0.25, Paint()..color = Colors.white);
    canvas.drawCircle(
      eye + Offset(r * 0.07, 0),
      r * 0.12,
      Paint()..color = Pal.ink,
    );
  }
  if (pose == Pose.aim) {
    final gun = Paint()..color = Pal.ink;
    canvas.drawRect(
      Rect.fromLTWH(h * 0.35, -h * 0.64, h * 0.19, h * 0.07),
      gun,
    );
    canvas.drawRect(Rect.fromLTWH(h * 0.36, -h * 0.6, h * 0.06, h * 0.1), gun);
  }
  canvas.restore();
}
