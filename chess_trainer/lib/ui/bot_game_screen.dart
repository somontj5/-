import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/analysis.dart';
import '../logic/engine.dart';
import '../logic/uci.dart';
import '../main.dart' show progress;
import 'analysis_panel.dart';
import 'board.dart';
import 'friend_screen.dart';
import 'theme.dart';

class BotSetup extends StatefulWidget {
  const BotSetup({super.key});

  @override
  State<BotSetup> createState() => _BotSetupState();
}

class _BotSetupState extends State<BotSetup> {
  int elo = 1700;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final traps = progress.learnedOf(LineKind.trap);
        final opens = progress.learnedOf(LineKind.opening);
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            const Text('Игра с ботом',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: C.surface, borderRadius: BorderRadius.circular(12)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text(
                  'Бот ведёт партию в дебют или ловушку, которую вы учите. '
                  'Чем больше выучено — тем разнообразнее его ходы. '
                  'Свернули с книжных ходов — бот играет сам.',
                  style: TextStyle(color: C.sub, height: 1.35, fontSize: 14),
                ),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: _num('$traps', 'ловушек', C.gold)),
                  Expanded(child: _num('$opens', 'дебютов', C.green)),
                  Expanded(child: _num('${progress.learnedCount}', 'всего', C.blue)),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            const Text('Сила бота после книги',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, children: [
              for (final e in const [1600, 1700, 1800])
                ChoiceChip(
                  label: Text('$e Эло'),
                  selected: elo == e,
                  onSelected: (_) => setState(() => elo = e),
                ),
            ]),
            const SizedBox(height: 4),
            const Text(
                'Приблизительно: Stockfish с ограничением силы. На слабом телефоне думает дольше.',
                style: TextStyle(color: C.sub, fontSize: 12)),
            const SizedBox(height: 14),
            ChunkyButton(
              icon: Icons.circle_outlined,
              label: 'Играть белыми',
              onPressed: () => _start(Side.white),
            ),
            const SizedBox(height: 6),
            ChunkyButton(
              primary: false,
              icon: Icons.circle,
              label: 'Играть чёрными',
              onPressed: () => _start(Side.black),
            ),
            const SizedBox(height: 14),
            ChunkyButton(
              primary: false,
              icon: Icons.people,
              label: 'Игра с другом',
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const FriendHome())),
            ),
            const SizedBox(height: 28),
            TextButton.icon(
              icon: const Icon(Icons.delete_outline, color: C.sub),
              label: const Text('Сбросить весь прогресс',
                  style: TextStyle(color: C.sub)),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Сбросить прогресс?'),
                    content: const Text('Все серии и выученные линии будут обнулены.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Нет')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Сбросить', style: TextStyle(color: C.red))),
                    ],
                  ),
                );
                if (ok == true) progress.reset();
              },
            ),
          ],
        );
      },
    );
  }

  Widget _num(String n, String l, Color c) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(n,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: c, height: 1)),
          const SizedBox(height: 2),
          Text(l, style: const TextStyle(fontSize: 11.5, color: C.sub)),
        ],
      );

  void _start(Side s) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => BotGameScreen(side: s, elo: elo)));
}

class BotGameScreen extends StatefulWidget {
  final Side side;
  final int elo;
  const BotGameScreen({super.key, required this.side, this.elo = 1700});

  @override
  State<BotGameScreen> createState() => _BotGameScreenState();
}

class _BotGameScreenState extends State<BotGameScreen> with BoardTapper {
  @override
  ch.Chess game = ch.Chess();
  late final BotBrain bot = BotBrain(progress, widget.side);
  final UciEngine engine = UciEngine(1);
  final LiveAnalysis analysis = LiveAnalysis();
  final List<String> history = [];
  final List<String> sans = [];
  Set<String> last = {};
  List<String>? arrow;
  bool thinking = false;
  bool engineOk = false;
  bool _gone = false;
  String status = 'Ваш ход.';
  int? viewPly;
  OpeningLine? reached;

  bool get _userTurn =>
      (game.turn == ch.Color.WHITE) == (widget.side == Side.white);

  @override
  bool get canMove => !thinking && !game.game_over && _userTurn;

  @override
  bool get canPremove => thinking && !game.game_over;

  @override
  ch.Color get myColor =>
      widget.side == Side.white ? ch.Color.WHITE : ch.Color.BLACK;

