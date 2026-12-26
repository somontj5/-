import 'dart:math';

import 'package:flutter/material.dart';

import '../art/stickman.dart';
import '../theme.dart';
import 'arena.dart';

class GameInfo {
  const GameInfo(this.id, this.name, this.rules, this.icon, this.create);
  final String id;
  final String name;
  final String rules;
  final IconData icon;
  final Arena Function(List<Fighter>, [Random?]) create;
}

const allGames = <GameInfo>[
  GameInfo('sprint', 'Забег', 'Быстро жмите кнопку, чтобы бежать. Кто первый на финише?',
      Icons.directions_run, SprintArena.new),
  GameInfo('sumo', 'Петухи', 'Стрелка крутится. Нажми — рывок по стрелке. Вытолкни всех с площадки!',
      Icons.sports_kabaddi, SumoArena.new),
  GameInfo('rope', 'Скакалка', 'Нажми, чтобы прыгнуть через верёвку. Она ускоряется!',
      Icons.gesture, RopeArena.new),
  GameInfo('fox', 'Хитрая лиса', 'Держи кнопку, чтобы красться. Лиса обернулась — отпусти!',
      Icons.visibility, FoxArena.new),
  GameInfo('duel', 'Дуэль', 'Жди «ОГОНЬ!» и стреляй первым. Фальстарт — пропуск выстрела.',
      Icons.gps_fixed, DuelArena.new),
  GameInfo('coins', 'Монеты', 'Рывками по стрелке собирай монеты. 30 секунд.',
      Icons.monetization_on, CoinsArena.new),
  GameInfo('color', 'Какой цвет', 'Жми, только когда слово и цвет совпали. Ошибка: -1 очко.',
      Icons.palette, ColorArena.new),
];

GameInfo gameInfo(String id) => allGames.firstWhere((g) => g.id == id);

// ------------------------------------------------------------------- забег

class SprintArena extends Arena {
  SprintArena(super.fighters, [super.rng]);
  late final x = List<double>.filled(n, 0);
  late final v = List<double>.filled(n, 0);
  late final finished = List<double?>.filled(n, null);
  late final _next = List<double>.filled(n, 0);
  late final _pace = [for (var i = 0; i < n; i++) 0.14 + rng.nextDouble() * 0.06];

  @override
  void press(int i) {
    if (!done && finished[i] == null) v[i] = min(0.17, v[i] + 0.028);
  }

  @override
  void bot(int i, double dt) {
    _next[i] -= dt;
    if (_next[i] <= 0) {
      press(i);
      _next[i] = _pace[i] * (0.8 + rng.nextDouble() * 0.4);
    }
  }

  @override
  void step(double dt) {
    for (var i = 0; i < n; i++) {
      if (finished[i] != null) continue;
      x[i] += v[i] * dt;
      v[i] *= exp(-2.2 * dt);
      if (x[i] >= 1) {
        x[i] = 1;
        finished[i] = time;
      }
    }
    if (finished.where((f) => f == null).length <= 1 || time > 30) done = true;
  }

  @override
  double score(int i) => finished[i] != null ? 1000 - finished[i]! : x[i];

  @override
  String label(int i) => '${(x[i] * 100).floor()}%';

  @override
  void paint(Canvas canvas) {
    drawScenery(canvas, Arena.world, ground: 170);
    final track = Paint()..color = const Color(0xFFE07A4F);
    final line = Paint()
      ..color = Colors.white
      ..strokeWidth = 6;
    final lane = 700 / n;
    canvas.drawRect(const Rect.fromLTWH(0, 190, 1600, 700), track);
    for (var i = 0; i <= n; i++) {
      canvas.drawLine(Offset(0, 190 + i * lane), Offset(1600, 190 + i * lane), line);
    }
    for (var y = 190.0; y < 890; y += 35) {
      for (var k = 0; k < 2; k++) {
        final dark = ((y - 190) ~/ 35 + k).isEven;
        canvas.drawRect(Rect.fromLTWH(1460 + k * 35, y, 35, 35),
            Paint()..color = dark ? Pal.ink : Colors.white);
      }
    }
    for (var i = 0; i < n; i++) {
      final feet = Offset(100 + x[i] * 1360, 190 + (i + 1) * lane - 18);
      drawStickman(canvas, feet, min(190, lane * 0.85), color(i),
          pose: finished[i] != null
              ? Pose.cheer
              : v[i] > 0.015
                  ? Pose.run
                  : Pose.stand,
          t: finished[i] != null ? time : x[i] * 9);
      nameTag(canvas, i, Offset(90, 190 + i * lane + 26));
    }
  }
}

