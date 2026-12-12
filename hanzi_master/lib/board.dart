import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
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
      final q = Offset(
        prev.dx + (cur.dx - prev.dx) * t,
        prev.dy + (cur.dy - prev.dy) * t,
      );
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

/// Положение иероглифа, которое «выбрал» пользователь: масштаб и сдвиг
/// относительно эталона. Пишите где угодно и любого (разумного) размера —
/// эталон подстраивается под вашу руку.
class StrokeFrame {
  const StrokeFrame(this.s, this.t);
  final double s;
  final Offset t;
  Offset toRef(Offset u) => (u - t) / s;
  Offset toUser(Offset r) => r * s + t;
}

/// Максимальный сдвиг центра иероглифа от центра поля (в единицах доски).
const double _kMaxShift = 170;
const double _kMinScale = 0.5;
const double _kMaxScale = 1.6;

/// Следит за написанным иероглифом: подбирает положение и размер по
/// принятым чертам и проверяет каждую новую черту уже в этом положении.
class StrokeTracker {
  StrokeFrame? frame;
  final List<List<Offset>> _refs = [];
  final List<List<Offset>> _users = [];
  double _refLen = 0;

  int get count => _refs.length;

  /// Пока принято мало длинных черт, положение ещё «плавающее».
  bool get _weak => frame == null || _refLen < 220;

  static Rect _bounds(Hanzi h) {
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final m in h.medians) {
      for (final p in m) {
        minX = math.min(minX, p.dx);
        maxX = math.max(maxX, p.dx);
        minY = math.min(minY, p.dy);
        maxY = math.max(maxY, p.dy);
      }
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  static double _clampRange(double v, double lo, double hi) =>
      lo <= hi ? v.clamp(lo, hi).toDouble() : (lo + hi) / 2;

  StrokeFrame? _fit(
    Hanzi h,
    List<List<Offset>> refs,
    List<List<Offset>> users,
    double prevScale,
  ) {
    const n = 16;
    final a = <Offset>[];
    final b = <Offset>[];
    for (var i = 0; i < refs.length; i++) {
      a.addAll(_resample(refs[i], n));
      b.addAll(_resample(users[i], n));
    }
    if (a.isEmpty) return null;
    var ma = Offset.zero, mb = Offset.zero;
    for (var i = 0; i < a.length; i++) {
      ma += a[i];
      mb += b[i];
    }
    ma /= a.length.toDouble();
    mb /= b.length.toDouble();
    var sxx = 0.0, sxy = 0.0;
    for (var i = 0; i < a.length; i++) {
      final da = a[i] - ma;
      final db = b[i] - mb;
      sxx += da.dx * da.dx + da.dy * da.dy;
      sxy += da.dx * db.dx + da.dy * db.dy;
    }
    var s = prevScale;
    if (sxx / a.length > 80 * 80) s = sxy / sxx;
    s = s.clamp(_kMinScale, _kMaxScale).toDouble();
    var t = mb - ma * s;

    // Центр иероглифа не уходит далеко от центра поля...
    const c = kBoard / 2;
    final loC = c - s * c - _kMaxShift, hiC = c - s * c + _kMaxShift;
    // ...и весь иероглиф должен помещаться на доске.
    final bb = _bounds(h);
    const margin = 50.0;
    final loB = -margin - s * bb.left, hiB = kBoard + margin - s * bb.right;
    final loY = -margin - s * bb.top, hiY = kBoard + margin - s * bb.bottom;
    double fit(double v, double lc, double hc, double lb, double hb) {
      final lo = math.max(lc, lb), hi = math.min(hc, hb);
      if (lo <= hi) return v.clamp(lo, hi).toDouble();
      return _clampRange(v, lc, hc);
    }

    t = Offset(fit(t.dx, loC, hiC, loB, hiB), fit(t.dy, loC, hiC, loY, hiY));
    return StrokeFrame(s, t);
  }

  bool _ok(Hanzi h, List<Offset> med, List<Offset> pts) {
    final StrokeFrame? f;
    if (_weak) {
      f = _fit(h, [..._refs, med], [..._users, pts], frame?.s ?? 1.0);
    } else {
      f = frame;
    }
    if (f == null) return false;
    return _matches(med, [for (final p in pts) f.toRef(p)]);
  }

  /// null — черта верная, иначе — причина ошибки.
  String? check(Hanzi h, int idx, List<Offset> user) {
    if (user.isEmpty) return 'Слишком короткая черта';
    final pts = user.length == 1 ? [user.first, user.first] : user;
    final med = h.medians[idx];
    if (_ok(h, med, pts)) return null;
    if (_length(med) > 140 && _ok(h, med.reversed.toList(), pts)) {
      return 'Неверное направление черты';
    }
    for (var j = idx + 1; j < h.medians.length; j++) {
      if (_ok(h, h.medians[j], pts)) {
        return 'Сейчас нужна другая черта (порядок черт)';
      }
    }
    return 'Неверная черта, попробуйте ещё раз';
  }

  /// Запоминает принятую черту и уточняет положение иероглифа.
  void accept(Hanzi h, int idx, List<Offset> user) {
    final pts = user.length == 1 ? [user.first, user.first] : user;
    _refs.add(h.medians[idx]);
    _users.add(pts);
    _refLen += _length(h.medians[idx]);
    frame = _fit(h, _refs, _users, frame?.s ?? 1.0);
  }
}

// ---------------------------------------------------------------------------
// Кисть: линия пользователя рисуется как мазок тушью
// ---------------------------------------------------------------------------

class BrushInk {
  BrushInk(this.body, this.a, this.ra, this.b, this.rb);
  final Path body;
  final Offset a;
  final double ra;
  final Offset b;
  final double rb;

