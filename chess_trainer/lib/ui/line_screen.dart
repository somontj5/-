import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/lines.dart';
import '../logic/engine.dart';
import '../main.dart' show progress;
import '../logic/progress.dart';
import '../logic/puzzles.dart';
import 'board.dart';
import 'puzzle_screen.dart';
import 'theme.dart';

/// Карточка линии: разбор по шагам и кнопка тренировки.
class LineScreen extends StatefulWidget {
  final OpeningLine line;
  const LineScreen({super.key, required this.line});

  @override
  State<LineScreen> createState() => _LineScreenState();
}

class _LineScreenState extends State<LineScreen> {
  int _step = 0;
  int _path = 0;

  ch.Chess _at(int n) {
    final g = ch.Chess();
    for (var i = 0; i < n; i++) {
      final m = moveFromSan(g, widget.line.paths[_path][i]);
      if (m != null) g.make_move(m);
    }
    return g;
  }

  String _label(int ply) {
    final n = ply ~/ 2 + 1;
    final mv = widget.line.paths[_path][ply];
    return ply.isEven ? '$n. $mv' : '$n... $mv';
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line;
    final mv = l.paths[_path];
    final g = _at(_step);
    final last = <String>{};
    if (_step > 0) {
      final g2 = _at(_step - 1);
      final m = moveFromSan(g2, l.paths[_path][_step - 1]);
      if (m != null) {
        last
          ..add(m.fromAlgebraic)
          ..add(m.toAlgebraic);
      }
    }
    final note = _step > 0 && _path == 0 ? l.noteAt(_step - 1) : null;
    return Scaffold(
      appBar: AppBar(title: Text(l.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
        children: [
          BoardView(
            game: g,
            flipped: l.side == Side.black,
            lastMove: last,
            onTap: (_) {},
          ),
          if (l.paths.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 6, children: [
                for (var i = 0; i < l.paths.length; i++)
                  ChoiceChip(
                    label: Text(i == 0 ? 'Главный путь' : 'Боковой ответ $i'),
                    selected: _path == i,
                    onSelected: (_) => setState(() {
                      _path = i;
                      _step = 0;
                    }),
                  ),
              ]),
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
                  onPressed: _step < mv.length ? () => setState(() => _step++) : null,
                  icon: const Icon(Icons.chevron_right)),
              IconButton.filledTonal(
                  onPressed: _step < mv.length
                      ? () => setState(() => _step = mv.length)
                      : null,
                  icon: const Icon(Icons.last_page)),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            MessagePanel(text: note, color: C.blue),
          ],
          const SizedBox(height: 12),
          Text(l.summary,
              style: const TextStyle(fontSize: 15, height: 1.35, color: C.text)),
          if (l.outcome.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Итог: ${l.outcome}',
                style: const TextStyle(fontWeight: FontWeight.w800, color: C.green)),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 4, runSpacing: 2, children: [
            for (var i = 0; i < mv.length; i++)
              ChoiceChip(
                label: Text(_label(i)),
                selected: _step == i + 1,
                onSelected: (_) => setState(() => _step = i + 1),
              ),
          ]),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: progress,
            builder: (_, __) => Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (!progress.isLearned(l.id)) ...[
                  StreakDots(n: progress.streakOf(l.id), total: Progress.goal, size: 12),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    progress.isLearned(l.id)
                        ? 'Выучено. ${progress.isDue(l.id) ? 'Пора повторить!' : 'Повтор через ${progress.daysLeft(l.id)} дн.'}'
                        : 'Чистых проходов подряд: ${progress.streakOf(l.id)} из ${Progress.goal}',
                    style: const TextStyle(color: C.sub, fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
              if (!l.isTrap && progress.unlockedBy(l.id).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Открывает ловушки: ${progress.unlockedBy(l.id).map((t) => t.title).join(', ')}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: C.blue, fontSize: 13),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          ChunkyButton(
            icon: Icons.play_arrow_rounded,
            label: 'Тренировка',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => TrainScreen(line: l))),
          ),
          if (l.theme != null) ...[
            const SizedBox(height: 6),
            ChunkyButton(
              primary: false,
              icon: Icons.extension,
              label: 'Задачи: ${puzzleThemes[l.theme]}',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PuzzleScreen(theme: l.theme))),
            ),
          ],
        ],
      ),
    );
  }
}

