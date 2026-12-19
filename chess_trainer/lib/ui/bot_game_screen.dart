import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/engine.dart';
import '../main.dart' show progress;
import 'board.dart';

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
          padding: const EdgeInsets.all(16),
          children: [
            Text('Игра с ботом', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'Бот специально ведёт партию так, чтобы вы попали в дебют или '
              'ловушку, которую вы учите. Чем больше линий вы выучили, тем '
              'разнообразнее его ходы. Если вы свернули с книжных ходов, бот '
              'играет сам.',
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(Icons.insights),
                title: Text('Выучено: ловушек $traps, дебютов $opens'),
                subtitle: Text(
                    'Бот знает ${progress.learnedCount} линий. Начатые линии он тоже использует.'),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.circle_outlined),
              label: const Text('Играть белыми'),
              onPressed: () => _start(Side.white),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              icon: const Icon(Icons.circle),
              label: const Text('Играть чёрными'),
              onPressed: () => _start(Side.black),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              icon: const Icon(Icons.delete_outline),
              label: const Text('Сбросить весь прогресс'),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('Сбросить прогресс?'),
                    content: const Text('Все серии и выученные линии будут обнулены.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Нет')),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Сбросить')),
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
        padding: const EdgeInsets.all(12),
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
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(status, style: const TextStyle(fontSize: 16)),
            ),
          ),
          if (history.isNotEmpty)
            Text(game.san_moves().whereType<String>().toList().asMap().entries.map((e) =>
                e.key.isEven ? '${e.key ~/ 2 + 1}.${e.value}' : e.value).join(' ')),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.flag),
                label: const Text('Сдаться'),
                onPressed: game.game_over ? null : () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Новая партия'),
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
