import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/engine.dart';
import '../main.dart' show progress;
import '../logic/progress.dart';
import 'board.dart';

/// Карточка линии: разбор по шагам и кнопка тренировки.
class LineScreen extends StatefulWidget {
  final OpeningLine line;
  const LineScreen({super.key, required this.line});

  @override
  State<LineScreen> createState() => _LineScreenState();
}

class _LineScreenState extends State<LineScreen> {
  int _step = 0;

  ch.Chess _at(int n) {
    final g = ch.Chess();
    for (var i = 0; i < n; i++) {
      final m = moveFromSan(g, widget.line.moves[i]);
      if (m != null) g.make_move(m);
    }
    return g;
  }

  String _label(int ply) {
    final n = ply ~/ 2 + 1;
    return ply.isEven ? '$n. ${widget.line.moves[ply]}' : '$n... ${widget.line.moves[ply]}';
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    final g = _at(_step);
    final last = <String>{};
    if (_step > 0) {
      final g2 = _at(_step - 1);
      final m = moveFromSan(g2, l.moves[_step - 1]);
      if (m != null) {
        last
          ..add(m.fromAlgebraic)
          ..add(m.toAlgebraic);
      }
    }
    final note = _step > 0 ? l.noteAt(_step - 1) : null;
    return Scaffold(
      appBar: AppBar(title: Text(l.title)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          BoardView(
            game: g,
            flipped: l.side == Side.black,
            lastMove: last,
            onTap: (_) {},
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                  onPressed: _step > 0 ? () => setState(() => _step = 0) : null,
                  icon: const Icon(Icons.first_page)),
              IconButton.filledTonal(
                  onPressed: _step > 0 ? () => setState(() => _step--) : null,
                  icon: const Icon(Icons.chevron_left)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(_step == 0 ? 'Начало' : _label(_step - 1),
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              IconButton.filledTonal(
                  onPressed: _step < l.moves.length ? () => setState(() => _step++) : null,
                  icon: const Icon(Icons.chevron_right)),
              IconButton.filledTonal(
                  onPressed: _step < l.moves.length
                      ? () => setState(() => _step = l.moves.length)
                      : null,
                  icon: const Icon(Icons.last_page)),
            ],
          ),
          if (note != null)
            Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: Padding(padding: const EdgeInsets.all(12), child: Text(note)),
            ),
          const SizedBox(height: 8),
          Text(l.summary),
          if (l.outcome.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Итог: ${l.outcome}', style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 4, runSpacing: 2, children: [
            for (var i = 0; i < l.moves.length; i++)
              ChoiceChip(
                label: Text(_label(i)),
                selected: _step == i + 1,
                onSelected: (_) => setState(() => _step = i + 1),
              ),
          ]),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: progress,
            builder: (_, __) => Text(
              progress.isLearned(l.id)
                  ? 'Выучено. Серия: ${progress.streakOf(l.id)}'
                  : 'Серия чистых проходов: ${progress.streakOf(l.id)} из ${Progress.goal}',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            icon: const Icon(Icons.play_arrow),
            label: const Text('Тренировка без подсказок'),
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => TrainScreen(line: l))),
          ),
        ],
      ),
    );
  }
}

/// Тренировка: повторить линию с нуля. Ошибка или подсказка — начать заново.
class TrainScreen extends StatefulWidget {
  final OpeningLine line;
  const TrainScreen({super.key, required this.line});

