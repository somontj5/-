import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/lines.dart';

/// Палитра в духе chess.com: тёмный тёплый фон, зелёный акцент.
class C {
  static const bg = Color(0xFF21201D);
  static const surface = Color(0xFF2B2926);
  static const surface2 = Color(0xFF383632);
  static const edge = Color(0xFF1A1917);
  static const green = Color(0xFF81B64C);
  static const greenEdge = Color(0xFF537A2C);
  static const text = Color(0xFFF4F3F1);
  static const sub = Color(0xFFA9A7A3);
  static const gold = Color(0xFFF2B33D);
  static const red = Color(0xFFE5534F);
  static const blue = Color(0xFF58A6EE);
  static const boardLight = Color(0xFFEEEED2);
  static const boardDark = Color(0xFF769656);
}

ThemeData buildTheme() {
  final base = ThemeData(brightness: Brightness.dark, useMaterial3: true);
  const scheme = ColorScheme.dark(
    primary: C.green,
    onPrimary: Color(0xFF14210A),
    secondary: C.gold,
    surface: C.surface,
    onSurface: C.text,
    surfaceContainerHighest: C.surface2,
    error: C.red,
  );
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    splashFactory: InkRipple.splashFactory,
    textTheme: base.textTheme.apply(bodyColor: C.text, displayColor: C.text),
    appBarTheme: const AppBarTheme(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle:
          TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.edge,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      height: 62,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: s.contains(WidgetState.selected) ? C.green : C.sub)),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          size: 26,
          color: s.contains(WidgetState.selected) ? C.green : C.sub)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: C.surface2,
      selectedColor: C.green,
      side: BorderSide.none,
      labelStyle: const TextStyle(
          fontSize: 13, fontWeight: FontWeight.w700, color: C.text),
      secondaryLabelStyle: const TextStyle(
          fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF14210A)),
      checkmarkColor: const Color(0xFF14210A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      showCheckmark: false,
    ),
    dividerColor: C.edge,
    snackBarTheme: SnackBarThemeData(
      backgroundColor: C.surface2,
      contentTextStyle: const TextStyle(color: C.text, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SlideFadeTransitions(),
      TargetPlatform.iOS: SlideFadeTransitions(),
      TargetPlatform.linux: SlideFadeTransitions(),
      TargetPlatform.macOS: SlideFadeTransitions(),
      TargetPlatform.windows: SlideFadeTransitions(),
      TargetPlatform.fuchsia: SlideFadeTransitions(),
    }),
    dialogTheme: DialogThemeData(
      backgroundColor: C.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// Крупная кнопка с нижней гранью, как на chess.com.
class ChunkyButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool primary;
  final bool compact;
  const ChunkyButton(
      {super.key,
      required this.label,
      this.icon,
      this.onPressed,
      this.primary = true,
      this.compact = false});

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    final bg = primary ? C.green : C.surface2;
    final edge = primary ? C.greenEdge : C.edge;
    final fg = primary ? const Color(0xFF14210A) : C.text;
    return Opacity(
      opacity: on ? 1 : 0.4,
      child: Container(
        decoration: BoxDecoration(
          color: edge,
          borderRadius: BorderRadius.circular(10),
        ),
        padding: const EdgeInsets.only(bottom: 4),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onPressed,
            child: Container(
              height: compact ? 44 : 52,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: fg, size: 22),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: fg,
                            fontSize: compact ? 15 : 17,
                            fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Плоская панель сообщения с цветной полосой слева.
class MessagePanel extends StatelessWidget {
  final String text;
  final Color color;
  const MessagePanel({super.key, required this.text, this.color = C.sub});

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: Container(
        decoration: BoxDecoration(
          color: C.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 5,
              decoration: BoxDecoration(
                color: color,
                borderRadius:
                    const BorderRadius.horizontal(left: Radius.circular(10)),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.25), end: Offset.zero)
                          .animate(anim),
                      child: child,
                    ),
                  ),
                  layoutBuilder: (cur, prev) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...prev, if (cur != null) cur],
                  ),
                  child: Text(text,
                      key: ValueKey(text),
                      style: const TextStyle(
                          fontSize: 15, height: 1.3, fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Точки серии: заполненные — чистые проходы.
class StreakDots extends StatelessWidget {
  final int n;
  final int total;
  final double size;
  const StreakDots({super.key, required this.n, required this.total, this.size = 10});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < total; i++)
        Container(
          width: size,
          height: size,
          margin: EdgeInsets.only(left: i == 0 ? 0 : size * 0.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < n ? C.gold : C.surface2,
          ),
        ),
    ]);
  }
}

