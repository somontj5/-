/// Основа мини-игры: мир 1600×900, у каждого игрока одна кнопка.
library;

import 'dart:math';
import 'dart:ui';

import '../art/stickman.dart';
import '../theme.dart';

class Fighter {
  const Fighter(this.name, this.color, {this.bot = false});
  final String name;
  final int color;
  final bool bot;
}

abstract class Arena {
  Arena(this.fighters, [Random? rng]) : rng = rng ?? Random();

  static const world = Size(1600, 900);

  final List<Fighter> fighters;
  final Random rng;
  double time = 0;
  bool done = false;

  /// Звуки, накопившиеся за шаг; экран игры забирает их.
  final List<String> cues = [];

  int get n => fighters.length;
  Color color(int i) => Color(fighters[i].color);

  void press(int i) {}
  void release(int i) {}

  /// Один шаг симуляции; боты нажимают свои кнопки внутри.
  void update(double dt) {
    if (done) return;
    time += dt;
    for (var i = 0; i < n; i++) {
      if (fighters[i].bot) bot(i, dt);
    }
    step(dt);
  }

  void step(double dt);
  void bot(int i, double dt);
  void paint(Canvas canvas);

  /// Чем больше, тем выше место.
  double score(int i);

  /// Что показать на кнопке игрока.
  String label(int i) => '';

  /// Номера игроков от первого места к последнему.
  List<int> ranking() {
    final tie = [for (var i = 0; i < n; i++) rng.nextDouble()];
    return [for (var i = 0; i < n; i++) i]..sort((a, b) {
        final c = score(b).compareTo(score(a));
        return c != 0 ? c : tie[a].compareTo(tie[b]);
      });
  }

  void nameTag(Canvas canvas, int i, Offset at) =>
      drawText(canvas, fighters[i].name, at, 30, color: tint(color(i), 0.35));
}
