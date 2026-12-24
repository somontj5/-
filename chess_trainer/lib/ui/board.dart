import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../logic/analysis.dart' show Mark;
import '../logic/engine.dart';
import 'mark_style.dart';

const kLight = Color(0xFFEEEED2);
const kDark = Color(0xFF769656);

/// Клетки, на которые может пойти фигура с [sq].
Set<String> legalTargets(ch.Chess g, String sq) =>
    g.generate_moves({'square': sq}).map((m) => m.toAlgebraic).toSet();

/// Партия после [n] полуходов.
ch.Chess gameAt(List<String> sans, int n) {
  final g = ch.Chess();
  for (var i = 0; i < n && i < sans.length; i++) {
    final m = moveFromSan(g, sans[i]);
    if (m == null) break;
    g.make_move(m);
  }
  return g;
}

/// Клетки последнего хода после [n] полуходов.
Set<String> lastMoveAt(List<String> sans, int n) {
  if (n <= 0 || n > sans.length) return {};
  final g = gameAt(sans, n - 1);
  final m = moveFromSan(g, sans[n - 1]);
  return m == null ? {} : {m.fromAlgebraic, m.toAlgebraic};
}

/// Экран партии: содержимое по центру, доска не шире 560 и не выше экрана.
class GameBody extends StatelessWidget {
  final List<Widget> children;
  const GameBody({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 20),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      );
    });
  }
}

/// Кнопки просмотра партии: в начало, назад, вперёд, в конец.
class HistoryBar extends StatelessWidget {
  final int total;
  final int? viewPly; // null — текущая позиция
  final void Function(int?) onView;
  const HistoryBar(
      {super.key, required this.total, required this.viewPly, required this.onView});

  @override
  Widget build(BuildContext context) {
    final cur = viewPly ?? total;
    Widget b(IconData i, bool on, VoidCallback f, String tip) => Expanded(
          child: IconButton.filledTonal(
            tooltip: tip,
            onPressed: on ? f : null,
            icon: Icon(i),
          ),
        );
    return Row(children: [
      b(Icons.first_page, cur > 0, () => onView(0), 'В начало'),
      const SizedBox(width: 6),
      b(Icons.chevron_left, cur > 0, () => onView(cur - 1), 'Назад'),
      const SizedBox(width: 6),
      b(Icons.chevron_right, cur < total,
          () => onView(cur + 1 >= total ? null : cur + 1), 'Вперёд'),
      const SizedBox(width: 6),
      b(Icons.last_page, cur < total, () => onView(null), 'К текущему ходу'),
    ]);
  }
}

class BoardView extends StatefulWidget {
  final ch.Chess game;
  final bool flipped;
  final String? selected;
  final Set<String> targets;
  final Set<String> lastMove;
  final Set<String> hint;
  final String? error;
  final List<String>? arrow; // [откуда, куда]
  final Map<String, Mark> badges; // клетка → значок класса хода
  final Set<String> premove; // отложенный ход: [откуда, куда]
  final void Function(String square) onTap;

  /// Можно ли тащить фигуры пальцем (только на экранах без прокрутки).
  final bool draggable;

  const BoardView({
    super.key,
    required this.game,
    required this.onTap,
    this.flipped = false,
    this.selected,
    this.targets = const {},
    this.lastMove = const {},
    this.hint = const {},
    this.error,
    this.arrow,
    this.badges = const {},
    this.premove = const {},
    this.draggable = false,
  });

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _Pc {
  final int id;
  String sq;
  final String key; // цвет+тип, например wN
  _Pc(this.id, this.sq, this.key);
}

class _BoardViewState extends State<BoardView> {
  final List<_Pc> _pcs = [];
  final List<_Pc> _dying = []; // взятые фигуры: растворяются
  String? _dragFrom;
  Offset _dragAt = Offset.zero;
  Offset _down = Offset.zero; // где палец коснулся доски
  String? _dropped; // фигуру донесли пальцем — не проигрываем скольжение
  int _nextId = 0;
  String _sig = '';

  ch.Chess get game => widget.game;
  bool get flipped => widget.flipped;
  String? get selected => widget.selected;
  Set<String> get targets => widget.targets;
  Set<String> get lastMove => widget.lastMove;
  Set<String> get hint => widget.hint;
  Set<String> get premove => widget.premove;
  Map<String, Mark> get badges => widget.badges;
  String? get error => widget.error;
  List<String>? get arrow => widget.arrow;
  void Function(String) get onTap => widget.onTap;

  static const _files = 'abcdefgh';