/// Плитка с фигурой на клетках доски — значок линии.
class PieceTile extends StatelessWidget {
  final OpeningLine line;
  final bool locked;
  final double size;
  const PieceTile({super.key, required this.line, this.locked = false, this.size = 52});

  static String pieceOf(OpeningLine l) {
    // фигура последнего вашего хода
    for (var i = l.moves.length - 1; i >= 0; i--) {
      if (l.isUserPly(i)) {
        final c = l.moves[i][0];
        return 'KQRBN'.contains(c) ? c : 'P';
      }
    }
    return 'P';
  }

  @override
  Widget build(BuildContext context) {
    final p = pieceOf(line);
    final col = line.side == Side.white ? 'w' : 'b';
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(fit: StackFit.expand, children: [
          Column(children: [
            for (var r = 0; r < 2; r++)
              Expanded(
                child: Row(children: [
                  for (var c = 0; c < 2; c++)
                    Expanded(
                        child: ColoredBox(
                            color: (r + c) % 2 == 0 ? C.boardLight : C.boardDark)),
                ]),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.all(3),
            child: SvgPicture.asset('assets/pieces/$col$p.svg'),
          ),
          if (locked)
            Container(
              color: const Color(0xCC21201D),
              child: const Icon(Icons.lock, color: C.sub, size: 22),
            ),
        ]),
      ),
    );
  }
}

/// Переход между экранами: сдвиг справа с плавным появлением.
class SlideFadeTransitions extends PageTransitionsBuilder {
  const SlideFadeTransitions();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
      Animation<double> animation, Animation<double> secondary, Widget child) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0.12, 0), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }
}

/// Звёзды: заполненная звезда «выпрыгивает» с пружинкой.
class StarsRow extends StatelessWidget {
  final int n;
  final int total;
  final double size;
  const StarsRow({super.key, required this.n, required this.total, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      children: [for (var i = 0; i < total; i++) PopStar(on: i < n, size: size)],
    );
  }
}

class PopStar extends StatefulWidget {
  final bool on;
  final double size;
  const PopStar({super.key, required this.on, required this.size});

  @override
  State<PopStar> createState() => _PopStarState();
}

class _PopStarState extends State<PopStar> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700), value: 1);

  @override
  void didUpdateWidget(covariant PopStar old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween(begin: 0.2, end: 1.0)
          .animate(CurvedAnimation(parent: _c, curve: Curves.elasticOut)),
      child: Icon(widget.on ? Icons.star_rounded : Icons.star_outline_rounded,
          size: widget.size, color: widget.on ? C.gold : C.surface2),
    );
  }
}

/// Встряхивает ребёнка при каждом изменении [trigger] (неверный ход).
class Shake extends StatefulWidget {
  final int trigger;
  final Widget child;
  const Shake({super.key, required this.trigger, required this.child});

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 380), value: 1);

  @override
  void didUpdateWidget(covariant Shake old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        final t = _c.value;
        final dx = math.sin(t * math.pi * 6) * 9 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }
}

/// Плавное появление снизу.
class FadeIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + index.clamp(0, 6) * 60),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: c),
      ),
      child: child,
    );
  }
}
