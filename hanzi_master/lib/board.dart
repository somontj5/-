import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'data.dart';

// ---------------------------------------------------------------------------
// Распознавание черты
// ---------------------------------------------------------------------------

double _length(List<Offset> p) {
  var l = 0.0;
  for (var i = 1; i < p.length; i++) {
    l += (p[i] - p[i - 1]).distance;
  }
  return l;
}

List<Offset> _resample(List<Offset> pts, int n) {
  if (pts.isEmpty) return List.filled(n, Offset.zero);
  final total = _length(pts);
  if (total < 1e-6) return List.filled(n, pts.first);
  final step = total / (n - 1);
  final out = <Offset>[pts.first];
  var acc = 0.0;
  var prev = pts.first;
  var i = 1;
  while (i < pts.length && out.length < n) {
    final cur = pts[i];
    final d = (cur - prev).distance;
    if (d <= 1e-9) {
      i++;
      continue;
    }
    if (acc + d >= step) {
      final t = (step - acc) / d;
      final q = Offset(prev.dx + (cur.dx - prev.dx) * t,
          prev.dy + (cur.dy - prev.dy) * t);
      out.add(q);
      prev = q;
      acc = 0;
    } else {
      acc += d;
      prev = cur;
      i++;
    }
  }
  while (out.length < n) {
    out.add(pts.last);
  }
  return out;
}

bool _matches(List<Offset> med, List<Offset> user) {
  final ml = _length(med);
  final ul = _length(user);
  if (ml < 140) {
    // Короткая черта (точка и т.п.)
    final mc = (med.first + med.last) / 2;
    final uc = (user.first + user.last) / 2;
    if ((mc - uc).distance > 120) return false;
    if (ul > 420) return false;
    return true;
  }
  if (ul < ml * 0.4 || ul > ml * 2.3) return false;
  const n = 24;
  final a = _resample(med, n);
  final b = _resample(user, n);
  var sum = 0.0;
  for (var i = 0; i < n; i++) {
    sum += (a[i] - b[i]).distance;
  }
  final avg = sum / n;
  if (avg > 105) return false;
  if ((a.first - b.first).distance > 180) return false;
  if ((a.last - b.last).distance > 200) return false;
  return true;
}

/// null — черта верная, иначе — причина ошибки.
String? checkStroke(Hanzi h, int idx, List<Offset> user) {
  if (user.isEmpty) return 'Слишком короткая черта';
  final pts = user.length == 1 ? [user.first, user.first] : user;
  if (_matches(h.medians[idx], pts)) return null;
  if (_matches(h.medians[idx].reversed.toList(), pts) &&
      _length(h.medians[idx]) > 140) {
    return 'Неверное направление черты';
  }
  for (var j = idx + 1; j < h.medians.length; j++) {
    if (_matches(h.medians[j], pts)) return 'Сейчас нужна другая черта (порядок черт)';
  }
  return 'Неверная черта, попробуйте ещё раз';
}

Path _partial(List<Offset> pts, double frac) {
  final total = _length(pts);
  final target = total * frac.clamp(0.0, 1.0);
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  var acc = 0.0;
  for (var i = 1; i < pts.length; i++) {
    final seg = (pts[i] - pts[i - 1]).distance;
    if (acc + seg >= target) {
      final t = seg == 0 ? 0 : (target - acc) / seg;
      p.lineTo(pts[i - 1].dx + (pts[i].dx - pts[i - 1].dx) * t,
          pts[i - 1].dy + (pts[i].dy - pts[i - 1].dy) * t);
      return p;
    }
    p.lineTo(pts[i].dx, pts[i].dy);
    acc += seg;
  }
  return p;
}

// ---------------------------------------------------------------------------
// Доска для письма
// ---------------------------------------------------------------------------

class WritingBoard extends StatefulWidget {
  const WritingBoard({
    super.key,
    required this.hanzi,
    this.ghost = false,
    this.guide = false,
    this.onStroke,
    this.onMistake,
    this.onComplete,
  });

  final Hanzi hanzi;

  /// Бледный контур всего иероглифа.
  final bool ghost;

  /// Подсвечивать следующую черту со стрелкой.
  final bool guide;
  final VoidCallback? onStroke;
  final void Function(String reason)? onMistake;
  final VoidCallback? onComplete;

  @override
  State<WritingBoard> createState() => WritingBoardState();
}