// ------------------------------------------------------------ рывки (общее)

/// Игроки стоят на поле, стрелка крутится, кнопка даёт рывок.
abstract class DashArena extends Arena {
  DashArena(super.fighters, [super.rng]);

  static const radius = 40.0;
  late final pos = [
    for (var i = 0; i < n; i++)
      const Offset(800, 470) +
          Offset.fromDirection(pi / 4 + i * 2 * pi / n, 220)
  ];
  late final vel = List<Offset>.filled(n, Offset.zero, growable: false);
  late final aim = [for (var i = 0; i < n; i++) rng.nextDouble() * 2 * pi];
  late final cool = List<double>.filled(n, 0);
  late final _delay = List<double>.filled(n, 0);

  bool alive(int i) => true;

  @override
  void press(int i) {
    if (done || !alive(i) || cool[i] > 0) return;
    vel[i] += Offset.fromDirection(aim[i], 720);
    cool[i] = 0.45;
  }

  /// Бот жмёт, когда стрелка смотрит примерно на цель.
  void botDash(int i, Offset target, double dt) {
    _delay[i] -= dt;
    if (_delay[i] > 0 || cool[i] > 0) return;
    final d = (target - pos[i]).direction - aim[i];
    if (atan2(sin(d), cos(d)).abs() < 0.22) {
      press(i);
      _delay[i] = 0.1 + rng.nextDouble() * 0.6;
    }
  }

  void move(double dt) {
    for (var i = 0; i < n; i++) {
      if (!alive(i)) continue;
      aim[i] += dt * 3.6;
      cool[i] = max(0, cool[i] - dt);
      pos[i] += vel[i] * dt;
      vel[i] *= exp(-2.8 * dt);
    }
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        if (!alive(i) || !alive(j)) continue;
        final d = pos[j] - pos[i];
        final len = d.distance;
        if (len >= radius * 2 || len == 0) continue;
        final axis = d / len;
        final push = axis * ((radius * 2 - len) / 2);
        pos[i] -= push;
        pos[j] += push;
        final rel = vel[i] - vel[j];
        final speed = rel.dx * axis.dx + rel.dy * axis.dy;
        if (speed > 0) {
          vel[i] -= axis * (speed * 1.15);
          vel[j] += axis * (speed * 1.15);
        }
      }
    }
  }

  void paintFighter(Canvas canvas, int i) {
    final p = pos[i];
    canvas.drawOval(Rect.fromCenter(center: p + const Offset(0, 22), width: 92, height: 40),
        Paint()..color = color(i).withValues(alpha: 0.55));
    final tip = p + Offset.fromDirection(aim[i], 108);
    final arrow = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - cos(aim[i] - 0.5) * 34, tip.dy - sin(aim[i] - 0.5) * 34)
      ..lineTo(tip.dx - cos(aim[i] + 0.5) * 34, tip.dy - sin(aim[i] + 0.5) * 34)
      ..close();
    canvas.drawPath(arrow, Paint()..color = cool[i] > 0 ? Colors.black26 : color(i));
    drawStickman(canvas, p + const Offset(0, 28), 130, color(i),
        pose: vel[i].distance > 90 ? Pose.run : Pose.stand,
        t: time,
        facing: cos(aim[i]) < 0 ? -1 : 1);
  }
}

class SumoArena extends DashArena {
  SumoArena(super.fighters, [super.rng]);
  static const center = Offset(800, 470);
  late final outAt = List<double?>.filled(n, null);
  double get ring => max(170, 400 - max(0, time - 8) * 9);

  @override
  bool alive(int i) => outAt[i] == null;

  @override
  void bot(int i, double dt) {
    if (!alive(i)) return;
    Offset target = center;
    if ((pos[i] - center).distance < ring * 0.65) {
      var best = double.infinity;
      for (var j = 0; j < n; j++) {
        final d = (pos[j] - pos[i]).distance;
        if (j != i && alive(j) && d < best) {
          best = d;
          target = pos[j];
        }
      }
    }
    botDash(i, target, dt);
  }

