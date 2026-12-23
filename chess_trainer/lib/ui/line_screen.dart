import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/archive.dart';
import '../data/lines.dart';
import '../data/trapmeta.dart';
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

Color zoneColor(int z) => z == 1 ? C.gold : (z == 2 ? C.blue : C.sub);

String pathTitle(OpeningLine l, int i) =>
    i == 0 ? 'Главный путь' : 'Боковой путь $i';

/// Пояснение к пути: с какого хода отличие и где снова как в главном.
String pathExplain(OpeningLine l, LinePath p) {
  if (p.isMain) return 'Основная линия: все ответы соперника как в главном пути.';
  final d = p.diverge;
  final own = d < p.moves.length ? plyLabel(d, p.moves[d]) : '';
  final main = d < l.moves.length ? plyLabel(d, l.moves[d]) : '';
  var t = 'Отличие с хода $own (в главном пути: $main).';
  if (p.rejoin != null && p.rejoin! < p.moves.length) {
    t += ' С хода ${plyLabel(p.rejoin!, p.moves[p.rejoin!])} дальше всё как в главном пути.';
  } else {
    t += ' Дальше путь идёт своим ходом.';
  }
  return t;
}

class _LineScreenState extends State<LineScreen> {
  int _step = 0;
  late int _path;

  OpeningLine get l => widget.line;
  List<LinePath> get infos => l.pathInfo;
  LinePath get cur => infos[_path];
  List<String> get mv => cur.moves;

  @override
  void initState() {
    super.initState();
    _path = progress.nextPath(l.id);
  }

  ch.Chess _at(int n) {
    final g = ch.Chess();
    for (var i = 0; i < n; i++) {
      final m = moveFromSan(g, mv[i]);
      if (m != null) g.make_move(m);
    }
    return g;
  }

  String _label(int ply) => plyLabel(ply, mv[ply]);

  @override
  Widget build(BuildContext context) {
    final g = _at(_step);
    final last = <String>{};
    if (_step > 0) {
      final g2 = _at(_step - 1);
      final m = moveFromSan(g2, mv[_step - 1]);
      if (m != null) {
        last
          ..add(m.fromAlgebraic)
          ..add(m.toAlgebraic);
      }
    }
    final note = _step > 0 && _path == 0 ? l.noteAt(_step - 1) : null;
    final z = _step > 0 ? cur.zone(_step - 1) : 0;
    final why = l.why;
    final all = infos;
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
          if (all.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(spacing: 6, runSpacing: 4, children: [
                for (var i = 0; i < all.length; i++)
                  ChoiceChip(
                    avatar: progress.pathDone(l.id, i)
                        ? const Icon(Icons.star_rounded, size: 16, color: C.gold)
                        : null,
                    label: Text(pathTitle(l, i)),
                    selected: _path == i,
                    onSelected: (_) => setState(() {
                      _path = i;
                      _step = 0;
                    }),
                  ),
              ]),
            ),
          const SizedBox(height: 8),
          PathBanner(
            title: pathTitle(l, _path),
            text: pathExplain(l, cur),
            zone: _step > 0 ? z : 0,
            isMain: cur.isMain,
          ),
          if (archiveText(l.id, _path) case final a?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(a,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: C.sub)),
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
          if (why != null) ...[
            const SizedBox(height: 12),
            FadeIn(child: WhyCard(idea: why.$1, plan: why.$2, mistake: why.$3)),
          ],
          if (kTrapMeta[l.id] != null) ...[
            const SizedBox(height: 10),
            FadeIn(child: TrapMetaCard(meta: kTrapMeta[l.id]!)),
          ],
          const SizedBox(height: 10),
          Wrap(spacing: 4, runSpacing: 2, children: [
            for (var i = 0; i < mv.length; i++)
              ChoiceChip(
                label: Text(_label(i),
                    style: TextStyle(
                        color: cur.zone(i) == 0 ? null : zoneColor(cur.zone(i)),
                        fontWeight: cur.zone(i) == 0 ? null : FontWeight.w800)),
                side: cur.zone(i) == 0
                    ? null
                    : BorderSide(color: zoneColor(cur.zone(i)), width: 1.5),
                selected: _step == i + 1,
                onSelected: (_) => setState(() => _step = i + 1),
              ),
          ]),
          if (!cur.isMain)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(spacing: 14, children: [
                _legend(C.sub, 'как в главном'),
                _legend(C.gold, 'отличие'),
                if (cur.rejoin != null) _legend(C.blue, 'снова как в главном'),
              ]),
            ),
          const SizedBox(height: 16),
          ListenableBuilder(
            listenable: progress,
            builder: (_, __) => Column(children: [
              StarsRow(
                  n: progress.starsOf(l.id),
                  total: progress.totalStars(l.id),
                  size: l.paths.length > 3 ? 20 : 26),
              const SizedBox(height: 6),
              Text(
                progress.isLearned(l.id)
                    ? 'Выучено. ${progress.isDue(l.id) ? 'Пора повторить!' : 'Повтор через ${progress.daysLeft(l.id)} дн.'}'
                    : 'Звёзды: ${progress.starsOf(l.id)} из ${progress.totalStars(l.id)}. '
                        'Каждый путь — 3 чистых прохода подряд.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: C.sub, fontWeight: FontWeight.w700),
              ),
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
            label: 'Тренировать: ${pathTitle(l, _path)}',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => TrainScreen(line: l, path: _path))),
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

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(t, style: const TextStyle(fontSize: 12, color: C.sub)),
      ]);
}

