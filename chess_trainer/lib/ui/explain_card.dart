import 'package:flutter/material.dart';

import '../data/explain.dart';
import '../data/lines.dart';
import 'theme.dart';

/// Объяснение одного хода: кто сходил, сам ход и зачем он.
class ExplainCard extends StatelessWidget {
  final List<String> moves;
  final int ply;
  final bool mine;
  const ExplainCard(
      {super.key, required this.moves, required this.ply, required this.mine});

  @override
  Widget build(BuildContext context) {
    final text = Explain.of(moves, ply);
    final c = mine ? C.green : C.gold;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: C.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.45)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            '${plyLabel(ply, moves[ply])} · ${mine ? 'ваш ход' : 'ход соперника'}',
            style: TextStyle(fontWeight: FontWeight.w900, color: c)),
        if (text != null) ...[
          const SizedBox(height: 4),
          Text(text, style: const TextStyle(fontSize: 15, height: 1.35)),
        ],
      ]),
    );
  }
}