  @override
  void step(double dt) {
    move(dt);
    for (var i = 0; i < n; i++) {
      final d = (pos[i] - center);
      // площадка сплюснута по вертикали
      if (alive(i) && Offset(d.dx, d.dy * 1.15).distance > ring) {
        outAt[i] = time;
        cues.add('hurt');
      }
    }
    if (outAt.where((o) => o == null).length <= 1 || time > 45) done = true;
  }

  @override
  double score(int i) =>
      outAt[i] ?? 1000 - (pos[i] - center).distance / 1000;

  @override
  String label(int i) => alive(i) ? '' : 'выбыл';

  @override
  void paint(Canvas canvas) {
    canvas.drawRect(Offset.zero & Arena.world, Paint()..color = const Color(0xFF2E9BD6));
    final disc = Rect.fromCenter(center: center, width: ring * 2, height: ring * 2 / 1.15);
    canvas.drawOval(disc.shift(const Offset(0, 34)), Paint()..color = const Color(0xFF8A5A2B));
    canvas.drawOval(disc, Paint()..color = const Color(0xFFF2C879));
    canvas.drawOval(
        disc,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..color = Pal.ink);
    final order = [for (var i = 0; i < n; i++) i]
      ..sort((a, b) => pos[a].dy.compareTo(pos[b].dy));
    for (final i in order) {
      if (alive(i)) paintFighter(canvas, i);
    }
  }
}

class CoinsArena extends DashArena {
  CoinsArena(super.fighters, [super.rng]);
  static const field = Rect.fromLTRB(80, 130, 1520, 850);
  static const duration = 30.0;
  late final coins = List<int>.filled(n, 0);
  late final List<Offset> money = [for (var i = 0; i < 6; i++) _spot()];

  Offset _spot() => Offset(field.left + 60 + rng.nextDouble() * (field.width - 120),
      field.top + 60 + rng.nextDouble() * (field.height - 120));

  @override
  void bot(int i, double dt) {
    var target = money.first;
    for (final c in money) {
      if ((c - pos[i]).distance < (target - pos[i]).distance) target = c;
    }
    botDash(i, target, dt);
  }

  @override
  void step(double dt) {
    move(dt);
    for (var i = 0; i < n; i++) {
      var p = pos[i];
      var v = vel[i];
      if (p.dx < field.left || p.dx > field.right) v = Offset(-v.dx, v.dy);
      if (p.dy < field.top || p.dy > field.bottom) v = Offset(v.dx, -v.dy);
      pos[i] = Offset(p.dx.clamp(field.left, field.right), p.dy.clamp(field.top, field.bottom));
      vel[i] = v;
      for (var k = 0; k < money.length; k++) {
        if ((money[k] - pos[i]).distance < 70) {
          coins[i]++;
          cues.add('coin');
          money[k] = _spot();
        }
      }
    }
    if (time >= duration) done = true;
  }

  @override
  double score(int i) => coins[i].toDouble();

  @override
  String label(int i) => '${coins[i]}';

  @override
  void paint(Canvas canvas) {
    canvas.drawRect(Offset.zero & Arena.world, Paint()..color = Pal.grass);
    canvas.drawRRect(
        RRect.fromRectAndRadius(field.inflate(50), const Radius.circular(40)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 16
          ..color = Pal.grassDark);
    for (final c in money) {
      canvas.drawCircle(c, 30, Paint()..color = Pal.gold);
      canvas.drawCircle(
          c,
          30,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..color = Pal.ink);
      drawText(canvas, '1', c, 30);
    }
    for (var i = 0; i < n; i++) {
      paintFighter(canvas, i);
    }
    drawText(canvas, '${max(0, duration - time).ceil()}', const Offset(800, 60), 70);
  }
}

// ---------------------------------------------------------------- скакалка

class RopeArena extends Arena {
  RopeArena(super.fighters, [super.rng]);
  static const jumpTime = 0.55;

  /// Доля оборота: 0 и 1 — верёвка у земли.
  double phase = 0.4;
  int swings = 0;
  late final jump = List<double>.filled(n, -1);
  late final outAt = List<double?>.filled(n, null);
  late final _jumpAt = List<double>.filled(n, -1);

  double get period => max(0.75, 1.7 - swings * 0.06);

