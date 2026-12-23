import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../logic/analysis.dart';
import 'mark_style.dart';
import 'theme.dart';

/// Полоса оценки: белая часть растёт, если у белых перевес.
class EvalBar extends StatelessWidget {
  final double whiteShare;
  const EvalBar({super.key, required this.whiteShare});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 12,
        child: LayoutBuilder(builder: (c, box) {
          return Stack(children: [
            Container(color: const Color(0xFF3A3835)),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: box.maxWidth * whiteShare,
              color: const Color(0xFFF1F0EC),
            ),
          ]);
        }),
      ),
    );
  }
}

/// Панель анализа «на ходу»: оценка, разбор последнего хода, лучший ход
/// и список главных ошибок.
class AnalysisPanel extends StatelessWidget {
  final LiveAnalysis a;
  final ch.Chess game;
  final List<String> sans;
  final bool showBest;
  final bool canToggle;
  final int? viewPly;
  final String? lockedNote;
  final VoidCallback onBest;
  final void Function(bool) onToggle;

  const AnalysisPanel({
    super.key,
    required this.a,
    required this.game,
    required this.sans,
    required this.onToggle,
    required this.onBest,
    this.showBest = true,
    this.canToggle = true,
    this.viewPly,
    this.lockedNote,
  });

  String? get _bestSan {
    final u = a.bestUci;
    if (u == null) return null;
    final g = ch.Chess.fromFEN(game.fen);
    final m = moveFromUci(g, u);
    return m == null ? null : g.move_to_san(m);
  }

  @override
  Widget build(BuildContext context) {
    final shownPly = viewPly ?? sans.length;
    final last = shownPly == 0 ? null : a.reviews[shownPly - 1];
    final worst = a.worst.take(4).toList();
    final best = _bestSan;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      decoration:
          BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.analytics_outlined, color: C.blue, size: 22),
          const SizedBox(width: 8),
          const Expanded(
              child: Text('Анализ партии',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          Switch(
              value: a.on,
              onChanged: (a.starting || !canToggle) ? null : onToggle),
        ]),
        if (lockedNote != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(lockedNote!,
                style: const TextStyle(color: C.sub, fontSize: 12.5)),
          ),
        if (a.unavailable)
          const Text('Движок недоступен на этом устройстве.',
              style: TextStyle(color: C.red, fontSize: 13)),
        if (a.starting)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: LinearProgressIndicator(),
          ),
        if (a.on && !a.starting) ...[
          EvalBar(whiteShare: a.whiteShare),
          const SizedBox(height: 6),
          Text(
              a.whiteCp == null
                  ? 'Считаю…'
                  : 'Оценка: ${evalText(a.whiteCp!)} (плюс — лучше белым)',
              style: const TextStyle(color: C.sub, fontSize: 13)),
          if (last == null && shownPly > 0)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Оцениваю ход…',
                  style: TextStyle(color: C.sub, fontSize: 13)),
            ),
          if (last != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              MarkBadge(mark: last.mark, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(TextSpan(children: [
                  TextSpan(
                      text: '${markWord(last.mark)}: ${last.label}. ',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: markColor(last.mark))),
                ]), style: const TextStyle(fontSize: 14, height: 1.3)),
              ),
            ]),
            if (last.why.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(last.why,
                    style: const TextStyle(fontSize: 13.5, height: 1.35)),
              ),
          ],
          if (showBest && best != null && viewPly == null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.lightbulb_outline, size: 18),
                label: Text('Показать лучший ход'),
                onPressed: onBest,
              ),
            ),
          ],
          if (worst.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Главные ошибки',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            for (final r in worst)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text.rich(TextSpan(children: [
                  TextSpan(
                      text: r.label,
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: markColor(r.mark))),
                  TextSpan(
                      text:
                          ' — ${markWord(r.mark).toLowerCase()}${r.bestSan != null ? ', лучше ${r.bestSan}' : ''}',
                      style: const TextStyle(color: C.sub)),
                ]), style: const TextStyle(fontSize: 13.5)),
              ),
          ],
        ],
      ]),
    );
  }
}