  @override
  State<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends State<TrainScreen> with BoardTapper {
  @override
  ch.Chess game = ch.Chess();
  int ply = 0;
  bool busy = false;
  bool finished = false;
  String message = '';
  Color messageColor = Colors.black87;
  Set<String> last = {};
  Set<String> hint = {};
  String? errorSq;
  int attempt = 1;

  OpeningLine get line => widget.line;

  @override
  bool get canMove => !busy && !finished && line.isUserPly(ply);

  @override
  void initState() {
    super.initState();
    _restart(first: true);
  }

  void _restart({bool first = false}) {
    game = ch.Chess();
    ply = 0;
    busy = false;
    finished = false;
    last = {};
    hint = {};
    errorSq = null;
    selected = null;
    targets = {};
    if (!first) attempt++;
    message = 'Попытка $attempt. Играйте ${line.side == Side.white ? 'белыми' : 'чёрными'} по памяти.';
    messageColor = Colors.black87;
    if (!first && mounted) setState(() {});
    _autoPlay();
  }

  /// Ходы соперника играются автоматически.
  Future<void> _autoPlay() async {
    while (mounted && ply < line.moves.length && !line.isUserPly(ply)) {
      busy = true;
      if (mounted) setState(() {});
      await Future.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      _apply(line.moves[ply]);
    }
    busy = false;
    if (ply >= line.moves.length) {
      _complete();
    } else if (mounted) {
      setState(() {});
    }
  }

  void _apply(String san) {
    final m = moveFromSan(game, san);
    if (m == null) return;
    last = {m.fromAlgebraic, m.toAlgebraic};
    game.make_move(m);
    ply++;
    if (mounted) setState(() {});
  }

  @override
  void onUserMove(ch.Move move) {
    final want = normSan(line.moves[ply]);
    final got = normSan(game.move_to_san(move));
    if (got == want) {
      last = {move.fromAlgebraic, move.toAlgebraic};
      hint = {};
      game.make_move(move);
      ply++;
      setState(() {});
      if (ply >= line.moves.length) {
        _complete();
      } else {
        _autoPlay();
      }
    } else {
      _fail(move, line.moves[ply]);
    }
  }

  Future<void> _fail(ch.Move move, String correct) async {
    progress.recordFail(line.id);
    final right = moveFromSan(game, correct);
    setState(() {
      busy = true;
      errorSq = move.toAlgebraic;
      hint = right == null ? {} : {right.fromAlgebraic, right.toAlgebraic};
      message = 'Ошибка. Нужно было $correct. Начинаем заново с нуля.';
      messageColor = Colors.red.shade700;
    });
    await Future.delayed(const Duration(milliseconds: 2600));
    if (mounted) _restart();
  }

  Future<void> _useHint() async {
    if (!canMove) return;
    final right = moveFromSan(game, line.moves[ply]);
    if (right == null) return;
    progress.recordHint(line.id);
    setState(() {
      busy = true;
      hint = {right.fromAlgebraic, right.toAlgebraic};
      message = 'Подсказка: ${line.moves[ply]}. Подсказка сбрасывает серию — заново с нуля.';
      messageColor = Colors.blue.shade800;
    });
    await Future.delayed(const Duration(milliseconds: 2600));
    if (mounted) _restart();
  }

  void _complete() {
    if (finished) return;
    progress.recordClean(line.id);
    final s = progress.streakOf(line.id);
    finished = true;
    busy = false;
    final learned = progress.isLearned(line.id);
    message = learned
        ? 'Линия выучена! Серия $s. ${line.outcome}'
        : 'Чистый проход! Серия $s из ${Progress.goal}. ${line.outcome}';
    messageColor = Colors.green.shade800;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final note = ply > 0 && finished ? line.noteAt(ply - 1) : null;
    return Scaffold(
      appBar: AppBar(title: Text(line.title)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          BoardView(
            game: game,
            flipped: line.side == Side.black,
            selected: selected,
            targets: targets,
            lastMove: last,
            hint: hint,
            error: errorSq,
            onTap: handleTap,
          ),
          const SizedBox(height: 10),
          Card(
            color: messageColor == Colors.black87 ? null : messageColor.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(message, style: TextStyle(color: messageColor, fontSize: 16)),
            ),
          ),
          if (note != null) Text(note),
          ListenableBuilder(
            listenable: progress,
            builder: (_, __) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < Progress.goal; i++)
                    Icon(
                      i < progress.streakOf(line.id) ? Icons.star : Icons.star_border,
                      color: Colors.amber.shade700,
                      size: 30,
                    ),
                ],
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canMove ? _useHint : null,
                  icon: const Icon(Icons.lightbulb_outline),
                  label: const Text('Подсказка'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: finished
                      ? _restart
                      : null,
                  icon: const Icon(Icons.replay),
                  label: Text(finished ? 'Ещё раз' : 'Заново'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
