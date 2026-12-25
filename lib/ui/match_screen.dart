import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../art/stickman.dart';
import '../games/arena.dart';
import '../games/games.dart';
import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'board_view.dart';
import 'dice.dart';
import 'fx.dart';
import 'game_screen.dart';
import 'home_screen.dart';

/// Большая игра: слева игроки, в середине поле, справа действия.
class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  late final Timer _bots;

  @override
  void initState() {
    super.initState();
    _bots = Timer.periodic(const Duration(milliseconds: 1100), (_) {
      // пока открыт диалог или другой экран, боты ждут
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        context.read<AppController>().botStep();
      }
    });
  }

  @override
  void dispose() {
    _bots.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = ctrl.match;
    if (m == null) return const SizedBox.shrink();
    ctrl.takeNotices(); // всё важное видно в строке событий

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ctrl.leaveToMenu();
      },
      child: Backdrop(
        child: switch (m.phase) {
          Phase.board => _board(ctrl, m),
          Phase.wheel => _Roulette(key: ValueKey(m.round)),
          Phase.play => _play(ctrl, m),
          Phase.summary => _summary(ctrl, m),
          Phase.finished => _finished(ctrl, m),
        },
      ),
    );
  }

  Widget _board(AppController ctrl, Match m) {
    final p = m.current;
    final dice = m.dice;
    return Row(
      children: [
        SizedBox(
          width: 128,
          child: Column(
            children: [
              for (final q in m.players) Expanded(child: _score(ctrl, q, q == p)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: BoardView(
            match: m,
            targets: p.bot ? const {} : ctrl.moveTargets,
            onTap: ctrl.moveTo,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 156,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _small(Icons.home, ctrl.leaveToMenu),
                  _small(Icons.help, () => showRules(context)),
                  _small(Icons.close, _quit),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Board2D(
                  padding: const EdgeInsets.all(8),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Ходит ${p.name}',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Color(p.color))),
                        if (dice != null)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (final v in dice)
                                Padding(
                                  padding: const EdgeInsets.all(3),
                                  child: RollingDice(value: v, size: 46),
                                ),
                            ],
                          ),
                        Text(
                          m.event ??
                              (dice != null && !p.bot
                                  ? 'Жми на клетку!'
                                  : 'Раунд ${m.round}'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 12),
                        ),
                        if (!p.bot)
                          for (final c in p.cards.toSet())
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: BigButton(
                                '${c.title} ×${p.cards.where((e) => e == c).length}',
                                size: 12,
                                color: const Color(0xFF9B5DE5),
                                onTap: ctrl.canUseCard(c) ? () => _card(c) : null,
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (!p.bot && ctrl.canOpenBoardChest) ...[
                BigButton('Сундук −${ctrl.chestCost}',
                    size: 14,
                    color: const Color(0xFFD99100),
                    onTap: ctrl.openBoardChest),
                const SizedBox(height: 10),
              ],
              if (p.bot)
                const BigButton('Ход бота', onTap: null, size: 15)
              else if (dice == null)
                BigButton('Кубик', icon: Icons.casino, onTap: ctrl.rollMove)
              else
                BigButton('Дальше',
                    icon: Icons.arrow_forward,
                    onTap: m.moved ? ctrl.endTurn : null),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ],
    );
  }

  Widget _small(IconData icon, VoidCallback onTap) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: IconButton.filled(
            style: IconButton.styleFrom(backgroundColor: Pal.ink),
            icon: Icon(icon, color: Colors.white, size: 20),
            onPressed: onTap,
          ),
        ),
      );

  Widget _score(AppController ctrl, Player q, bool active) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Board2D(
          padding: const EdgeInsets.all(4),
          color: active ? tint(Color(q.color), 0.6) : Pal.paper,
          child: FittedBox(
            child: Row(
              children: [
                Stickman(color: q.color, size: 56),
                const SizedBox(width: 4),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${q.name}${q.shield ? ' 🛡' : ''}'),
                    Text('♥' * q.lives + '♡' * max(0, ctrl.settings.maxLives - q.lives),
                        style: const TextStyle(color: Pal.danger, fontSize: 18)),
                    Text('${q.points} оч.  сунд. ${q.chests}/${ctrl.settings.chestsToWin}',
                        style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  Future<void> _card(CardType card) async {
    final ctrl = context.read<AppController>();
    final me = ctrl.match!.current.id;
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(card.title),
        content: Text(card.rule),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          if (card.needsTarget)
            for (final q in ctrl.match!.players.where((q) => q.id != me))
              BigButton(q.name,
                  size: 14,
                  color: Color(q.color),
                  onTap: () => Navigator.pop(ctx, q.id))
          else
            BigButton('Разыграть', onTap: () => Navigator.pop(ctx, me)),
        ],
      ),
    );
    if (target != null) ctrl.useCard(card, targetId: target);
  }

  Future<void> _quit() async {
    final ctrl = context.read<AppController>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Закончить партию?'),
        content: const Text('Она будет удалена.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена')),
          BigButton('Удалить',
              color: Pal.danger, onTap: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok == true) ctrl.abandonMatch();
  }

  Widget _center(List<Widget> children) => Center(
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      );

  Widget _play(AppController ctrl, Match m) {
    final game = gameInfo(m.gameId!);
    return _center([
      TitleText(game.name, size: 44, color: Pal.gold),
      const SizedBox(height: 20),
      BigButton('К игре', icon: game.icon, size: 24, onTap: () async {
        final rank = await playGame(context, game, [
          for (final p in m.players) Fighter(p.name, p.color, bot: p.bot),
        ]);
        if (rank != null) {
          ctrl.submitResults([for (final i in rank) m.players[i].id]);
        }
      }),
      const SizedBox(height: 16),
      BigButton('В меню', color: Pal.danger, onTap: ctrl.leaveToMenu),
    ]);
  }

  Widget _summary(AppController ctrl, Match m) {
    final takers = ctrl.cardTakers.map((p) => p.id).toSet();
    return _center([
      const TitleText('Итоги раунда', size: 30),
      const SizedBox(height: 10),
      SizedBox(
        width: 420,
        child: Board2D(
          child: Column(
            children: [
              for (final r in m.results)
                Text(
                  '${r.place}. ${m.byId(r.playerId).name}  +${r.points}'
                  '${takers.contains(r.playerId) ? '  +карта' : ''}'
                  '${r.place == m.results.length ? '  −жизнь' : ''}',
                  style: TextStyle(
                      fontSize: 20, color: Color(m.byId(r.playerId).color)),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      BigButton('Следующий раунд', onTap: ctrl.nextRound),
    ]);
  }

  Widget _finished(AppController ctrl, Match m) {
    final winner = m.byId(m.winnerId!);
    return Confetti(
      child: SizedBox.expand(
        child: _center([
          const TitleText('ПОБЕДА!', size: 54, color: Pal.gold),
          PopIn(
              child: Stickman(color: winner.color, size: 150, pose: Pose.cheer)),
          TitleText(winner.name, size: 30),
          const SizedBox(height: 14),
          BigButton('В меню', onTap: ctrl.abandonMatch),
        ]),
      ),
    );
  }
}

/// Рулетка выбирает мини-игру: подсветка бегает и замедляется.
class _Roulette extends StatefulWidget {
  const _Roulette({super.key});

  @override
  State<_Roulette> createState() => _RouletteState();
}

class _RouletteState extends State<_Roulette> {
  late final List<GameInfo> _games = context.read<AppController>().wheelGames;
  late int _left = 14 + Random().nextInt(_games.length);
  int _at = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _spin();
  }

  void _spin() {
    _timer = Timer(Duration(milliseconds: _left > 6 ? 90 : 320 - _left * 35), () {
      if (_left == 0) {
        context.read<AppController>().confirmGame(_games[_at].id);
        return;
      }
      setState(() {
        _left--;
        _at = (_at + 1) % _games.length;
      });
      _spin();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: Column(
            children: [
              const TitleText('Какая игра?', size: 34),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < _games.length; i++)
                    SizedBox(
                      width: 160,
                      child: Board2D(
                        color: i == _at ? Pal.gold : Pal.paper,
                        child: Column(
                          children: [
                            Icon(_games[i].icon, size: 36),
                            Text(_games[i].name),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
}