  /// Сопоставляет фигуры новой позиции со старыми, чтобы ходы были плавными.
  void _sync() {
    final now = <String, String>{};
    for (var f = 0; f < 8; f++) {
      for (var r = 1; r <= 8; r++) {
        final sq = '${_files[f]}$r';
        final p = game.get(sq);
        if (p != null) {
          now[sq] =
              '${p.color == ch.Color.WHITE ? 'w' : 'b'}${p.type.name.toUpperCase()}';
        }
      }
    }
    final sig = (now.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
        .map((e) => '${e.key}${e.value}')
        .join();
    if (sig == _sig) return;
    _sig = sig;
    final free = Map<String, String>.of(now);
    final keep = <_Pc>[];
    final loose = <_Pc>[];
    for (final o in _pcs) {
      if (free[o.sq] == o.key) {
        free.remove(o.sq);
        keep.add(o);
      } else {
        loose.add(o);
      }
    }
    int dist(String a, String b) {
      final dx = (_files.indexOf(a[0]) - _files.indexOf(b[0])).abs();
      final dy = (int.parse(a[1]) - int.parse(b[1])).abs();
      return dx > dy ? dx : dy;
    }

    final moved = <_Pc>[];
    for (final e in free.entries.toList()) {
      _Pc? best;
      for (final o in loose) {
        if (o.key != e.value) continue;
        if (best == null || dist(o.sq, e.key) < dist(best.sq, e.key)) best = o;
      }
      if (best != null) {
        loose.remove(best);
        best.sq = e.key;
        moved.add(best);
      } else {
        moved.add(_Pc(_nextId++, e.key, e.value));
      }
    }
    // Одна пропавшая фигура — взятие. Много — это перемотка, без эффектов.
    _dying
      ..clear()
      ..addAll(loose.length == 1 && keep.isNotEmpty ? loose : const []);
    _pcs
      ..clear()
      ..addAll(keep)
      ..addAll(moved);
  }

  /// Левый верхний угол клетки.
  Offset _pos(String sq, double cell) {
    final f = _files.indexOf(sq[0]), r = int.parse(sq[1]);
    return Offset((flipped ? 7 - f : f) * cell, (flipped ? r - 1 : 8 - r) * cell);
  }

  String? _squareAt(Offset p, double cell) {
    final c = (p.dx / cell).floor(), r = (p.dy / cell).floor();
    if (c < 0 || c > 7 || r < 0 || r > 7) return null;
    return '${_files[flipped ? 7 - c : c]}${flipped ? r + 1 : 8 - r}';
  }

  Widget _piece(_Pc p) => Padding(
        padding: const EdgeInsets.all(1),
        child: SvgPicture.asset('assets/pieces/${p.key}.svg'),
      );

  Widget _pieces(double cell) {
    return Stack(clipBehavior: Clip.none, children: [
      for (final p in _dying)
        Positioned(
          key: ValueKey('dead-${p.id}'),
          left: _pos(p.sq, cell).dx,
          top: _pos(p.sq, cell).dy,
          width: cell,
          height: cell,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: 0),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInCubic,
            builder: (_, v, child) => Opacity(
                opacity: v,
                child: Transform.scale(scale: 0.5 + v / 2, child: child)),
            child: _piece(p),
          ),
        ),
      for (final p in _pcs)
        AnimatedPositioned(
          key: ValueKey(p.id),
          duration: p.sq == _dropped
              ? Duration.zero
              : const Duration(milliseconds: 240),
          curve: Curves.easeInOutCubic,
          left: _pos(p.sq, cell).dx,
          top: _pos(p.sq, cell).dy,
          width: cell,
          height: cell,
          child: Opacity(
            opacity: p.sq == _dragFrom && p.sq == selected ? 0.3 : 1,
            child: AnimatedScale(
              scale: p.sq == selected ? 1.12 : 1,
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutBack,
              child: _piece(p),
            ),
          ),
        ),
      // Значок появляется, когда фигура доехала, и не вылезает за край доски.
      for (final e in badges.entries)
        Positioned(
          key: ValueKey('badge-${e.key}-${e.value.name}'),
          left: (_pos(e.key, cell).dx + cell * 0.66)
              .clamp(0.0, cell * (8 - 0.44)),
          top: (_pos(e.key, cell).dy - cell * 0.14)
              .clamp(0.0, cell * (8 - 0.44)),
          width: cell * 0.44,
          height: cell * 0.44,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 500),
            curve: const Interval(0.45, 1, curve: Curves.easeOutBack),
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: MarkBadge(mark: e.value, size: cell * 0.44),
          ),
        ),
      if (_dragFrom != null && _dragFrom == selected)
        for (final p in _pcs.where((p) => p.sq == _dragFrom))
          Positioned(
            left: _dragAt.dx - cell * 0.8,
            top: _dragAt.dy - cell * 1.25,
            width: cell * 1.6,
            height: cell * 1.6,
            child: _piece(p),
          ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    _sync();
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (_, box) {
        final cell = box.maxWidth / 8;
        final board = ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                children: [
                  for (var r = 0; r < 8; r++)
                    Expanded(
                      child: Row(
                        children: [
                          for (var c = 0; c < 8; c++)
                            Expanded(child: _square(r, c)),
                        ],
                      ),
                    ),
                ],
              ),
              IgnorePointer(
                child: Column(children: [
                  for (var r = 0; r < 8; r++)
                    Expanded(
                      child: Row(children: [
                        for (var c = 0; c < 8; c++)
                          Expanded(child: _target(r, c)),
                      ]),
                    ),
                ]),
              ),
              IgnorePointer(child: _pieces(cell)),
              if (arrow != null)
                IgnorePointer(
                  child: CustomPaint(painter: _ArrowPainter(arrow!, flipped)),
                ),
            ],
          ),
        );
        if (!widget.draggable) return board;
        return GestureDetector(
          // Начало берём по касанию: к старту жеста палец уже уехал.
          onPanDown: (d) => _down = d.localPosition,
          onPanStart: (d) {
            final sq = _squareAt(_down, cell);
            if (sq == null || game.get(sq) == null) return;
            // Чужая фигура под боем — не начало перетаскивания (иначе это взятие).
            if (selected != sq && targets.contains(sq)) return;
            if (selected != sq) onTap(sq);
            setState(() {
              _dragFrom = sq;
              _dragAt = d.localPosition;
              _dropped = null;
            });
          },
          onPanUpdate: (d) {
            if (_dragFrom != null) setState(() => _dragAt = d.localPosition);
          },
          onPanEnd: (_) {
            final from = _dragFrom;
            if (from == null) return;
            final to = _squareAt(_dragAt, cell);
            setState(() => _dragFrom = null);
            // Легальность проверяет обработчик касания.
            if (to != null && to != from) {
              _dropped = to;
              onTap(to);
            }
          },
          onPanCancel: () => setState(() => _dragFrom = null),
          child: board,
        );
      }),
    );
  }

  Widget _target(int r, int c) {
    final file = flipped ? 7 - c : c;
    final rank = flipped ? r : 7 - r;
    final sq = '${'abcdefgh'[file]}${rank + 1}';
    if (!targets.contains(sq)) return const SizedBox.shrink();
    final piece = game.get(sq);
    return Center(
      child: FractionallySizedBox(
        widthFactor: piece == null ? 0.3 : 0.9,
        heightFactor: piece == null ? 0.3 : 0.9,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: piece == null ? const Color(0x66000000) : null,
            border: piece == null
                ? null
                : Border.all(color: const Color(0x88000000), width: 3),
          ),
        ),
      ),
    );
  }

  Widget _square(int r, int c) {
    final file = flipped ? 7 - c : c;
    final rank = flipped ? r : 7 - r;
    final sq = '${'abcdefgh'[file]}${rank + 1}';
    final dark = (file + rank) % 2 == 0;
    var color = dark ? kDark : kLight;
    if (lastMove.contains(sq)) {
      color = Color.alphaBlend(const Color(0x88F5F56A), color);
    }
    // Клетка хода окрашивается в цвет оценки.
    final mark = badges[sq];
    if (mark != null) {
      color = Color.alphaBlend(markColor(mark).withValues(alpha: 0.55), color);
    }
    if (hint.contains(sq)) {
      color = Color.alphaBlend(const Color(0xB03D8BFF), color);
    }
    if (premove.contains(sq)) {
      color = Color.alphaBlend(const Color(0xB0E05A2B), color);
    }
    if (selected == sq) {
      color = Color.alphaBlend(const Color(0xA0FFD54F), color);
    }
    if (error == sq) {
      color = Color.alphaBlend(const Color(0xC0E53935), color);
    }
    final txt = dark ? kLight : kDark;
    final p = game.get(sq);
    final check =
        p != null && p.type.name == 'k' && p.color == game.turn && game.in_check;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _dropped = null;
        onTap(sq);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: color,
          gradient: check
              ? RadialGradient(
                  colors: [const Color(0xFFE53935), color], stops: const [0.25, 1])
              : null,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (c == 0)
              Positioned(
                left: 2,
                top: 1,
                child: Text('${rank + 1}',
                    style: TextStyle(fontSize: 10, color: txt, fontWeight: FontWeight.w800)),
              ),
            if (r == 7)
              Positioned(
                right: 2,
                bottom: 0,
                child: Text('abcdefgh'[file],
                    style: TextStyle(fontSize: 10, color: txt, fontWeight: FontWeight.w800)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Общая логика выбора фигуры и хода касанием, с отложенным ходом (премув).
mixin BoardTapper<T extends StatefulWidget> on State<T> {
  ch.Chess get game;
  String? selected;
  Set<String> targets = {};

  /// Отложенный ход: [откуда, куда].
  List<String>? pre;

  bool get canMove;

  /// Можно ли сейчас готовить ход, пока думает соперник.
  bool get canPremove => false;

  /// Цвет игрока для отложенного хода.
  ch.Color get myColor => ch.Color.WHITE;

  /// Просматривается прошлая позиция — касания отключены.
  bool get viewingHistory => false;

  /// Вызывается, когда игрок выбрал ход.
  void onUserMove(ch.Move move);

  /// Клетки, куда можно пойти фигурой с [sq] в очередь (ход соперника не учитывается).
  Set<String> _preTargets(String sq) {
    try {
      final parts = game.fen.split(' ');
      parts[1] = myColor == ch.Color.WHITE ? 'w' : 'b';
      parts[3] = '-';
      final g = ch.Chess.fromFEN(parts.join(' '), check_validity: false);
      return legalTargets(g, sq);
    } catch (_) {
      return {};
    }
  }

  /// Делает отложенный ход, если он стал возможен. Вызывать после хода соперника.
  bool runPremove() {
    final p = pre;
    if (p == null) return false;
    pre = null;
    selected = null;
    targets = {};
    if (!canMove) return false;
    final m = moveFromSquares(game, p[0], p[1]);
    if (m == null) return false;
    onUserMove(m);
    return true;
  }

  void handleTap(String sq) {
    if (viewingHistory) return;
    if (!canMove) {
      if (!canPremove) return;
      final p = game.get(sq);
      if (selected != null && targets.contains(sq)) {
        setState(() {
          pre = [selected!, sq];
          selected = null;
          targets = {};
        });
      } else if (p != null && p.color == myColor) {
        setState(() {
          pre = null;
          selected = sq;
          targets = _preTargets(sq);
        });
      } else {
        setState(() {
          pre = null;
          selected = null;
          targets = {};
        });
      }
      return;
    }
    pre = null;
    if (selected != null && targets.contains(sq)) {
      final m = moveFromSquares(game, selected!, sq);
      selected = null;
      targets = {};
      if (m != null) onUserMove(m);
      return;
    }
    final p = game.get(sq);
    if (p != null && p.color == game.turn) {
      setState(() {
        selected = sq;
        targets = legalTargets(game, sq);
      });
    } else {
      setState(() {
        selected = null;
        targets = {};
      });
    }
  }
}

class _ArrowPainter extends CustomPainter {
  final List<String> a;
  final bool flipped;
  _ArrowPainter(this.a, this.flipped);

  Offset _c(String sq, double cell) {
    final f = 'abcdefgh'.indexOf(sq[0]);
    final r = int.parse(sq[1]) - 1;
    final col = flipped ? 7 - f : f;
    final row = flipped ? r : 7 - r;
    return Offset((col + 0.5) * cell, (row + 0.5) * cell);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    final p1 = _c(a[0], cell), p2 = _c(a[1], cell);
    final d = p2 - p1;
    final len = d.distance;
    if (len == 0) return;
    final u = d / len;
    final n = Offset(-u.dy, u.dx);
    final w = cell * 0.13, head = cell * 0.42;
    final tip = p2 - u * (cell * 0.12);
    final base = tip - u * head;
    final path = Path()
      ..moveTo(p1.dx + n.dx * w, p1.dy + n.dy * w)
      ..lineTo(base.dx + n.dx * w, base.dy + n.dy * w)
      ..lineTo(base.dx + n.dx * w * 2.3, base.dy + n.dy * w * 2.3)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(base.dx - n.dx * w * 2.3, base.dy - n.dy * w * 2.3)
      ..lineTo(base.dx - n.dx * w, base.dy - n.dy * w)
      ..lineTo(p1.dx - n.dx * w, p1.dy - n.dy * w)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xD9F2B33D));
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter o) =>
      o.a[0] != a[0] || o.a[1] != a[1] || o.flipped != flipped;
}
