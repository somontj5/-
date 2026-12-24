import 'package:flutter/material.dart';

/// Полоса оценки: белая часть растёт, если у белых перевес.
class EvalBar extends StatelessWidget {
  final double whiteShare;
  final double height;
  const EvalBar({super.key, required this.whiteShare, this.height = 12});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ColoredBox(
          color: const Color(0xFF45423E),
          child: AnimatedFractionallySizedBox(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            alignment: Alignment.centerLeft,
            widthFactor: whiteShare.clamp(0.0, 1.0),
            heightFactor: 1,
            child: const ColoredBox(color: Color(0xFFF1F0EC)),
          ),
        ),
      ),
    );
  }
}
