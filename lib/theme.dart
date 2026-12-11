import 'package:flutter/material.dart';

/// Палитра взята с самой карты: пергамент, чёрная тушь и один красный акцент.
class Pal {
  static const paper = Color(0xFFF3ECDB);
  static const paperDark = Color(0xFFE5DBC0);
  static const paperLight = Color(0xFFFAF6EA);
  static const ink = Color(0xFF1F1B15);
  static const inkSoft = Color(0xFF5E5547);
  static const accent = Color(0xFF9B2F23);
  static const good = Color(0xFF3D6A3A);
  static const gold = Color(0xFFB4852A);

  static const playerColors = <int>[
    0xFFA23B2E, // кирпичный
    0xFF2F5D8A, // синий
    0xFF4B7A3C, // зелёный
    0xFFC08A1E, // охра
    0xFF6B4A7A, // сливовый
    0xFF2F7A78, // морская волна
  ];
}

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: Pal.ink,
    onPrimary: Pal.paper,
    secondary: Pal.accent,
    onSecondary: Pal.paperLight,
    error: Pal.accent,
    onError: Pal.paperLight,
    surface: Pal.paper,
    onSurface: Pal.ink,
  );

  const border = BorderSide(color: Pal.ink, width: 2);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(8));

  TextStyle head(double size) => TextStyle(
        fontFamily: 'Oswald',
        fontSize: size,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: Pal.ink,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Pal.paper,
    fontFamily: 'PTSans',
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Pal.paper,
      foregroundColor: Pal.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: head(22),
      shape: const Border(bottom: border),
    ),
    textTheme: TextTheme(
      displaySmall: head(34),
      headlineMedium: head(28),
      headlineSmall: head(24),
      titleLarge: head(20),
      titleMedium: const TextStyle(
          fontFamily: 'PTSans', fontSize: 17, fontWeight: FontWeight.w700),
      bodyLarge: const TextStyle(fontSize: 16, height: 1.35),
      bodyMedium: const TextStyle(fontSize: 14.5, height: 1.35),
      labelLarge: const TextStyle(
          fontFamily: 'Oswald',
          fontSize: 15,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w500),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Pal.ink,
        foregroundColor: Pal.paper,
        disabledBackgroundColor: Pal.paperDark,
        disabledForegroundColor: Pal.inkSoft,
        shape: shape,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        textStyle: const TextStyle(
            fontFamily: 'Oswald',
            fontSize: 16,
            letterSpacing: 1,
            fontWeight: FontWeight.w500),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Pal.ink,
        side: border,
        shape: shape,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        textStyle: const TextStyle(
            fontFamily: 'Oswald',
            fontSize: 16,
            letterSpacing: 1,
            fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Pal.ink,
        textStyle: const TextStyle(
            fontFamily: 'Oswald', fontSize: 15, letterSpacing: 0.8),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Pal.paperLight,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8), borderSide: border),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8), borderSide: border),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Pal.accent, width: 2.5)),
      labelStyle: const TextStyle(color: Pal.inkSoft),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Pal.paper,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Pal.ink, width: 2)),
      titleTextStyle: head(22),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Pal.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        side: BorderSide(color: Pal.ink, width: 2),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Pal.paper : Pal.inkSoft),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Pal.ink : Pal.paperDark),
      trackOutlineColor: const WidgetStatePropertyAll(Pal.ink),
    ),
    dividerTheme: const DividerThemeData(color: Pal.ink, thickness: 1.5),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Pal.ink,
      contentTextStyle: const TextStyle(
          fontFamily: 'PTSans', fontSize: 15, color: Pal.paper),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// Панель в стиле каменной плитки с карты: толстая обводка и жёсткая тень.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = Pal.paperLight,
    this.dashed = false,
    this.shadow = true,
    this.borderColor = Pal.ink,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final bool dashed;
  final bool shadow;
  final Color borderColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final deco = BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: borderColor, width: 2),
      boxShadow: shadow
          ? const [BoxShadow(color: Pal.ink, offset: Offset(3, 3))]
          : null,
    );
    final content = Padding(padding: padding, child: child);
    Widget w = DecoratedBox(
      decoration: deco,
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onTap,
                child: content,
              ),
            ),
    );
    if (dashed) {
      w = CustomPaint(
        foregroundPainter: _DashedBorder(borderColor),
        child: DecoratedBox(
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(10)),
          child: content,
        ),
      );
    }
    return w;
  }
}

class _DashedBorder extends CustomPainter {
  _DashedBorder(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(10));
    final path = Path()..addRRect(rrect.deflate(1));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final m in path.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 7), paint);
        d += 12;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorder old) => old.color != color;
}

class Hearts extends StatelessWidget {
  const Hearts({super.key, required this.lives, required this.max, this.size = 18});
  final int lives;
  final int max;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max; i++)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Icon(
              i < lives ? Icons.favorite : Icons.favorite_border,
              size: size,
              color: i < lives ? Pal.accent : Pal.inkSoft,
            ),
          ),
      ],
    );
  }
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.size = 20, this.color = Pal.ink});
  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Oswald',
          fontSize: size,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: color,
        ),
      );
}

/// Свиток-плашка, как «СТАРТ» и «ПОЛЕ ДЛЯ ИГРЫ» на карте.
class ScrollBanner extends StatelessWidget {
  const ScrollBanner(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(
        color: Pal.paperLight,
        border: Border.all(color: Pal.ink, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Heading(text, size: 18),
    );
  }
}
