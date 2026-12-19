import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../logic/puzzles.dart';
import '../main.dart' show puzzles;
import 'board.dart';

class PuzzleHome extends StatelessWidget {
  const PuzzleHome({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: puzzles,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Задачи', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.trending_up),
                title: Text('Ваш рейтинг: ${puzzles.shownRating}'),
                subtitle: Text(
                    'Решено ${puzzles.solvedTotal}, не решено ${puzzles.failedTotal}. '
                    'Решили — задачи сложнее, ошиблись — легче.'),
              ),
            ),
            if (puzzles.dueCount > 0)
              Card(
                color: Theme.of(context).colorScheme.tertiaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.history),
                  title: Text('Вернулись нерешённые: ${puzzles.dueCount}'),
                  subtitle: const Text('Нерешённая задача возвращается через день, потом реже.'),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Решать задачи'),
              onPressed: () => _open(context, null),
            ),
            const SizedBox(height: 16),
            Text('По темам', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final e in puzzleThemes.entries)
                ActionChip(label: Text(e.value), onPressed: () => _open(context, e.key)),
            ]),
            const SizedBox(height: 12),
            const Text(
              'Задачи из открытой базы Lichess (лицензия CC0), уровень 800–1800.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        );
      },
    );
  }

  void _open(BuildContext c, String? theme) => Navigator.of(c)
      .push(MaterialPageRoute(builder: (_) => PuzzleScreen(theme: theme)));
}

class PuzzleScreen extends StatefulWidget {
  final String? theme;
  const PuzzleScreen({super.key, this.theme});

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> with BoardTapper {
  @override
  ch.Chess game = ch.Chess();
  Puzzle? p;
  int idx = 0; // индекс следующего хода в p.moves
  bool busy = true;
  bool done = false;
  bool failedNow = false;
  bool userIsWhite = true;
  String message = '';
  Color messageColor = Colors.black87;
  Set<String> last = {};
  List<String>? arrow;
  String? errorSq;
  int _gen = 0;

  @override
  bool get canMove => !busy && !done && p != null;

  @override
  void initState() {
    super.initState();
    _load(null);
  }

  void _load(String? exclude) {
    _gen++;
    final g = _gen;
    p = puzzles.next(theme: widget.theme, exclude: exclude);
    final pz = p;
    selected = null;
    targets = {};
    done = false;
    failedNow = false;
    arrow = null;
    errorSq = null;
    last = {};
    if (pz == null) {
      game = ch.Chess();
      busy = true;
      message = 'Задачи закончились. Загляните позже: нерешённые вернутся.';
      setState(() {});
      return;
    }
    game = ch.Chess.fromFEN(pz.fen);
    userIsWhite = game.turn == ch.Color.BLACK; // первый ход делает соперник
    idx = 0;
    busy = true;
    message = 'Задача ${pz.rating} · ${puzzleThemes[pz.theme]}';
    messageColor = Colors.black87;
    setState(() {});
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted || g != _gen) return;
      _opp();
      message = 'Ваш ход: найдите лучшее продолжение. '
          '(${userIsWhite ? 'белые' : 'чёрные'})';
      busy = false;
      setState(() {});
    });
  }

  void _opp() {
    final m = moveFromUci(game, p!.moves[idx]);
    if (m == null) return;
    last = {m.fromAlgebraic, m.toAlgebraic};
    game.make_move(m);
    idx++;
  }

  @override
  void onUserMove(ch.Move move) {
    final pz = p!;
    final want = moveFromUci(game, pz.moves[idx]);
    final ok = want != null &&
            move.from == want.from &&
            move.to == want.to &&
            move.promotion == want.promotion ||
        _isMate(move);
    if (!ok) {
      failedNow = true;
      done = true;
      arrow = want == null ? null : [want.fromAlgebraic, want.toAlgebraic];
      errorSq = move.toAlgebraic;
      message = 'Неверно. Правильный ход показан стрелкой. Эта задача вернётся '
          'завтра.';
      messageColor = Colors.red.shade700;
      puzzles.record(pz, ok: false);
      setState(() {});
      return;
    }
    last = {move.fromAlgebraic, move.toAlgebraic};
    game.make_move(move);
    idx++;
    if (idx >= pz.moves.length || game.in_checkmate) {
      _solved();
      return;
    }
    message = 'Верно, продолжайте.';
    messageColor = Colors.green.shade800;
    busy = true;
    setState(() {});
    final g = _gen;
    Future.delayed(const Duration(milliseconds: 450), () {
      if (!mounted || g != _gen) return;
      _opp();
      busy = false;
      setState(() {});
    });
  }

  bool _isMate(ch.Move m) {
    game.make_move(m);
    final r = game.in_checkmate;
    game.undo_move();
    return r;
  }

  void _solved() {
    done = true;
    busy = false;
    final before = puzzles.shownRating;
    puzzles.record(p!, ok: true);
    message =
        'Решено! Рейтинг $before → ${puzzles.shownRating}.';
    messageColor = Colors.green.shade800;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.theme == null
            ? 'Задачи'
            : 'Задачи: ${puzzleThemes[widget.theme]}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: Text('${puzzles.shownRating}')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          BoardView(
            game: game,
            flipped: !userIsWhite,
            selected: selected,
            targets: targets,
            lastMove: last,
            arrow: arrow,
            error: errorSq,
            onTap: handleTap,
          ),
          const SizedBox(height: 10),
          Card(
            color: messageColor == Colors.black87
                ? null
                : messageColor.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(message,
                  style: TextStyle(color: messageColor, fontSize: 16)),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.skip_next),
            label: Text(done ? 'Следующая задача' : 'Пропустить'),
            onPressed: p == null && !done && !busy
                ? null
                : () => _load(p?.id),
          ),
        ],
      ),
    );
  }
}