/// Тренировка: линия идёт до конца. Ошибка — «неверно, ещё раз», подсказка —
/// один ход стрелкой, но проход тогда не засчитывается.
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
  List<String>? arrow;
  String? errorSq;
  int attempt = 0;
  int mistakes = 0;
  int hints = 0;
  late List<String> path;
  int _gen = 0; // отменяет отложенные действия при перезапуске

  OpeningLine get line => widget.line;

  @override
  bool get canMove => !busy && !finished && line.isUserPly(ply);

  @override
  void initState() {
    super.initState();
    _restart();
  }

  void _restart() {
    _gen++;
    // каждый новый проход идёт по другому ответу соперника
    path = line.paths[(progress.of(line.id).runs + attempt) % line.paths.length];
    attempt++;
    game = ch.Chess();
    ply = 0;
    busy = false;
    finished = false;
    last = {};
    arrow = null;
    errorSq = null;
    selected = null;
    targets = {};
    mistakes = 0;
    hints = 0;
    final branch = path == line.moves ? '' : ' (боковой ответ соперника)';
    message =
        'Играйте ${line.side == Side.white ? 'белыми' : 'чёрными'} по памяти$branch.';
    messageColor = Colors.black87;
    if (mounted) setState(() {});
    _autoPlay();
  }

  Future<void> _autoPlay() async {
    final g = _gen;
    while (mounted && g == _gen && ply < path.length && !line.isUserPly(ply)) {
      busy = true;
      if (mounted) setState(() {});
      await Future.delayed(const Duration(milliseconds: 450));
      if (!mounted || g != _gen) return;
      final m = moveFromSan(game, path[ply]);
      if (m == null) return;
      last = {m.fromAlgebraic, m.toAlgebraic};
      game.make_move(m);
      ply++;
    }
    if (!mounted || g != _gen) return;
    busy = false;
    if (ply >= path.length) {
      _complete();
    } else {
      setState(() {});
    }
  }

  @override
  void onUserMove(ch.Move move) {
    final got = normSan(game.move_to_san(move));
    if (got == normSan(path[ply])) {
      last = {move.fromAlgebraic, move.toAlgebraic};
      arrow = null;
      errorSq = null;
      game.make_move(move);
      ply++;
      HapticFeedback.selectionClick();
      message = 'Верно.';
      messageColor = Colors.green.shade800;
      setState(() {});
      if (ply >= path.length) {
        _complete();
      } else {
        _autoPlay();
      }
    } else {
      mistakes++;
      HapticFeedback.heavyImpact();
      final g = _gen;
      setState(() {
        errorSq = move.toAlgebraic;
        message = 'Неверно, попробуйте ещё.';
        messageColor = Colors.red.shade700;
      });
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted && g == _gen) setState(() => errorSq = null);
      });
    }
  }

  void _useHint() {
    if (!canMove) return;
    final right = moveFromSan(game, path[ply]);
    if (right == null) return;
    hints++;
    setState(() {
      arrow = [right.fromAlgebraic, right.toAlgebraic];
      message = 'Подсказка показывает один ход. Сделайте его и продолжайте сами. '
          'Проход с подсказкой не засчитывается.';
      messageColor = Colors.blue.shade800;
    });
  }

  void _complete() {
    if (finished) return;
    final res =
        progress.recordPass(line.id, mistakes: mistakes, hints: hints);
    finished = true;
    busy = false;
    arrow = null;
    final s = progress.streakOf(line.id);
    switch (res) {
      case PassResult.clean:
        final unlocked = line.isTrap
            ? <OpeningLine>[]
            : progress.unlockedBy(line.id);
        message = progress.isLearned(line.id)
            ? 'Линия выучена! ${line.outcome}'
            : 'Чистый проход! Серия $s из ${Progress.goal}. ${line.outcome}';
        if (progress.isLearned(line.id) && progress.of(line.id).cleanTotal == Progress.goal && unlocked.isNotEmpty) {
          message += '\nОткрыты ловушки: ${unlocked.map((t) => t.title).join(', ')}.';
        }
        messageColor = Colors.green.shade800;
      case PassResult.withMistakes:
        message = 'Линия дойдена, но были ошибки ($mistakes). Проход не чистый — '
            'пройдём ещё раз.';
        messageColor = Colors.orange.shade800;
        _again();
      case PassResult.hinted:
        message = 'Линия дойдена с подсказками. Проход не засчитан — '
            'пройдём ещё раз, пока не получится чисто.';
        messageColor = Colors.orange.shade800;
        _again();
    }
    if (mounted) setState(() {});
  }

  /// Не чистый проход — идём по кругу.
  void _again() {
    final g = _gen;
    Future.delayed(const Duration(milliseconds: 3200), () {
      if (mounted && g == _gen && finished) _restart();
    });
  }

  @override
  Widget build(BuildContext context) {
    final note = ply > 0 && finished ? line.noteAt(ply - 1) : null;
    return Scaffold(
      appBar: AppBar(title: Text(line.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
        children: [
          BoardView(
            game: game,
            flipped: line.side == Side.black,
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
              color: messageColor == Colors.black87 ? C.sub : _tone(messageColor)),
          if (note != null) ...[
            const SizedBox(height: 8),
            MessagePanel(text: note, color: C.blue),
          ],
          ListenableBuilder(
            listenable: progress,
            builder: (_, __) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  StreakDots(n: progress.streakOf(line.id), total: Progress.goal, size: 14),
                ],
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: ChunkyButton(
                  primary: false,
                  onPressed: canMove ? _useHint : null,
                  icon: Icons.lightbulb_outline,
                  label: 'Подсказка',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ChunkyButton(
                  primary: false,
                  onPressed: _restart,
                  icon: Icons.replay,
                  label: 'Заново',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _tone(Color c) {
    if (c == Colors.green.shade800) return C.green;
    if (c == Colors.red.shade700) return C.red;
    if (c == Colors.blue.shade800) return C.blue;
    return C.gold;
  }
}
