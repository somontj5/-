import 'package:flutter/material.dart';

/// Палитра: рисовая бумага, тушь, киноварь печати.
class Ik {
  static const paper = Color(0xFFF4ECDC);
  static const paperDeep = Color(0xFFEADFC8);
  static const card = Color(0xFFFBF7EE);
  static const ink = Color(0xFF211D19);
  static const soft = Color(0xFF6F6454);
  static const line = Color(0xFFD5C7AB);
  static const seal = Color(0xFFA83228);
  static const moss = Color(0xFF4F6B3A);
  static const serif = 'PTSerif';
}

ThemeData buildTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: Ik.seal,
    onPrimary: Color(0xFFFFF6E8),
    secondary: Ik.ink,
    onSecondary: Ik.paper,
    error: Ik.seal,
    onError: Colors.white,
    surface: Ik.paper,
    onSurface: Ik.ink,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(3));
  const pad = EdgeInsets.symmetric(horizontal: 18, vertical: 14);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: Ik.serif,
    fontFamilyFallback: const ['NotoSerifSC'],
    scaffoldBackgroundColor: Ik.paper,
    splashFactory: NoSplash.splashFactory,
    dividerColor: Ik.line,
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Ik.seal),
    appBarTheme: const AppBarTheme(
      backgroundColor: Ik.paper,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Ik.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        fontFamily: Ik.serif,
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: Ik.ink,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Ik.ink,
        foregroundColor: Ik.paper,
        disabledBackgroundColor: Ik.line,
        disabledForegroundColor: Ik.soft,
        shape: shape,
        padding: pad,
        textStyle: const TextStyle(
          fontFamily: Ik.serif,
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Ik.ink,
        side: const BorderSide(color: Ik.ink, width: 1),
        shape: shape,
        padding: pad,
        textStyle: const TextStyle(fontFamily: Ik.serif, fontSize: 15),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Ik.seal,
        shape: shape,
        textStyle: const TextStyle(
          fontFamily: Ik.serif,
          fontWeight: FontWeight.bold,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Ik.ink,
      contentTextStyle: const TextStyle(fontFamily: Ik.serif, color: Ik.paper),
      shape: shape,
      behavior: SnackBarBehavior.floating,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Ik.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: Ik.line),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Ik.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: const BorderSide(color: Ik.line),
      ),
    ),
  );
}

/// Пиньинь: шрифт без засечек (в нём есть все тоновые гласные, включая ǎ ǐ ǒ ǔ).
const TextStyle kPinyin = TextStyle(fontFamily: 'Roboto');

/// Квадратная красная печать с иероглифом или знаком.
class Seal extends StatelessWidget {
  const Seal({
    super.key,
    required this.text,
    this.size = 44,
    this.filled = true,
  });
  final String text;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? Ik.seal : Colors.transparent,
        border: Border.all(color: Ik.seal, width: 1.6),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: size * 0.62,
          height: 1.05,
          color: filled ? const Color(0xFFFFF1DC) : Ik.seal,
        ),
      ),
    );
  }
}

/// Тонкая горизонтальная линия-разделитель с подписью.
class Rule extends StatelessWidget {
  const Rule(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 1.4,
            color: Ik.soft,
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(child: Divider(height: 1, color: Ik.line)),
      ],
    );
  }
}
