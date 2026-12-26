import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../art/stickman.dart';
import '../games/arena.dart';
import '../games/games.dart';
import '../models/board.dart';
import '../models/models.dart';
import '../sfx.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'board_view.dart';
import 'dice.dart';
import 'fx.dart';
import 'game_screen.dart';
import 'home_screen.dart';

/// Большая игра.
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
      child: m.phase == Phase.board
          ? Meadow(child: _board(ctrl, m))
          : Backdrop(
              child: switch (m.phase) {
                Phase.board => const SizedBox.shrink(),
                Phase.wheel => _Roulette(key: ValueKey(m.round)),
                Phase.play => _play(ctrl, m),
                Phase.summary => _summary(ctrl, m),
                Phase.finished => _finished(ctrl, m),
              },
            ),
    );
  }

  /// Карта на весь экран: игроки с четырёх сторон, управление — в пустотах карты.
  Widget _board(AppController ctrl, Match m) {
    return LayoutBuilder(builder: (context, box) {
      final side = (box.maxWidth * 0.085).clamp(60.0, 100.0);
      final bar = (box.maxHeight * 0.105).clamp(34.0, 52.0);
      final map = Rect.fromLTRB(
          side, bar, box.maxWidth - side, box.maxHeight - bar);
      final w = map.width / Board.columns;
      final h = map.height / Board.rows;

      /// Свободное место внутри карты: [cols] клеток в ширину, две в высоту.
      Widget hole(int x, int y, int cols, Widget child) => Positioned.fromRect(
            rect: Rect.fromLTWH(
                    map.left + x * w, map.top + y * h, cols * w, 2 * h)
                .deflate(5),
            child: FittedBox(child: child),
          );

      // порядок сторон: низ, верх, лево, право
      final seats = [
        Rect.fromLTRB(map.left, map.bottom, map.right, box.maxHeight),
        Rect.fromLTRB(map.left, 0, map.right, map.top),
        Rect.fromLTRB(0, map.top, map.left, map.bottom),
        Rect.fromLTRB(map.right, map.top, box.maxWidth, map.bottom),
      ];
      final p = m.current;

      return Stack(
        children: [
          Positioned.fromRect(
            rect: map,
            child: BoardView(
              match: m,
              targets: p.bot ? const {} : ctrl.moveTargets,
              onTap: ctrl.moveTo,
            ),
          ),
          for (var i = 0; i < m.players.length; i++)
            Positioned.fromRect(
              rect: seats[i],
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Center(
                  child: FittedBox(
                    child: _score(ctrl, m.players[i], m.players[i] == p,
                        vertical: i >= 2),
                  ),
                ),
              ),
            ),
          hole(1, 1, 3, _menu(m)),
          hole(5, 1, 4, _status(m)),
          if (!p.bot && p.cards.isNotEmpty) hole(1, 4, 3, _hand(ctrl, p)),
          hole(5, 4, 4, _actions(ctrl, m)),
        ],
      );
    });
  }

  Widget _menu(Match m) => SizedBox(
        width: 210,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _small(Icons.home, context.read<AppController>().leaveToMenu),
                _small(Icons.help, () => showRules(context)),
                ValueListenableBuilder(
                  valueListenable: Sfx.on,
                  builder: (_, on, __) => _small(
                      on ? Icons.volume_up : Icons.volume_off, Sfx.toggle),
                ),
                _small(Icons.close, _quit),
              ],
            ),
            TitleText('Раунд ${m.round}', size: 18),
          ],
        ),
      );

  Widget _status(Match m) {
    final p = m.current;
    final dice = m.dice;
    return Board2D(
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        width: 250,
        child: Row(
          children: [
            if (dice != null)
              for (final v in dice)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: RollingDice(value: v, size: 46),
                ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Ходит ${p.name}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(p.color), fontSize: 16)),
                  Text(
                    m.event ??
                        (dice != null && !p.bot
                            ? 'Жми на клетку!'
                            : 'Сундук на точке ${m.chestNo}'),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hand(AppController ctrl, Player p) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: SizedBox(
          width: 320,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final c in p.cards.toSet())
                SizedBox(
                  width: 156,
                  child: BigButton(
                    '${c.title} ×${p.cards.where((e) => e == c).length}',
                    size: 14,
                    color: const Color(0xFF9B5DE5),
                    onTap: ctrl.canUseCard(c) ? () => _card(c) : null,
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _actions(AppController ctrl, Match m) {
    final p = m.current;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!p.bot && ctrl.canOpenBoardChest) ...[
            BigButton('Сундук -${ctrl.chestCost}',
                size: 18,
                color: const Color(0xFFD99100),
                onTap: ctrl.openBoardChest),
            const SizedBox(width: 10),
          ],
          if (p.bot)
            const BigButton('Ход бота', onTap: null, size: 20)
          else if (m.dice == null)
            BigButton('Кубик',
                icon: Icons.casino, size: 24, onTap: ctrl.rollMove)
          else
            BigButton('Дальше',
                icon: Icons.arrow_forward,
                size: 22,
                onTap: m.moved ? ctrl.endTurn : null),
        ],
      ),
    );
  }

  Widget _small(IconData icon, VoidCallback onTap) => IconButton.filled(
        style: IconButton.styleFrom(backgroundColor: Pal.ink),
        icon: Icon(icon, color: Colors.white, size: 22),
        onPressed: onTap,
      );

  /// Табличка игрока: жизни, сундуки, очки. Сверху и снизу — строкой,
  /// по бокам — столбиком.
  Widget _score(AppController ctrl, Player q, bool active,
      {required bool vertical}) {
    Widget stat(IconData icon, Color color, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 2),
            Text(text, style: const TextStyle(fontSize: 16)),
          ],
        );
    final hearts = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < max(q.lives, ctrl.settings.maxLives); i++)
          Icon(i < q.lives ? Icons.favorite : Icons.favorite_border,
              size: 18, color: Pal.danger),
      ],
    );
    final parts = [
      Stickman(color: q.color, size: vertical ? 48 : 30),
      Text(q.name, style: TextStyle(color: shade(Color(q.color), 0.2))),
      hearts,
      stat(Icons.inventory_2, const Color(0xFFD99100),
          '${q.chests}/${ctrl.settings.chestsToWin}'),
      stat(Icons.star, Pal.orange, '${q.points}'),
      if (q.shield) const Icon(Icons.shield, size: 18, color: Color(0xFF2F7DF6)),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFFFE9A8) : Pal.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: active ? Color(q.color) : Pal.ink, width: active ? 4 : 2),
      ),
      child: vertical
          ? Column(mainAxisSize: MainAxisSize.min, children: parts)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final part in parts)
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: part),
              ],
            ),
    );
  }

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
                  '${r.place == m.results.length ? '  -жизнь' : ''}',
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
      Sfx.play('tick');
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
