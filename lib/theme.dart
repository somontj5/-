import 'package:flutter/material.dart';

/// Спокойная палитра: светло-серый фон, белые карточки, один синий акцент.
/// Игровая палитра: ночное небо, яркие объёмные фишки и золото.
class Pal {
  static const bgTop = Color(0xFF2B1B5E);
  static const paper = Color(0xFF171033); // фон экрана
  static const paperLight = Color(0xFF34266B); // карточки
  static const paperDark = Color(0xFF231A4A); // неактивное, полосы
  static const line = Color(0xFF5A489E);
  static const ink = Color(0xFFF7F4FF); // основной текст
  static const inkSoft = Color(0xFFBDB3E3);
  static const dark = Color(0xFF1B1238); // текст на светлом
  static const accent = Color(0xFF4FD8FF);
  static const accentSoft = Color(0xFF1F4573);
  static const danger = Color(0xFFFF5C72);
  static const dangerSoft = Color(0xFF5A1F45);
  static const good = Color(0xFF58E08A);
  static const goodSoft = Color(0xFF1C4C4A);
  static const gold = Color(0xFFFFC83D);
  static const goldSoft = Color(0xFF5A4320);
  static const button = Color(0xFFFF8A2A);

  static const playerColors = <int>[
    0xFFE5484D, // красный
    0xFF3B82F6, // синий
    0xFF2FAE5B, // зелёный
    0xFFEDA514, // жёлтый
    0xFF9B5DE5, // фиолетовый
    0xFF14AFAA, // бирюзовый
  ];
}

const titleFont = 'RussoOne';

Color shade(Color c, [double t = 0.35]) => Color.lerp(c, Colors.black, t)!;
Color tint(Color c, [double t = 0.25]) => Color.lerp(c, Colors.white, t)!;

/// Объёмная «игровая» кнопка: грань снизу, при нажатии проседает.
ButtonStyle gameButtonStyle(Color color) {
  final radius = BorderRadius.circular(16);
  return ButtonStyle(
    backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
    foregroundColor: WidgetStateProperty.resolveWith((s) =>
        s.contains(WidgetState.disabled) ? Pal.inkSoft : Colors.white),
    iconColor: WidgetStateProperty.resolveWith((s) =>
        s.contains(WidgetState.disabled) ? Pal.inkSoft : Colors.white),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    splashFactory: NoSplash.splashFactory,
    backgroundBuilder: (context, states, child) {
      final off = states.contains(WidgetState.disabled);
      final down = states.contains(WidgetState.pressed);
      final base = off ? Pal.paperDark : color;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        transform: Matrix4.translationValues(0, down ? 4 : 0, 0),
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tint(base, off ? 0 : 0.18), base],
          ),
          boxShadow: [
            BoxShadow(color: shade(base, 0.45), offset: Offset(0, down ? 1 : 5)),
          ],
        ),
        child: child,
      );
    },
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Pal.accent,
    brightness: Brightness.dark,
  ).copyWith(
    primary: Pal.accent,
    onPrimary: Pal.dark,
    surface: Pal.paper,
    onSurface: Pal.ink,
    onSurfaceVariant: Pal.inkSoft,
    error: Pal.danger,
    outline: Pal.line,
  );

  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
  OutlineInputBorder field(Color c, [double w = 2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Pal.paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Pal.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle:
          TextStyle(fontFamily: titleFont, fontSize: 22, color: Pal.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: gameButtonStyle(Pal.button).copyWith(
        shape: WidgetStatePropertyAll(shape),
        minimumSize: const WidgetStatePropertyAll(Size(64, 52)),
        textStyle: const WidgetStatePropertyAll(
            TextStyle(fontFamily: titleFont, fontSize: 17)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Pal.ink,
        backgroundColor: Pal.paperDark,
        side: const BorderSide(color: Pal.line, width: 2),
        shape: shape,
        minimumSize: const Size(64, 50),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Pal.paperDark,
      border: field(Pal.line),
      enabledBorder: field(Pal.line),
      focusedBorder: field(Pal.accent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Pal.paperLight,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Pal.gold, width: 2),
      ),
      titleTextStyle: const TextStyle(
          fontFamily: titleFont, fontSize: 21, color: Pal.ink),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Pal.paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: Pal.line, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Pal.ink,
      contentTextStyle: const TextStyle(
          fontSize: 15, color: Pal.dark, fontWeight: FontWeight.w700),
      behavior: SnackBarBehavior.floating,
      shape: shape,
    ),
  );
}

/// Экран с игровым фоном. Фон рисуется один раз и кэшируется.
class GameScaffold extends StatelessWidget {
  const GameScaffold(
      {super.key, this.appBar, required this.body, this.floatingActionButton});
  final PreferredSizeWidget? appBar;
  final Widget body;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _Sky()))),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: appBar,
          body: body,
          floatingActionButton: floatingActionButton,
        ),
      ],
    );
  }
}

class _Sky extends CustomPainter {
  const _Sky();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Pal.bgTop, Pal.paper],
          ).createShader(rect));
    final star = Paint()..color = const Color(0x33FFFFFF);
    // звёзды по фиксированной формуле, чтобы не мигали между кадрами
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(
          Offset((i * 137.5) % size.width, (i * i * 29.3 + i * 71) % size.height),
          1 + (i % 3) * 0.6,
          star);
    }
  }

  @override
  bool shouldRepaint(_Sky old) => false;
}

/// Карточка: объёмная грань снизу и яркая рамка.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color = Pal.paperLight,
    this.borderColor = Pal.line,
    this.borderWidth = 2,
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
    final radius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), offset: Offset(0, 4)),
        ],
      ),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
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
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 450),
              switchInCurve: Curves.elasticOut,
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                i < lives ? Icons.favorite : Icons.favorite_border,
                key: ValueKey(i < lives),
                size: size,
                color: i < lives ? Pal.danger : Pal.inkSoft,
              ),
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
          fontFamily: titleFont,
          fontSize: size,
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
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: const Alignment(-0.35, -0.45),
            colors: [tint(Color(color), 0.5), Color(color)],
          ),
          border: Border.all(color: Colors.white, width: size > 14 ? 1.5 : 1),
        ),
      );
}