  double height(int i) =>
      jump[i] < 0 ? 0 : sin(pi * jump[i] / jumpTime) * 170;

  @override
  void press(int i) {
    if (!done && outAt[i] == null && jump[i] < 0) jump[i] = 0;
  }

  @override
  void bot(int i, double dt) {
    final left = (1 - phase) * period;
    if (_jumpAt[i] < 0 && left < 0.6) {
      final clumsy = rng.nextDouble() < 0.02 + swings * 0.006;
      _jumpAt[i] = clumsy ? 0.01 : 0.2 + rng.nextDouble() * 0.14;
    }
    if (_jumpAt[i] >= 0 && left <= _jumpAt[i]) {
      press(i);
      _jumpAt[i] = -1;
    }
  }

  @override
  void step(double dt) {
    for (var i = 0; i < n; i++) {
      if (jump[i] < 0) continue;
      jump[i] += dt;
      if (jump[i] >= jumpTime) jump[i] = -1;
    }
    phase += dt / period;
    if (phase >= 1) {
      phase -= 1;
      swings++;
      cues.add('tick');
      _jumpAt.fillRange(0, n, -1);
      for (var i = 0; i < n; i++) {
        if (outAt[i] == null && height(i) < 35) {
          outAt[i] = time;
          cues.add('hurt');
        }
      }
    }
    if (outAt.where((o) => o == null).length <= 1 || time > 60) done = true;
  }

  @override
  double score(int i) => outAt[i] ?? 1000;

  @override
  String label(int i) => outAt[i] == null ? '$swings' : 'выбыл';

  @override
  void paint(Canvas canvas) {
    drawScenery(canvas, Arena.world, ground: 720);
    final y = 500 + cos(phase * 2 * pi) * 260;
    final rope = Path()
      ..moveTo(170, 540)
      ..quadraticBezierTo(800, y * 2 - 540, 1430, 540);
    final paintRope = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7A3E16);
    final front = phase > 0.75 || phase < 0.25;
    if (!front) canvas.drawPath(rope, paintRope);
    for (var i = 0; i < n; i++) {
      final x = 800 + (i - (n - 1) / 2) * 260;
      final out = outAt[i] != null;
      final h = out ? 0.0 : height(i);
      drawStickman(canvas, Offset(x, out ? 880 : 750 - h), 250, color(i),
          pose: out
              ? Pose.fall
              : h > 0
                  ? Pose.jump
                  : Pose.stand,
          tilt: out ? -1.3 : 0);
      nameTag(canvas, i, Offset(x, 800));
    }
    if (front) canvas.drawPath(rope, paintRope);
    for (final (x, f) in [(120.0, 1), (1480.0, -1)]) {
      drawStickman(canvas, Offset(x, 730), 250, Colors.grey, pose: Pose.hold, facing: f);
    }
    drawText(canvas, '$swings', const Offset(800, 90), 100);
  }
}

// ------------------------------------------------------------- хитрая лиса

enum FoxState { away, turning, looking }

class FoxArena extends Arena {
  FoxArena(super.fighters, [super.rng]);
  FoxState fox = FoxState.away;
  double _left = 2.2;
  late final x = List<double>.filled(n, 0);
  late final held = List<bool>.filled(n, false);
  late final finished = List<double?>.filled(n, null);
  late final caught = List<double>.filled(n, 0);
  late final _react = List<double>.filled(n, 0.2);

  @override
  void press(int i) => held[i] = true;
  @override
  void release(int i) => held[i] = false;

  @override
  void bot(int i, double dt) {
    switch (fox) {
      case FoxState.away:
        held[i] = true;
      case FoxState.turning:
        if (0.6 - _left > _react[i]) held[i] = false;
      case FoxState.looking:
        if (_react[i] < 0.6) held[i] = false;
    }
  }