  @override
  bool get viewingHistory => viewPly != null;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    engineOk = await engine.start(elo: widget.elo, hash: 16);
    if (!_userTurn && !_gone) _botMove();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _gone = true;
    engine.stop();
    analysis.shutdown();
    analysis.dispose();
    super.dispose();
  }

  void _push(ch.Move m) {
    final san = game.move_to_san(m);
    sans.add(san);
    history.add(normSan(san));
    last = {m.fromAlgebraic, m.toAlgebraic};
    arrow = null;
    game.make_move(m);
    analysis.update(sans);
  }

  @override
  void onUserMove(ch.Move move) {
    viewPly = null;
    _push(move);
    _check();
    setState(() {});
    if (!game.game_over) _botMove();
  }

  Future<void> _botMove() async {
    setState(() {
      thinking = true;
      status = 'Бот думает…';
    });
    final started = DateTime.now();
    final c = await bot.chooseSmart(game, history, engineOk ? engine : null);
    final spent = DateTime.now().difference(started).inMilliseconds;
    if (spent < 500) await Future.delayed(Duration(milliseconds: 500 - spent));
    if (!mounted || _gone) return;
    _push(c.move);
    thinking = false;
    selected = null;
    targets = {};
    _check();
    if (mounted) setState(() {});
    if (!game.game_over) runPremove();
    if (mounted) setState(() {});
  }

  /// Определяет, закончилась ли какая-то известная линия.
  void _check() {
    if (game.in_checkmate) {
      final userMated = _userTurn;
      status = userMated ? 'Мат. Бот победил.' : 'Мат! Вы победили.';
    } else if (game.game_over) {
      status = 'Ничья.';
    } else {
      status = 'Ваш ход.';
    }
    for (final l in allLines) {
      if (l.side != widget.side || !progress.isUnlocked(l)) continue;
      for (final path in l.paths) {
        if (path.length == history.length &&
            List.generate(path.length, (i) => normSan(path[i])).join(' ') ==
                history.join(' ')) {
          reached = l;
          status =
              '${l.isTrap ? 'Ловушка' : 'Дебют'} «${l.title}» разыграна до конца! $status';
        }
      }
    }
  }

  void _showBest() {
    final u = analysis.bestUci;
    if (u == null || u.length < 4) return;
    setState(() => arrow = [u.substring(0, 2), u.substring(2, 4)]);
  }

  int get shownPly => viewPly ?? sans.length;
  ch.Chess get shown => viewPly == null ? game : gameAt(sans, viewPly!);

  @override
  Widget build(BuildContext context) {
    final mine = widget.side == Side.white ? 'белыми' : 'чёрными';
    return Scaffold(
      appBar: AppBar(title: Text('Партия $mine · ${widget.elo}')),
      body: GameBody(
        children: [
          // Доска слушает анализ: значок появляется сразу, без нажатий.
          ListenableBuilder(
            listenable: analysis,
            builder: (context, _) => BoardView(
            game: shown,
            flipped: widget.side == Side.black,
            selected: viewPly == null ? selected : null,
            targets: viewPly == null ? targets : const {},
            lastMove: lastMoveAt(sans, shownPly),
            arrow: viewPly == null ? arrow : null,
            premove: viewPly == null && pre != null ? {...pre!} : const {},
            badges: analysis.badgesAt(shownPly, lastMoveAt(sans, shownPly)),
            onTap: handleTap,
          ),
          ),
          const SizedBox(height: 8),
          HistoryBar(
              total: sans.length,
              viewPly: viewPly,
              onView: (v) => setState(() {
                    viewPly = v;
                    selected = null;
                    targets = {};
                  })),
          const SizedBox(height: 10),
          MessagePanel(
              text: status,
              color: reached != null
                  ? C.gold
                  : game.game_over
                      ? C.blue
                      : thinking
                          ? C.sub
                          : C.green),
          if (!engineOk && !thinking)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                  'Движок не запустился — после книги играет простой бот.',
                  style: TextStyle(color: C.sub, fontSize: 12)),
            ),
          if (sans.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
                sans.asMap().entries.map((e) =>
                    e.key.isEven ? '${e.key ~/ 2 + 1}.${e.value}' : e.value).join(' '),
                style: const TextStyle(color: C.sub, fontSize: 13, height: 1.4)),
          ],
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: analysis,
            builder: (context, _) => AnalysisPanel(
              a: analysis,
              game: game,
              sans: sans,
              showBest: _userTurn && !game.game_over,
              viewPly: viewPly,
              onBest: _showBest,
              onToggle: (v) async {
                await analysis.setOn(v, sans);
                if (mounted) setState(() {});
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: ChunkyButton(
                primary: false,
                icon: Icons.flag_outlined,
                label: 'Сдаться',
                onPressed: game.game_over ? null : () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ChunkyButton(
                icon: Icons.refresh,
                label: 'Новая',
                onPressed: thinking
                    ? null
                    : () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                        builder: (_) =>
                            BotGameScreen(side: widget.side, elo: widget.elo))),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