  void paint(Canvas c, Paint p) {
    c.drawPath(body, p);
    c.drawCircle(a, ra, p);
    c.drawCircle(b, rb, p);
  }
}

double _smoothstep(double x) {
  final t = x.clamp(0.0, 1.0).toDouble();
  return t * t * (3 - 2 * t);
}

List<Offset> _smooth(List<Offset> p) {
  var cur = p;
  for (var pass = 0; pass < 2; pass++) {
    if (cur.length < 3) return cur;
    final out = <Offset>[cur.first];
    for (var i = 1; i < cur.length - 1; i++) {
      out.add((cur[i - 1] + cur[i] * 2 + cur[i + 1]) / 4);
    }
    out.add(cur.last);
    cur = out;
  }
  return cur;
}

/// Мазок кистью: начало — нажим, середина — полная ширина, конец сужается.
BrushInk makeBrush(List<Offset> raw, {double base = 46}) {
  if (raw.isEmpty) {
    return BrushInk(Path(), Offset.zero, 0, Offset.zero, 0);
  }
  final total = _length(raw);
  if (total < 14) {
    var c = Offset.zero;
    for (final p in raw) {
      c += p;
    }
    c /= raw.length.toDouble();
    final r = base * 0.5;
    return BrushInk(
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      c,
      0,
      c,
      0,
    );
  }
  final sm = _smooth(raw);
  final n = math.max(6, (_length(sm) / 7).round());
  final p = _resample(sm, n);
  final w = List<double>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    final u = i / (n - 1);
    var k = 1 + 0.14 * math.sin(math.pi * u);
    if (u < 0.12) k *= 0.55 + 0.45 * _smoothstep(u / 0.12);
    if (u > 0.72) k *= 1 - 0.82 * _smoothstep((u - 0.72) / 0.28);
    w[i] = math.max(4.0, base * k);
  }
  final left = <Offset>[];
  final right = <Offset>[];
  for (var i = 0; i < n; i++) {
    final a = p[math.max(0, i - 1)];
    final b = p[math.min(n - 1, i + 1)];
    var d = b - a;
    final len = d.distance;
    d = len < 1e-6 ? const Offset(1, 0) : d / len;
    final nrm = Offset(-d.dy, d.dx);
    left.add(p[i] + nrm * (w[i] / 2));
    right.add(p[i] - nrm * (w[i] / 2));
  }
  final path = Path()..moveTo(left.first.dx, left.first.dy);
  for (var i = 1; i < n; i++) {
    path.lineTo(left[i].dx, left[i].dy);
  }
  for (var i = n - 1; i >= 0; i--) {
    path.lineTo(right[i].dx, right[i].dy);
  }
  path.close();
  return BrushInk(path, p.first, w.first / 2, p.last, w.last / 2);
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
      p.lineTo(
        pts[i - 1].dx + (pts[i].dx - pts[i - 1].dx) * t,
        pts[i - 1].dy + (pts[i].dy - pts[i - 1].dy) * t,
      );
      return p;
    }
    p.lineTo(pts[i].dx, pts[i].dy);
    acc += seg;
  }
  return p;
}

