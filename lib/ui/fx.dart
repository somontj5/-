/// Общие анимации. Все они конечные, кроме подсветки на поле, и выключаются,
/// если в телефоне отключены анимации.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';

bool noMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Появление блока: выезжает снизу. [index] задаёт очередь.
class Appear extends StatelessWidget {
  const Appear({super.key, this.index = 0, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (noMotion(context)) return child;
    final wait = min(index, 8) * 60;
    final total = 320 + wait;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(wait / total, 1, curve: Curves.easeOutBack),
      child: child,
      builder: (_, v, c) => Transform.translate(
        offset: Offset(0, (1 - v) * 24),
        // Opacity с 1.0 ничего не стоит, слой нужен только во время появления.
        child: Opacity(opacity: v.clamp(0, 1), child: c),
      ),
    );
  }
}

/// Число, которое «докручивается» до нового значения.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style, this.prefix = ''});
  final int value;
  final TextStyle? style;
  final String prefix;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.toDouble()),
    duration: Duration(milliseconds: noMotion(context) ? 0 : 600),
    curve: Curves.easeOut,
    builder: (_, v, __) => Text('$prefix${v.round()}', style: style),
  );
}

/// Выпрыгивает при появлении (кубок, выпавшая игра).
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: noMotion(context) ? 1 : 0, end: 1),
    duration: const Duration(milliseconds: 700),
    curve: Curves.elasticOut,
    child: child,
    builder: (_, v, c) => Transform.scale(scale: v, child: c),
  );
}

/// Залп конфетти на несколько секунд поверх [child].
class Confetti extends StatefulWidget {
  const Confetti({super.key, required this.child});
  final Widget child;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!noMotion(context) && _c.value == 0 && !_c.isAnimating) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(foregroundPainter: _ConfettiPainter(_c), child: widget.child);
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    if (v == 0 || v == 1) return;
    final rng = Random(7);
    final paint = Paint();
    final height = min(size.height, 640.0);
    for (var i = 0; i < 90; i++) {
      final x = rng.nextDouble() * size.width;
      final delay = rng.nextDouble() * 0.35;
      final speed = 0.8 + rng.nextDouble() * 0.6;
      final spin = rng.nextDouble() * 20;
      final p = (v - delay) * speed / 0.65;
      if (p <= 0 || p > 1) continue;
      paint.color = Color(
        Pal.playerColors[i % Pal.playerColors.length],
      ).withValues(alpha: p > 0.8 ? (1 - p) * 5 : 1);
      canvas.save();
      canvas.translate(x + sin(p * 9 + spin) * 14, p * height);
      canvas.rotate(p * spin);
      canvas.drawRect(const Rect.fromLTWH(-4, -6, 8, 12), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
