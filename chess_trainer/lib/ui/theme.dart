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
    return Container(
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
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
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 15, height: 1.3, fontWeight: FontWeight.w600)),
            ),
          ),
        ]),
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
