import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/games.dart';
import '../main.dart' show games;
import 'review_screen.dart';
import 'theme.dart';

/// Вкладка «Анализ»: сыгранные партии и разбор вставленной.
class AnalysisTab extends StatefulWidget {
  const AnalysisTab({super.key});

  @override
  State<AnalysisTab> createState() => _AnalysisTabState();
}

class _AnalysisTabState extends State<AnalysisTab> {
  final pgn = TextEditingController();
  bool white = true;
  String? error;

  @override
  void dispose() {
    pgn.dispose();
    super.dispose();
  }

  void _open(SavedGame g) => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReviewScreen(sans: g.sans, white: g.white)));

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted || d?.text == null) return;
    pgn.text = d!.text!;
  }

  void _analyse() {
    try {
      final sans = parseGameText(pgn.text);
      final g = SavedGame(
          id: SavedGame.newId(),
          title: 'Вставленная партия',
          white: white,
          sans: sans);
      games.save(g);
      setState(() => error = null);
      pgn.clear();
      FocusScope.of(context).unfocus();
      _open(g);
    } on FormatException catch (e) {
      setState(() => error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: games,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          const Text('Мои партии',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          if (games.games.isEmpty)
            const Text(
                'Пока пусто. Партии с ботом и с другом сохраняются сюда сами.',
                style: TextStyle(color: C.sub, height: 1.35))
          else
            Material(
              color: C.surface,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (final (i, g) in games.games.indexed) ...[
                  if (i > 0) const Divider(height: 1, thickness: 1),
                  _tile(g),
                ],
              ]),
            ),
          const SizedBox(height: 22),
          const Text('Разобрать партию с другого сайта',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text('Вставьте PGN или просто ходы: 1.e4 e5 2.Nf3 …',
              style: TextStyle(color: C.sub, fontSize: 13)),
          const SizedBox(height: 8),
          TextField(
            controller: pgn,
            minLines: 3,
            maxLines: 8,
            autocorrect: false,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: 'PGN',
              errorText: error,
              errorMaxLines: 3,
              suffixIcon: IconButton(
                  tooltip: 'Вставить из буфера',
                  icon: const Icon(Icons.content_paste),
                  onPressed: _paste),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const Text('Я играл:', style: TextStyle(color: C.sub)),
            ChoiceChip(
                label: const Text('белыми'),
                selected: white,
                onSelected: (_) => setState(() => white = true)),
            ChoiceChip(
                label: const Text('чёрными'),
                selected: !white,
                onSelected: (_) => setState(() => white = false)),
          ]),
          const SizedBox(height: 8),
          ChunkyButton(
              icon: Icons.analytics_outlined,
              label: 'Разобрать',
              onPressed: _analyse),
        ],
      ),
    );
  }

  Widget _tile(SavedGame g) {
    final opening = [
      for (var i = 0; i < g.sans.length && i < 6; i++)
        i.isEven ? '${i ~/ 2 + 1}.${g.sans[i]}' : g.sans[i]
    ].join(' ');
    return ListTile(
      title: Text(g.title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      subtitle: Text(
          '${g.result.isEmpty ? '' : '${g.result}\n'}'
          '$opening · ходов: ${(g.sans.length + 1) ~/ 2}',
          style: const TextStyle(color: C.sub, fontSize: 12.5)),
      trailing: IconButton(
          tooltip: 'Удалить',
          icon: const Icon(Icons.close, color: C.sub),
          onPressed: () => games.remove(g.id)),
      onTap: () => _open(g),
    );
  }
}
