import 'package:flutter/material.dart';

import 'sfx.dart';

/// Мультяшная палитра: яркое небо, белые таблички, толстый тёмный контур.
class Pal {
  static const ink = Color(0xFF1C2033);
  static const sky = Color(0xFF6FD0FF);
  static const skyLight = Color(0xFFCDF0FF);
  static const grass = Color(0xFF6CC93F);
  static const grassDark = Color(0xFF4C9E2B);
  static const paper = Color(0xFFFFFDF5);
  static const gold = Color(0xFFFFC83D);
  static const orange = Color(0xFFFF8A2A);
  static const danger = Color(0xFFE8394A);
  static const line = Color(0xFFB9B2A0);

  static const playerColors = <int>[
    0xFFEF3E4A, // красный
    0xFF2F7DF6, // синий
    0xFF2DB85A, // зелёный
    0xFFF5A300, // жёлтый
    0xFF9B4DE0, // фиолетовый
    0xFFF0609E, // розовый
  ];
  static const playerNames = [
    'Красный',
    'Синий',
    'Зелёный',
    'Жёлтый',
    'Фиолет',
    'Розовый',
  ];
}

const titleFont = 'RussoOne';

Color shade(Color c, [double t = 0.35]) => Color.lerp(c, Colors.black, t)!;
Color tint(Color c, [double t = 0.25]) => Color.lerp(c, Colors.white, t)!;

ThemeData buildTheme() => ThemeData(
  useMaterial3: true,
  fontFamily: titleFont,
  colorScheme: ColorScheme.fromSeed(
    seedColor: Pal.orange,
  ).copyWith(surface: Pal.paper, onSurface: Pal.ink),
  scaffoldBackgroundColor: Pal.sky,
  dialogTheme: DialogThemeData(
    backgroundColor: Pal.paper,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Pal.ink, width: 4),
    ),
  ),
  snackBarTheme: const SnackBarThemeData(
    backgroundColor: Pal.ink,
    behavior: SnackBarBehavior.floating,
  ),
);

/// Крупная объёмная кнопка с контуром.
class BigButton extends StatelessWidget {
  const BigButton(
    this.text, {
    super.key,
    required this.onTap,
    this.color = Pal.orange,
    this.icon,
    this.size = 18,
  });
  final String text;
  final VoidCallback? onTap;
  final Color color;
  final IconData? icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = onTap == null ? Pal.line : color;
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              Sfx.play('click');
              onTap!();
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Pal.ink, width: 3),
          boxShadow: [BoxShadow(color: shade(bg), offset: const Offset(0, 5))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: size + 6),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: size),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Белая табличка с контуром.
class Board2D extends StatelessWidget {
  const Board2D({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.color = Pal.paper,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: Pal.ink, width: 3),
      boxShadow: const [
        BoxShadow(color: Color(0x55000000), offset: Offset(0, 5)),
      ],
    ),
    child: child,
  );
}