class WritingBoardState extends State<WritingBoard>
    with SingleTickerProviderStateMixin {
  int done = 0;
  List<Offset> _cur = [];
  List<Offset>? _wrong;
  Timer? _wrongTimer;
  int? _pointer;
  double _scale = 1;
  late final AnimationController _demo;
  bool _demoing = false;

  @override
  void initState() {
    super.initState();
    _demo = AnimationController(vsync: this)
      ..addListener(() => setState(() {}))
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          setState(() => _demoing = false);
        }
      });
  }

  @override
  void dispose() {
    _wrongTimer?.cancel();
    _demo.dispose();
    super.dispose();
  }

  void playDemo() {
    if (done >= widget.hanzi.strokeCount) return;
    _demo.duration =
        Duration(milliseconds: 700 * widget.hanzi.strokeCount);
    setState(() {
      _demoing = true;
      _cur = [];
    });
    _demo.forward(from: 0);
  }

  Offset _toBoard(Offset p) => p / _scale;

  void _down(PointerDownEvent e) {
    if (_demoing || done >= widget.hanzi.strokeCount || _pointer != null) {
      return;
    }
    _pointer = e.pointer;
    _wrongTimer?.cancel();
    setState(() {
      _wrong = null;
      _cur = [_toBoard(e.localPosition)];
    });
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    setState(() => _cur.add(_toBoard(e.localPosition)));
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _finish();
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    setState(() => _cur = []);
  }

  void _finish() {
    final user = List<Offset>.of(_cur);
    final reason = checkStroke(widget.hanzi, done, user);
    if (reason == null) {
      setState(() {
        done++;
        _cur = [];
      });
      widget.onStroke?.call();
      if (done >= widget.hanzi.strokeCount) {
        Future.delayed(const Duration(milliseconds: 450), () {
          if (mounted) widget.onComplete?.call();
        });
      }
    } else {
      setState(() {
        _wrong = user.length == 1 ? [user.first, user.first] : user;
        _cur = [];
      });
      _wrongTimer = Timer(const Duration(milliseconds: 450), () {
        if (mounted) setState(() => _wrong = null);
      });
      widget.onMistake?.call(reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, c) {
        _scale = c.maxWidth / kBoard;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _cancel,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFFBF7EE),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: const Color(0xFF211D19), width: 1.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: CustomPaint(
                size: Size.infinite,
                painter: _BoardPainter(
                  hanzi: widget.hanzi,
                  done: done,
                  cur: _cur,
                  wrong: _wrong,
                  ghost: widget.ghost,
                  guide: widget.guide,
                  demo: _demoing
                      ? _demo.value * widget.hanzi.strokeCount
                      : null,
                  accent: cs.primary,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.hanzi,
    required this.done,
    required this.cur,
    required this.wrong,
    required this.ghost,
    required this.guide,
    required this.demo,
    required this.accent,
  });

  final Hanzi hanzi;
  final int done;
  final List<Offset> cur;
  final List<Offset>? wrong;
  final bool ghost;
  final bool guide;
  final double? demo;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / kBoard;
    canvas.save();
    canvas.scale(s);

    // Сетка «ми цзы гэ»
    final grid = Paint()
      ..color = const Color(0x44A83228)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    void dashed(Offset a, Offset b) {
      const dash = 24.0;
      final total = (b - a).distance;
      final dir = (b - a) / total;
      for (var d = 0.0; d < total; d += dash * 2) {
        canvas.drawLine(a + dir * d, a + dir * math.min(d + dash, total), grid);
      }
    }

    dashed(const Offset(0, 0), const Offset(kBoard, kBoard));
    dashed(const Offset(kBoard, 0), const Offset(0, kBoard));
    dashed(const Offset(kBoard / 2, 0), const Offset(kBoard / 2, kBoard));
    dashed(const Offset(0, kBoard / 2), const Offset(kBoard, kBoard / 2));

    final paths = hanzi.paths;
    final n = paths.length;

    if (ghost || demo != null) {
      final gp = Paint()..color = const Color(0x1F000000);
      for (final p in paths) {
        canvas.drawPath(p, gp);
      }
    }

    if (demo == null) {
      final dark = Paint()..color = const Color(0xFF1F1F1F);
      for (var i = 0; i < done && i < n; i++) {
        canvas.drawPath(paths[i], dark);
      }
      if (guide && done < n) {
        canvas.drawPath(
            paths[done], Paint()..color = accent.withValues(alpha: 0.35));
        final m = hanzi.medians[done];
        final line = Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        final path = Path()..moveTo(m.first.dx, m.first.dy);
        for (final p in m.skip(1)) {
          path.lineTo(p.dx, p.dy);
        }
        canvas.drawPath(path, line);
        canvas.drawCircle(m.first, 34, Paint()..color = const Color(0xFF2E7D32));
        canvas.drawCircle(m.first, 14, Paint()..color = Colors.white);
        if (m.length >= 2) {
          final a = m[m.length - 2];
          final b = m.last;
          final ang = math.atan2(b.dy - a.dy, b.dx - a.dx);
          final head = Path()
            ..moveTo(b.dx + math.cos(ang) * 40, b.dy + math.sin(ang) * 40)
            ..lineTo(b.dx + math.cos(ang + 2.4) * 40, b.dy + math.sin(ang + 2.4) * 40)
            ..lineTo(b.dx + math.cos(ang - 2.4) * 40, b.dy + math.sin(ang - 2.4) * 40)
            ..close();
          canvas.drawPath(head, Paint()..color = accent);
        }
      }
    } else {
      final prog = demo!.clamp(0.0, n.toDouble());
      final full = prog.floor();
      final blue = Paint()..color = const Color(0xFF1565C0);
      for (var i = 0; i < full && i < n; i++) {
        canvas.drawPath(paths[i], blue);
      }
      if (full < n) {
        final frac = prog - full;
        final part = _partial(hanzi.medians[full], frac);
        canvas.saveLayer(const Rect.fromLTWH(0, 0, kBoard, kBoard), Paint());
        canvas.drawPath(
            part,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 150
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..color = Colors.black);
        canvas.drawPath(
            paths[full],
            Paint()
              ..blendMode = BlendMode.srcIn
              ..color = const Color(0xFF1565C0));
        canvas.restore();
      }
    }

    // Линия пользователя
    void drawLine(List<Offset> pts, Color color) {
      if (pts.isEmpty) return;
      final p = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (pts.length == 1) {
        canvas.drawCircle(pts.first, 15, Paint()..color = color);
        return;
      }
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final q in pts.skip(1)) {
        path.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(path, p);
    }

    drawLine(cur, const Color(0xFF263238));
    if (wrong != null) drawLine(wrong!, const Color(0xCCD32F2F));

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}
