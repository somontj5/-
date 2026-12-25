import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../logic/clock.dart';
import 'analysis_panel.dart';
import 'theme.dart';

/// Экран партии: доска строго по центру, сверху и снизу — игроки с часами.
class GameLayout extends StatelessWidget {
  final List<String> sans;
  final Widget top, bottom; // PlayerBar соперника и свой
  final Widget board;
  final double? evalShare; // null — анализ выключен
  final List<Widget> actions;
  final Widget? overlay; // итог партии поверх доски
  final Widget? banner; // например, «связь потеряна»
  final int? viewing; // сколько полуходов сейчас на доске
  final void Function(int ply)? onView; // касание хода в записи
  final Widget? coach; // комментарии над доской

  const GameLayout({
    super.key,
    required this.sans,
    required this.top,
    required this.bottom,
    required this.board,
    required this.actions,
    this.evalShare,
    this.overlay,
    this.banner,
    this.viewing,
    this.onView,
    this.coach,
  });

  static const _edge = 60.0; // одинаково сверху и снизу — доска по центру
  static const _bar = 52.0;
  static const _eval = 14.0;
  static const _talk = 112.0; // не меньше стольки под комментарии

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          SizedBox(
            height: coach == null ? _edge : 32,
            child: banner ??
                _MoveStrip(sans: sans, viewing: viewing, onView: onView),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final side = [
                  box.maxWidth - 12,
                  box.maxHeight -
                      2 * (_bar + _eval) -
                      (coach == null ? 0 : _talk - _eval),
                  560.0,
                ].reduce((a, b) => a < b ? a : b).clamp(80.0, 560.0);
                return Center(
                  child: SizedBox(
                    width: side,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (coach != null)
                          Expanded(child: coach!),
                        SizedBox(height: _bar, child: top),
                        if (coach == null) const SizedBox(height: _eval),
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            board,
                            if (overlay != null)
                              Positioned.fill(child: overlay!),
                          ],
                        ),
                        SizedBox(
                          height: _eval,
                          child: evalShare == null || coach != null
                              ? null
                              : Center(
                                  child: EvalBar(
                                    whiteShare: evalShare!,
                                    height: 6,
                                  ),
                                ),
                        ),
                        SizedBox(height: _bar, child: bottom),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(
            height: coach == null ? _edge : 52,
            child: Row(children: [for (final a in actions) Expanded(child: a)]),
          ),
        ],
      ),
    );
  }
}

