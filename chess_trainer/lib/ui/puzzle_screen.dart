import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../logic/puzzles.dart';
import '../main.dart' show puzzles;
import 'board.dart';
import 'theme.dart';

class PuzzleHome extends StatelessWidget {
  const PuzzleHome({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: puzzles,
      builder: (context, _) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            const Text(
              'Задачи',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: C.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'РЕЙТИНГ',
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 1.2,
                              color: C.sub,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${puzzles.shownRating}',
                            style: const TextStyle(
                              fontSize: 42,
                              height: 1.1,
                              fontWeight: FontWeight.w900,
                              color: C.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _stat('${puzzles.solvedTotal}', 'решено', C.green),
                  const SizedBox(width: 14),
                  _stat('${puzzles.failedTotal}', 'ошибок', C.red),
                ],
              ),
            ),
            if (puzzles.dueCount > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: C.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.history, color: C.gold),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Вернулись нерешённые: ${puzzles.dueCount}',
                        style: const TextStyle(
                          color: C.gold,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            ChunkyButton(
              icon: Icons.play_arrow_rounded,
              label: 'Решать задачи',
              onPressed: () => _open(context, null),
            ),
            const Padding(
              padding: EdgeInsets.only(top: 22, bottom: 8),
              child: Text(
                'ПО ТЕМАМ',
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w800,
                  color: C.sub,
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in puzzleThemes.entries)
                  ActionChip(
                    label: Text(e.value),
                    onPressed: () => _open(context, e.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Решили — следующие задачи сложнее, ошиблись — легче. '
              'Нерешённая задача вернётся через день, потом реже.\n'
              'База Lichess (CC0), уровень 800–1800.',
              style: TextStyle(fontSize: 12.5, color: C.sub, height: 1.4),
            ),
          ],
        );
      },
    );
  }

  Widget _stat(String n, String l, Color c) => Column(
    children: [
      Text(
        n,
        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: c),
      ),
      Text(l, style: const TextStyle(fontSize: 11, color: C.sub)),
    ],
  );

  void _open(BuildContext c, String? theme) => Navigator.of(
    c,
  ).push(MaterialPageRoute(builder: (_) => PuzzleScreen(theme: theme)));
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
      message =
          'Ваш ход: найдите лучшее продолжение. '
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
    final ok =
        want != null &&
            move.from == want.from &&
            move.to == want.to &&
            move.promotion == want.promotion ||
        _isMate(move);
    if (!ok) {
      HapticFeedback.heavyImpact();
      failedNow = true;
      done = true;
      arrow = want == null ? null : [want.fromAlgebraic, want.toAlgebraic];
      errorSq = move.toAlgebraic;
      message =
          'Неверно. Правильный ход показан стрелкой. Эта задача вернётся '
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
    message = 'Решено! Рейтинг $before → ${puzzles.shownRating}.';
    messageColor = Colors.green.shade800;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.theme == null
              ? 'Задачи'
              : 'Задачи: ${puzzleThemes[widget.theme]}',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '${puzzles.shownRating}',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: C.green,
                  fontSize: 17,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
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
          MessagePanel(
            text: message,
            color: messageColor == Colors.black87
                ? C.sub
                : messageColor == Colors.red.shade700
                ? C.red
                : C.green,
          ),
          const SizedBox(height: 12),
          ChunkyButton(
            icon: Icons.skip_next_rounded,
            label: done ? 'Следующая задача' : 'Пропустить',
            primary: done,
            onPressed: p == null && !done && !busy ? null : () => _load(p?.id),
          ),
        ],
      ),
    );
  }
}