  @override
  void step(double dt) {
    _left -= dt;
    if (_left <= 0) {
      switch (fox) {
        case FoxState.away:
          fox = FoxState.turning;
          cues.add('bad');
          _left = 0.6;
          for (var i = 0; i < n; i++) {
            // иногда бот зевает
            _react[i] = rng.nextDouble() < 0.12 ? 1 : 0.15 + rng.nextDouble() * 0.38;
          }
        case FoxState.turning:
          fox = FoxState.looking;
          _left = 0.9 + rng.nextDouble() * 1.2;
        case FoxState.looking:
          fox = FoxState.away;
          _left = 1.2 + rng.nextDouble() * 2;
      }
    }
    for (var i = 0; i < n; i++) {
      caught[i] = max(0, caught[i] - dt);
      if (finished[i] != null || !held[i] || caught[i] > 0) continue;
      if (fox == FoxState.looking) {
        x[i] = 0;
        caught[i] = 0.8;
        cues.add('hurt');
      } else {
        x[i] += dt * 0.13;
        if (x[i] >= 1) {
          x[i] = 1;
          finished[i] = time;
        }
      }
    }
    if (finished.where((f) => f == null).length <= 1 || time > 50) done = true;
  }

  @override
  double score(int i) => finished[i] != null ? 1000 - finished[i]! : x[i];

  @override
  String label(int i) => caught[i] > 0 ? 'попался!' : '${(x[i] * 100).floor()}%';

  @override
  void paint(Canvas canvas) {
    drawScenery(canvas, Arena.world, ground: 250);
    final lane = 640 / n;
    canvas.drawRect(const Rect.fromLTWH(1330, 250, 24, 650), Paint()..color = Colors.white);
    for (var i = 0; i < n; i++) {
      final feet = Offset(110 + x[i] * 1220, 260 + (i + 1) * lane - 14);
      final moving = held[i] && caught[i] == 0 && finished[i] == null;
      drawStickman(canvas, feet, min(180, lane * 0.95), color(i),
          pose: finished[i] != null
              ? Pose.cheer
              : caught[i] > 0
                  ? Pose.fall
                  : moving
                      ? Pose.run
                      : Pose.stand,
          t: time * 0.6);
      nameTag(canvas, i, Offset(max(75, feet.dx - 85), feet.dy - 30));
    }
    drawStickman(canvas, const Offset(1470, 620), 340, const Color(0xFFFF7A1A),
        facing: fox == FoxState.away ? 1 : -1);
    // уши лисы
    for (final dx in [-45.0, 45.0]) {
      final ear = Path()
        ..moveTo(1470 + dx - 30, 310)
        ..lineTo(1470 + dx, 230)
        ..lineTo(1470 + dx + 30, 310)
        ..close();
      canvas.drawPath(ear, Paint()..color = const Color(0xFFFF7A1A));
    }
    final (text, c) = switch (fox) {
      FoxState.away => ('КРАДИСЬ!', Pal.grass),
      FoxState.turning => ('РАЗ, ДВА…', Pal.gold),
      FoxState.looking => ('СТОЙ!', Pal.danger),
    };
    drawText(canvas, text, const Offset(800, 120), 100, color: c);
  }
}

// ------------------------------------------------------------------- дуэль

class DuelArena extends Arena {
  DuelArena(super.fighters, [super.rng]) {
    _arm();
  }
  static const rounds = 5;
  int round = 1;
  double _wait = 0;
  double _show = 0;
  double since = -1;
  int? winner;
  late final wins = List<int>.filled(n, 0);
  late final locked = List<bool>.filled(n, false);
  late final _botAt = List<double>.filled(n, 0);
  late final _early = List<double>.filled(n, -1);

  bool get fire => since >= 0;

  void _arm() {
    _wait = 1.5 + rng.nextDouble() * 2.5;
    since = -1;
    winner = null;
    _show = 0;
    locked.fillRange(0, n, false);
    for (var i = 0; i < n; i++) {
      _botAt[i] = 0.28 + rng.nextDouble() * 0.32;
      _early[i] = rng.nextDouble() < 0.05 ? rng.nextDouble() * _wait : -1;
    }
  }

  @override
  void press(int i) {
    if (done || locked[i] || _show > 0) return;
    if (!fire) {
      locked[i] = true;
      return;
    }
    winner = i;
    wins[i]++;
    _show = 1.4;
  }

  @override
  void bot(int i, double dt) {
    if (fire ? since >= _botAt[i] : _early[i] >= 0 && _wait <= _early[i]) press(i);
  }

  @override
  void step(double dt) {
    if (_show > 0) {
      _show -= dt;
      if (_show <= 0) {
        if (round == rounds) {
          done = true;
        } else {
          round++;
          _arm();
        }
      }
      return;
    }
    if (!fire) {
      _wait -= dt;
      if (locked.every((l) => l)) _show = 1.2;
      if (_wait <= 0) {
        since = 0;
        cues.add('go');
      }
    } else {
      since += dt;
      if (since > 2 || locked.every((l) => l)) _show = 1.2;
    }
  }