/// Запись партии одной прокручиваемой строкой.
class _MoveStrip extends StatelessWidget {
  final List<String> sans;
  final int? viewing;
  final void Function(int)? onView;
  const _MoveStrip({required this.sans, this.viewing, this.onView});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        height: 28,
        child: ListView(
          scrollDirection: Axis.horizontal,
          reverse: true, // всегда виден последний ход
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (var i = sans.length - 1; i >= 0; i--)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onView == null ? null : () => onView!(i + 1),
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.only(right: i.isOdd ? 8 : 2),
                    child: Text(
                      i.isEven ? '${i ~/ 2 + 1}. ${sans[i]} ' : sans[i],
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: i == (viewing ?? sans.length) - 1
                            ? C.text
                            : C.sub,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Имя, взятые фигуры и часы одной стороны.
class PlayerBar extends StatelessWidget {
  final String name;
  final bool white;
  final ch.Chess game;
  final ChessClock clock;
  final bool active; // сейчас ход этой стороны
  final bool thinking;

  const PlayerBar({
    super.key,
    required this.name,
    required this.white,
    required this.game,
    required this.clock,
    required this.active,
    this.thinking = false,
  });

  static const _start = {'p': 8, 'n': 2, 'b': 2, 'r': 2, 'q': 1};
  static const _val = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9};

  @override
  Widget build(BuildContext context) {
    final mine = <String, int>{}, theirs = <String, int>{};
    for (var i = 0; i <= 119; i++) {
      if ((i & 0x88) != 0) continue;
      final p = game.board[i];
      if (p == null) continue;
      final m = (p.color == ch.Color.WHITE) == white ? mine : theirs;
      m[p.type.name] = (m[p.type.name] ?? 0) + 1;
    }
    var diff = 0;
    final taken = <String>[];
    for (final t in _start.keys) {
      diff += ((mine[t] ?? 0) - (theirs[t] ?? 0)) * _val[t]!;
      for (var i = theirs[t] ?? 0; i < _start[t]!; i++) {
        taken.add('${white ? 'b' : 'w'}${t.toUpperCase()}');
      }
    }
    return Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: white ? const Color(0xFFEDEBE6) : const Color(0xFF454240),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active ? C.green : Colors.transparent,
              width: 2.5,
            ),
          ),
          padding: const EdgeInsets.all(2),
          child: SvgPicture.asset('assets/pieces/${white ? 'w' : 'b'}K.svg'),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (thinking)
                    const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                ],
              ),
              SizedBox(
                height: 16,
                child: ClipRect(
                  child: Row(
                    children: [
                      for (final (i, k) in taken.indexed)
                        Align(
                          widthFactor: i + 1 < taken.length && taken[i + 1] == k
                              ? 0.45
                              : 0.9,
                          child: SvgPicture.asset(
                            'assets/pieces/$k.svg',
                            width: 15,
                            height: 15,
                          ),
                        ),
                      if (diff > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 5),
                          child: Text(
                            '+$diff',
                            style: const TextStyle(
                              fontSize: 12,
                              color: C.sub,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (clock.tc.timed)
          ListenableBuilder(
            listenable: clock,
            builder: (_, __) {
              final left = clock.left(white);
              final low = left.inSeconds < 20;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 96,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: active
                      ? (low ? C.red : const Color(0xFFF4F3F1))
                      : C.surface2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  ChessClock.format(left),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: active
                        ? (low ? Colors.white : C.bg)
                        : (low ? C.red : C.sub),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Кнопка нижней панели партии.
class GameAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const GameAction(this.icon, this.label, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkResponse(
        onTap: onTap,
        radius: 36,
        child: Center(
          child: Icon(
            icon,
            size: 28,
            color: onTap == null ? C.sub.withValues(alpha: 0.3) : C.text,
          ),
        ),
      ),
    );
  }
}

/// Карточка итога, выезжающая поверх доски. Крестиком убирается.
class ResultCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback? onReview;
  final VoidCallback? onAgain;
  final VoidCallback onClose;
  const ResultCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onClose,
    this.onReview,
    this.onAgain,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      // Сначала даём увидеть решающий ход.
      curve: const Interval(0.4, 1, curve: Curves.easeOutBack),
      builder: (_, v, child) => IgnorePointer(
        ignoring: v < 0.5,
        child: Opacity(
          opacity: v.clamp(0, 1),
          child: Transform.scale(scale: 0.8 + 0.2 * v, child: child),
        ),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Container(
            width: 280,
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            decoration: BoxDecoration(
              color: C.surface.withValues(alpha: 0.97),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(color: Color(0x88000000), blurRadius: 24),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Закрыть',
                    onPressed: onClose,
                    icon: const Icon(Icons.close, color: C.sub),
                  ),
                ),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: C.sub,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                const SizedBox(height: 16),
                if (onReview != null)
                  ChunkyButton(
                    icon: Icons.analytics_outlined,
                    label: 'Разбор партии',
                    onPressed: onReview,
                  ),
                if (onAgain != null) ...[
                  const SizedBox(height: 8),
                  ChunkyButton(
                    primary: false,
                    icon: Icons.refresh,
                    label: 'Реванш',
                    onPressed: onAgain,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Вибрация и щелчок на ход.
void moveFeedback(ch.Move m) {
  if (m.captured != null) {
    HapticFeedback.mediumImpact();
  } else {
    HapticFeedback.selectionClick();
  }
  SystemSound.play(SystemSoundType.click);
}

/// Выбор фигуры при превращении пешки. null — отмена.
Future<ch.Move?> pickPromotion(
  BuildContext context,
  ch.Chess game,
  ch.Move m,
) async {
  final col = game.turn == ch.Color.WHITE ? 'w' : 'b';
  final type = await showDialog<String>(
    context: context,
    builder: (c) => Dialog(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in const ['q', 'r', 'b', 'n'])
              Flexible(
                child: IconButton(
                  onPressed: () => Navigator.pop(c, t),
                  icon: SvgPicture.asset(
                    'assets/pieces/$col${t.toUpperCase()}.svg',
                    width: 52,
                    height: 52,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (type == null) return null;
  for (final x in game.generate_moves({'square': m.fromAlgebraic})) {
    if (x.toAlgebraic == m.toAlgebraic && x.promotion?.name == type) return x;
  }
  return null;
}

Future<bool> confirm(BuildContext context, String title) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Нет'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Да'),
          ),
        ],
      ),
    ) ??
    false;