/// Плашка пути: название, где отличие и где снова как в главном; цвет по зоне хода.
class PathBanner extends StatelessWidget {
  final String title;
  final String text;
  final int zone;
  final bool isMain;
  const PathBanner(
      {super.key,
      required this.title,
      required this.text,
      required this.zone,
      required this.isMain});

  @override
  Widget build(BuildContext context) {
    final c = isMain ? C.green : zoneColor(zone);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.6)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(isMain ? Icons.route : Icons.call_split, color: c, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: TextStyle(fontWeight: FontWeight.w900, color: c, fontSize: 14)),
            const SizedBox(height: 2),
            Text(text,
                style: const TextStyle(fontSize: 13, height: 1.3, color: C.text)),
          ]),
        ),
      ]),
    );
  }
}

/// «Зачем»: идея, план, типичная ошибка соперника.
class WhyCard extends StatelessWidget {
  final String idea, plan, mistake;
  const WhyCard(
      {super.key, required this.idea, required this.plan, required this.mistake});

  Widget _row(IconData i, Color c, String h, String t) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, size: 20, color: c),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '$h: ',
                      style: TextStyle(fontWeight: FontWeight.w900, color: c)),
                  TextSpan(text: t),
                ]),
                style: const TextStyle(fontSize: 14, height: 1.3, color: C.text)),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration:
          BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Зачем это учить',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        _row(Icons.lightbulb, C.gold, 'Идея', idea),
        _row(Icons.flag, C.green, 'План', plan),
        _row(Icons.warning_amber_rounded, C.red, 'Ошибка соперника', mistake),
      ]),
    );
  }
}

/// Тренировка: линия идёт до конца. Ошибка — «неверно, ещё раз», подсказка —
/// один ход стрелкой, но проход тогда не засчитывается.
class TrainScreen extends StatefulWidget {
  final OpeningLine line;

