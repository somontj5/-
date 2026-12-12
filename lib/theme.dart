import 'package:flutter/material.dart';

/// Спокойная палитра: светло-серый фон, белые карточки, один синий акцент.
class Pal {
  static const paper = Color(0xFFF4F4F1); // фон экрана
  static const paperLight = Color(0xFFFFFFFF); // карточки
  static const paperDark = Color(0xFFE9E8E3); // неактивное, полосы
  static const line = Color(0xFFD6D5CE);
  static const ink = Color(0xFF1F2328);
  static const inkSoft = Color(0xFF666B72);
  static const accent = Color(0xFF2F5D8A);
  static const accentSoft = Color(0xFFE3ECF5);
  static const danger = Color(0xFFB3372B);
  static const dangerSoft = Color(0xFFF6E3E0);
  static const good = Color(0xFF2E7D4F);
  static const goodSoft = Color(0xFFE1F0E7);
  static const gold = Color(0xFFA8730F);

  static const playerColors = <int>[
    0xFFD04A3A, // красный
    0xFF2F6DB5, // синий
    0xFF3E9A55, // зелёный
    0xFFE2A524, // жёлтый
    0xFF8A5AB8, // фиолетовый
    0xFF2C9C9A, // бирюзовый
  ];
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Pal.accent,
    brightness: Brightness.light,
  ).copyWith(
    primary: Pal.accent,
    onPrimary: Colors.white,
    surface: Pal.paper,
    onSurface: Pal.ink,
    error: Pal.danger,
    outline: Pal.line,
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Pal.paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: Pal.paper,
      foregroundColor: Pal.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
          fontSize: 20, fontWeight: FontWeight.w600, color: Pal.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(64, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Pal.ink,
        side: const BorderSide(color: Pal.line),
        shape: shape,
        minimumSize: const Size(64, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Pal.paperLight,
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Pal.line)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Pal.line)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Pal.paperLight,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: const TextStyle(
          fontSize: 20, fontWeight: FontWeight.w600, color: Pal.ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Pal.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: Pal.line, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Pal.ink,
      contentTextStyle: const TextStyle(fontSize: 15, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}

/// Обычная карточка: белый фон и тонкая рамка.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = Pal.paperLight,
    this.borderColor = Pal.line,
    this.borderWidth = 1,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color borderColor;
  final double borderWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor, width: borderWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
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
              color: i < lives ? Pal.danger : Pal.inkSoft,
            ),
          ),
      ],
    );
  }
}

/// Заголовок блока.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.size = 20, this.color = Pal.ink});
  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      );
}

class PlayerDot extends StatelessWidget {
  const PlayerDot({super.key, required this.color, this.size = 22});
  final int color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: Color(color), shape: BoxShape.circle),
      );
}