/// Строгая проверка одной черты на эталонном месте (без свободного положения).
String? checkStroke(Hanzi h, int idx, List<Offset> user) {
  if (user.isEmpty) return 'Слишком короткая черта';
  final pts = user.length == 1 ? [user.first, user.first] : user;
  if (_matches(h.medians[idx], pts)) return null;
  if (_matches(h.medians[idx].reversed.toList(), pts) &&
      _length(h.medians[idx]) > 140) {
    return 'Неверное направление черты';
  }
  for (var j = idx + 1; j < h.medians.length; j++) {
    if (_matches(h.medians[j], pts)) {
      return 'Сейчас нужна другая черта (порядок черт)';
    }
  }
  return 'Неверная черта, попробуйте ещё раз';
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
    with TickerProviderStateMixin {
  int done = 0;
  List<Offset> _cur = [];
  List<Offset>? _wrong;
  final List<BrushInk> _ink = [];
  final StrokeTracker _tracker = StrokeTracker();
  int? _pointer;
  double _scale = 1;
  late final AnimationController _demo;
  late final AnimationController _fade;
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
    _fade =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 550),
          )
          ..addListener(() => setState(() {}))
          ..addStatusListener((s) {
            if (s == AnimationStatus.completed) {
              setState(() => _wrong = null);
            }
          });
  }

  @override
  void dispose() {
    _demo.dispose();
    _fade.dispose();
    super.dispose();
  }

  void playDemo() {
    if (done >= widget.hanzi.strokeCount) return;
    _demo.duration = Duration(milliseconds: 700 * widget.hanzi.strokeCount);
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
    _fade.stop();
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
    final reason = _tracker.check(widget.hanzi, done, user);
    if (reason == null) {
      _tracker.accept(widget.hanzi, done, user);
      setState(() {
        _ink.add(makeBrush(user));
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
      _fade.forward(from: 0);
      widget.onMistake?.call(reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, c) {
          _scale = c.maxWidth / kBoard;
          // Eager-распознаватель сразу забирает жест у прокрутки страницы:
          // пока водим пальцем по полю, экран не двигается.
          return RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    () => EagerGestureRecognizer(),
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _down,
              onPointerMove: _move,
              onPointerUp: _up,
              onPointerCancel: _cancel,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFFBF7EE),
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color: const Color(0xFF211D19),
                    width: 1.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _BoardPainter(
                      hanzi: widget.hanzi,
                      done: done,
                      ink: List.of(_ink),
                      cur: _cur,
                      wrong: _wrong,
                      wrongAlpha: 1 - _fade.value,
                      frame: _tracker.frame,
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
            ),
          );
        },
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.hanzi,
    required this.done,
    required this.ink,
    required this.cur,
    required this.wrong,
    required this.wrongAlpha,
    required this.frame,
    required this.ghost,
    required this.guide,
    required this.demo,
    required this.accent,
  });

  final Hanzi hanzi;
  final int done;
  final List<BrushInk> ink;
  final List<Offset> cur;
  final List<Offset>? wrong;
  final double wrongAlpha;
  final StrokeFrame? frame;
  final bool ghost;
  final bool guide;
  final double? demo;
  final Color accent;

  static const _inkColor = Color(0xFF1B1916);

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

    if (demo == null) {
      // Контур и подсказка «прилипают» к тому месту, где вы пишете.
      canvas.save();
      if (frame != null) {
        canvas.translate(frame!.t.dx, frame!.t.dy);
        canvas.scale(frame!.s);
      }
      if (ghost) {
        final gp = Paint()..color = const Color(0x1F000000);
        for (final p in paths) {
          canvas.drawPath(p, gp);
        }
      }
      if (guide && done < n) {
        canvas.drawPath(
          paths[done],
          Paint()..color = accent.withValues(alpha: 0.35),
        );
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
        canvas.drawCircle(
          m.first,
          34,
          Paint()..color = const Color(0xFF2E7D32),
        );
        canvas.drawCircle(m.first, 14, Paint()..color = Colors.white);
        if (m.length >= 2) {
          final a = m[m.length - 2];
          final b = m.last;
          final ang = math.atan2(b.dy - a.dy, b.dx - a.dx);
          final head = Path()
            ..moveTo(b.dx + math.cos(ang) * 40, b.dy + math.sin(ang) * 40)
            ..lineTo(
              b.dx + math.cos(ang + 2.4) * 40,
              b.dy + math.sin(ang + 2.4) * 40,
            )
            ..lineTo(
              b.dx + math.cos(ang - 2.4) * 40,
              b.dy + math.sin(ang - 2.4) * 40,
            )
            ..close();
          canvas.drawPath(head, Paint()..color = accent);
        }
      }
      canvas.restore();

      // Ваши черты — кистью, как вы их написали.
      final inkPaint = Paint()
        ..color = _inkColor
        ..isAntiAlias = true;
      for (final b in ink) {
        b.paint(canvas, inkPaint);
      }
    } else {
      final gp = Paint()..color = const Color(0x1F000000);
      for (final p in paths) {
        canvas.drawPath(p, gp);
      }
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
            ..color = Colors.black,
        );
        canvas.drawPath(
          paths[full],
          Paint()
            ..blendMode = BlendMode.srcIn
            ..color = const Color(0xFF1565C0),
        );
        canvas.restore();
      }
    }

    // Черта, которую пишете прямо сейчас, и неверная (она тает).
    if (cur.isNotEmpty) {
      makeBrush(cur).paint(canvas, Paint()..color = _inkColor);
    }
    if (wrong != null && wrongAlpha > 0) {
      makeBrush(wrong!).paint(
        canvas,
        Paint()
          ..color = const Color(
            0xFFB23B2E,
          ).withValues(alpha: 0.75 * wrongAlpha),
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BoardPainter old) => true;
}