  /// Какой путь учить; null — приложение выберет недоученный само.
  final int? path;
  const TrainScreen({super.key, required this.line, this.path});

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
  int pathIdx = 0;
  bool _first = true;
  int shakes = 0;
  bool _lastClean = false;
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
    // путь: заданный вручную, затем недоученный; после чистого прохода — следующий
    if (_first) {
      pathIdx = widget.path ?? progress.nextPath(line.id);
    } else if (_lastClean) {
      pathIdx = progress.nextPath(line.id);
    }
    _first = false;
    _lastClean = false;
    path = line.paths[pathIdx];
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
    message =
        'Играйте ${line.side == Side.white ? 'белыми' : 'чёрными'} по памяти.';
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
      _pathNote();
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
      _pathNote();
      setState(() {});
      if (ply >= path.length) {
        _complete();
      } else {
        _autoPlay();
      }
    } else {
      mistakes++;
      shakes++;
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

  /// Сообщает, когда соперник свернул с главного пути и когда всё снова как в нём.
  void _pathNote() {
    final info = line.pathInfo[pathIdx];
    if (info.isMain) return;
    if (ply == info.diverge + 1) {
      message = 'Соперник свернул с главного пути: ${plyLabel(info.diverge, path[info.diverge])} '
          'вместо ${plyLabel(info.diverge, line.moves[info.diverge])}.';
      messageColor = Colors.orange.shade800;
    } else if (info.rejoin != null && ply == info.rejoin) {
      message = 'С хода ${plyLabel(info.rejoin!, path[info.rejoin!])} дальше всё как в главном пути.';
      messageColor = Colors.blue.shade800;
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
    final res = progress.recordPass(line.id,
        path: pathIdx, mistakes: mistakes, hints: hints);
    finished = true;
    busy = false;
    arrow = null;
    final s = progress.streakOfPath(line.id, pathIdx);
    switch (res) {
      case PassResult.clean:
        _lastClean = true;
        final unlocked = line.isTrap
            ? <OpeningLine>[]
            : progress.unlockedBy(line.id);
        message = progress.isLearned(line.id)
            ? 'Все пути выучены! ${line.outcome}'
            : 'Чистый проход! Серия по этому пути: $s из ${Progress.goal}. ${line.outcome}';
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
          Shake(
            trigger: shakes,
            child: BoardView(
              game: game,
              flipped: line.side == Side.black,
              selected: selected,
              targets: targets,
              lastMove: last,
              arrow: arrow,
              error: errorSq,
              onTap: handleTap,
            ),
          ),
          const SizedBox(height: 8),
          PathBanner(
            title:
                '${pathTitle(line, pathIdx)} · ${pathIdx + 1} из ${line.pathInfo.length}',
            text: pathExplain(line, line.pathInfo[pathIdx]),
            zone: ply > 0 ? line.pathInfo[pathIdx].zone(ply - 1) : 0,
            isMain: line.pathInfo[pathIdx].isMain,
          ),
          const SizedBox(height: 8),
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
                  Flexible(
                    child: StarsRow(
                        n: progress.starsOf(line.id),
                        total: progress.totalStars(line.id),
                        size: line.paths.length > 3 ? 20 : 26),
                  ),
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

/// Насколько ловушка рабочая: размер выигрыша и как часто в неё попадаются.
class TrapMetaCard extends StatelessWidget {
  final (int, int, int, int, int) meta;
  const TrapMetaCard({super.key, required this.meta});

  static const _win = ['инициатива', 'пешка', 'фигура', 'ферзь', 'мат'];

  @override
  Widget build(BuildContext context) {
    final (win, p1, p2, p3, cp) = meta;
    final eval = win == 4
        ? 'мат'
        : cp >= 999
            ? '+9.9 и больше'
            : '+${(cp / 100).toStringAsFixed(1)}';
    Widget row(String l, int p) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            SizedBox(
                width: 96,
                child: Text(l, style: const TextStyle(fontSize: 13, color: C.sub))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                    value: (p / 100).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: const Color(0xFF3A3835),
                    color: C.gold),
              ),
            ),
            SizedBox(
                width: 44,
                child: Text('${p < 1 ? '<1' : p}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
          ]),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration:
          BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Насколько ловушка рабочая',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 6),
        Text.rich(TextSpan(children: [
          const TextSpan(text: 'Выигрыш: '),
          TextSpan(
              text: _win[win.clamp(0, 4)],
              style: const TextStyle(fontWeight: FontWeight.w900, color: C.green)),
          TextSpan(text: ' · оценка движка $eval'),
        ]), style: const TextStyle(fontSize: 14, height: 1.3)),
        const SizedBox(height: 6),
        const Text('Как часто игроки выбирают приманку (нейросеть Maia):',
            style: TextStyle(fontSize: 12.5, color: C.sub)),
        row('Рейтинг 1100', p1),
        row('Рейтинг 1500', p2),
        row('Рейтинг 1900', p3),
      ]),
    );
  }
}
