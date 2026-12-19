import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/engine.dart';
import '../main.dart' show progress;
import 'board.dart';
import 'theme.dart';

class BotSetup extends StatefulWidget {
  const BotSetup({super.key});

  @override
  State<BotSetup> createState() => _BotSetupState();
}

class _BotSetupState extends State<BotSetup> {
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
                  _num('$traps', 'ловушек', C.gold),
                  const SizedBox(width: 28),
                  _num('$opens', 'дебютов', C.green),
                  const SizedBox(width: 28),
                  _num('${progress.learnedCount}', 'всего линий', C.blue),
                ]),
              ]),
            ),
            const SizedBox(height: 16),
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
      .push(MaterialPageRoute(builder: (_) => BotGameScreen(side: s)));
}

class BotGameScreen extends StatefulWidget {
  final Side side;
  const BotGameScreen({super.key, required this.side});

  @override
  State<BotGameScreen> createState() => _BotGameScreenState();
}

class _BotGameScreenState extends State<BotGameScreen> with BoardTapper {
  @override
  ch.Chess game = ch.Chess();
  late final BotBrain bot = BotBrain(progress, widget.side);
  final List<String> history = [];
  Set<String> last = {};
  bool thinking = false;
  String status = 'Ваш ход.';
  OpeningLine? reached;

  bool get _userTurn =>
      (game.turn == ch.Color.WHITE) == (widget.side == Side.white);

  @override
  bool get canMove => !thinking && !game.game_over && _userTurn;

  @override
  void initState() {
    super.initState();
    if (!_userTurn) _botMove();
  }

  void _push(ch.Move m) {
    history.add(normSan(game.move_to_san(m)));
    last = {m.fromAlgebraic, m.toAlgebraic};
    game.make_move(m);
  }

  @override
  void onUserMove(ch.Move move) {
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
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final c = bot.choose(game, history);
    _push(c.move);
    thinking = false;
    _check();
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

  @override
  Widget build(BuildContext context) {
    final mine = widget.side == Side.white ? 'белыми' : 'чёрными';
    return Scaffold(
      appBar: AppBar(title: Text('Партия $mine')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
        children: [
          BoardView(
            game: game,
            flipped: widget.side == Side.black,
            selected: selected,
            targets: targets,
            lastMove: last,
            onTap: handleTap,
          ),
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
          if (history.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
                game.san_moves().whereType<String>().toList().asMap().entries.map((e) =>
                    e.key.isEven ? '${e.key ~/ 2 + 1}.${e.value}' : e.value).join(' '),
                style: const TextStyle(color: C.sub, fontSize: 13, height: 1.4)),
          ],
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
                        builder: (_) => BotGameScreen(side: widget.side))),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