  @override
  double score(int i) => wins[i].toDouble();

  @override
  String label(int i) => locked[i] ? 'фальстарт' : '${wins[i]}';

  @override
  void paint(Canvas canvas) {
    drawScenery(canvas, Arena.world, ground: 700);
    for (var i = 0; i < n; i++) {
      final x = 800 + (i - (n - 1) / 2) * 340;
      final shot = winner != null && winner != i;
      drawStickman(canvas, Offset(x, 760), 300, color(i),
          pose: shot
              ? Pose.fall
              : winner == i
                  ? Pose.aim
                  : Pose.stand,
          facing: x > 800 ? -1 : 1,
          tilt: shot ? -0.9 : 0);
      nameTag(canvas, i, Offset(x, 820));
    }
    drawText(canvas, 'Выстрел $round из $rounds', const Offset(800, 70), 46);
    final text = winner != null
        ? '${fighters[winner!].name} быстрее!'
        : _show > 0
            ? 'Мимо!'
            : fire
                ? 'ОГОНЬ!'
                : 'Жди…';
    drawText(canvas, text, const Offset(800, 260), fire ? 130 : 100,
        color: fire ? Pal.danger : Colors.white);
  }
}

// -------------------------------------------------------------- какой цвет

class ColorArena extends Arena {
  ColorArena(super.fighters, [super.rng]);
  static const cards = 16;
  static const words = ['КРАСНЫЙ', 'СИНИЙ', 'ЗЕЛЁНЫЙ', 'ЖЁЛТЫЙ'];
  int card = 0;
  int word = 0;
  int ink = 1;
  double _left = 1.5;
  bool taken = false;
  late final points = List<int>.filled(n, 0);
  late final locked = List<bool>.filled(n, false);
  late final _botAt = List<double?>.filled(n, null);
  double _age = 0;

  bool get match => word == ink;

  @override
  void press(int i) {
    if (done || card == 0 || locked[i] || taken) return;
    locked[i] = true;
    if (match) {
      points[i]++;
      taken = true;
      _left = min(_left, 0.5);
    } else {
      points[i]--;
    }
  }

  @override
  void bot(int i, double dt) {
    final at = _botAt[i];
    if (at != null && _age >= at) {
      _botAt[i] = null;
      press(i);
    }
  }

  @override
  void step(double dt) {
    _age += dt;
    _left -= dt;
    if (_left > 0) return;
    if (card == cards) {
      done = true;
      return;
    }
    card++;
    cues.add('tick');
    word = rng.nextInt(4);
    ink = rng.nextDouble() < 0.4 ? word : (word + 1 + rng.nextInt(3)) % 4;
    _left = 1.7;
    _age = 0;
    taken = false;
    locked.fillRange(0, n, false);
    for (var i = 0; i < n; i++) {
      _botAt[i] = match || rng.nextDouble() < 0.06
          ? 0.5 + rng.nextDouble() * 0.6
          : null;
    }
  }

  @override
  double score(int i) => points[i].toDouble();

  @override
  String label(int i) => '${points[i]}';

  @override
  void paint(Canvas canvas) {
    drawScenery(canvas, Arena.world, ground: 720);
    final box = RRect.fromRectAndRadius(
        const Rect.fromLTWH(350, 120, 900, 300), const Radius.circular(40));
    canvas.drawRRect(box, Paint()..color = Pal.paper);
    canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..color = Pal.ink);
    if (card == 0) {
      drawText(canvas, 'Слово = цвет? Жми!', const Offset(800, 270), 66);
    } else {
      drawText(canvas, words[word], const Offset(800, 270), 140,
          color: Color(Pal.playerColors[ink]));
      drawText(canvas, '$card / $cards', const Offset(800, 60), 46);
    }
    for (var i = 0; i < n; i++) {
      final x = 800 + (i - (n - 1) / 2) * 300;
      drawStickman(canvas, Offset(x, 780), 260, color(i),
          pose: locked[i]
              ? (match ? Pose.cheer : Pose.fall)
              : Pose.stand,
          t: time);
      nameTag(canvas, i, Offset(x, 830));
    }
  }
}
