import 'package:flutter/material.dart';

import '../logic/analysis.dart';

Color markColor(Mark m) => switch (m) {
      Mark.book => const Color(0xFFA88865),
      Mark.brilliant => const Color(0xFF1BACA6),
      Mark.great => const Color(0xFF5C8BB0),
      Mark.best => const Color(0xFF81B64C),
      Mark.excellent => const Color(0xFF81B64C),
      Mark.good => const Color(0xFF95B776),
      Mark.inaccuracy => const Color(0xFFF7C631),
      Mark.mistake => const Color(0xFFE58F2A),
      Mark.miss => const Color(0xFFFF7769),
      Mark.blunder => const Color(0xFFCA3431),
    };

/// Значок на клетке: текст (`!!`, `?`) или иконка.
class MarkBadge extends StatelessWidget {
  final Mark mark;
  final double size;
  const MarkBadge({super.key, required this.mark, required this.size});

  @override
  Widget build(BuildContext context) {
    final icon = switch (mark) {
      Mark.book => Icons.menu_book,
      Mark.best => Icons.star,
      Mark.excellent => Icons.thumb_up,
      Mark.good => Icons.check,
      Mark.miss => Icons.close,
      _ => null,
    };
    final text = switch (mark) {
      Mark.brilliant => '!!',
      Mark.great => '!',
      Mark.inaccuracy => '?!',
      Mark.mistake => '?',
      Mark.blunder => '??',
      _ => '',
    };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: markColor(mark),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size * 0.06),
        boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 2)],
      ),
      child: icon != null
          ? Icon(icon, color: Colors.white, size: size * 0.62)
          : Text(text,
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: size * (text.length > 1 ? 0.46 : 0.6),
                  height: 1)),
    );
  }
}
