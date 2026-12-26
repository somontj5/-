/// Экраны между кругами по карте: выбор игры, правила, места, награды.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../art/stickman.dart';
import '../models/games.dart';
import '../models/models.dart';
import '../sfx.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'fx.dart';
import 'items.dart';

Widget _scroll(List<Widget> children) => Center(
  child: SingleChildScrollView(
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
  ),
);

/// Ряд кнопок, который на узком экране уменьшается, а не вылезает.
Widget _buttons(List<Widget> children) => FittedBox(
  fit: BoxFit.scaleDown,
  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: children),
);

/// Барабан: названия мелькают всё медленнее и останавливаются на выпавшей.
class GameReel extends StatefulWidget {
  const GameReel({super.key});

  @override
  State<GameReel> createState() => _GameReelState();
}

class _GameReelState extends State<GameReel> {
  late final String _target = context.read<AppController>().match!.gameId!;
  late int _at;
  int _left = 16;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    final goal = liveGames.indexWhere((g) => g.id == _target);
    _at = (goal - _left) % liveGames.length;
    _spin();
  }

  void _spin() {
    final delay = _left == 0 ? 900 : (_left > 7 ? 80 : 340 - _left * 32);
    _timer = Timer(Duration(milliseconds: delay), () {
      if (_left == 0) {
        context.read<AppController>().revealGame();
        return;
      }
      setState(() {
        _left--;
        _at = (_at + 1) % liveGames.length;
      });
      Sfx.play(_left == 0 ? 'go' : 'tick');
      _spin();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget line(int offset, double size) {
      final g = liveGames[(_at + offset) % liveGames.length];
      final main = offset == 0;
      return Container(
        width: 360 * size,
        margin: const EdgeInsets.all(4),
        padding: EdgeInsets.symmetric(vertical: 10 * size, horizontal: 12),
        decoration: BoxDecoration(
          color: main ? Pal.gold : Pal.paper.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Pal.ink, width: main ? 4 : 2),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(g.icon, size: 30 * size),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                g.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 24 * size),
              ),
            ),
          ],
        ),
      );
    }

    return _scroll([
      const TitleText('Какая игра?', size: 32),
      const SizedBox(height: 10),
      line(-1, 0.75),
      line(0, 1),
      line(1, 0.75),
    ]);
  }
}

/// Правила выпавшей игры — пока все играют вживую.
class RulesView extends StatelessWidget {
  const RulesView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final game = liveGame(ctrl.match!.gameId!);
    final host = ctrl.host;
    final note = switch (game.host) {
      Host.none => null,
      Host.outside =>
        ctrl.hostOutside == null
            ? null
            : 'водит и в этот раз места не получает',
      Host.middle =>
        ctrl.fixedHostPlace != null && ctrl.rankedPlayers.length > 2
            ? 'получает ${ctrl.fixedHostPlace! + 1} место'
            : 'его место отметите вручную',
      Host.ranked => 'его место отметите вручную',
    };
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(game.icon, color: Pal.gold, size: 34),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                child: TitleText(game.name, size: 32, color: Pal.gold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Board2D(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Text(
                        game.rules,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 17),
                      ),
                      if (game.role != null && note != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          '${game.role}: ${host.name} (ходил последним) — $note.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            color: shade(Color(host.color), 0.15),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _buttons([
          BigButton('В меню', color: Pal.ink, onTap: ctrl.leaveToMenu),
          const SizedBox(width: 16),
          BigButton(
            'Сыграли! Отметить места',
            icon: Icons.emoji_events,
            color: const Color(0xFF2DB85A),
            onTap: ctrl.openResults,
          ),
        ]),
        const SizedBox(height: 6),
      ],
    );
  }
}

/// Места отмечаются нажатиями по порядку: 1, 2, 3...
class PlacesView extends StatefulWidget {
  const PlacesView({super.key});

  @override
  State<PlacesView> createState() => _PlacesViewState();
}

class _PlacesViewState extends State<PlacesView> {
  final List<String> _picked = [];

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final players = ctrl.rankedPlayers;
    final game = liveGame(ctrl.match!.gameId!);
    // место ведущего известно заранее (если участников больше двух)
    final fixed = players.length > 2 ? ctrl.fixedHostPlace : null;
    final host = ctrl.host;
    final free = [
      for (var i = 0; i < players.length; i++)
        if (i != fixed) i,
    ];
    final places = <String, int>{
      if (fixed != null) host.id: fixed,
      for (var i = 0; i < _picked.length; i++) _picked[i]: free[i],
    };
    final rest = [
      for (final p in players)
        if (!places.containsKey(p.id)) p.id,
    ];
    if (rest.length == 1 && _picked.isNotEmpty) {
      places[rest.first] = free[_picked.length];
    }
    final done = places.length == players.length;
    final items = ctrl.itemPlaces(players.length);

    void tap(Player p) {
      if (fixed != null && p.id == host.id) return;
      setState(() {
        final i = _picked.indexOf(p.id);
        if (i >= 0) {
          _picked.removeRange(i, _picked.length);
        } else if (!done) {
          _picked.add(p.id);
        } else {
          _picked.removeLast();
        }
      });
      Sfx.play('tap');
    }

    return Column(
      children: [
        FittedBox(
          child: TitleText(
            done
                ? 'Всё верно?'
                : 'Нажмите, кто занял ${free[_picked.length] + 1} место',
            size: 26,
          ),
        ),
        Text(
          '${game.name} · предметы получат места: 1-$items · '
          'последний теряет жизнь',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 12),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final p in players)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GestureDetector(
                      key: ValueKey('place-${p.id}'),
                      onTap: () => tap(p),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: tint(Color(p.color), 0.7),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: places.containsKey(p.id)
                                ? Pal.gold
                                : Pal.ink,
                            width: places.containsKey(p.id) ? 5 : 2,
                          ),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: FittedBox(
                                child: Stickman(color: p.color, size: 100),
                              ),
                            ),
                            FittedBox(child: Text(p.name)),
                            SizedBox(
                              height: 40,
                              child: FittedBox(
                                child: Text(
                                  places.containsKey(p.id)
                                      ? '${places[p.id]! + 1} место'
                                      : '?',
                                  style: const TextStyle(fontSize: 22),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _buttons([
          BigButton('Правила', color: Pal.ink, onTap: ctrl.backToRules),
          const SizedBox(width: 12),
          BigButton(
            'Сбросить',
            color: Pal.danger,
            onTap: _picked.isEmpty ? null : () => setState(_picked.clear),
          ),
          const SizedBox(width: 12),
          BigButton(
            'Выдать награды',
            icon: Icons.check,
            color: const Color(0xFF2DB85A),
            onTap: done
                ? () => ctrl.submitResults(
                    places.keys.toList()
                      ..sort((a, b) => places[a]!.compareTo(places[b]!)),
                  )
                : null,
          ),
        ]),
        const SizedBox(height: 6),
      ],
    );
  }
}

/// Кто что получил: ключи, предмет в сундучок или минус жизнь.
class AwardsView extends StatelessWidget {
  const AwardsView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = ctrl.match!;
    return Column(
      children: [
        const TitleText('Награды', size: 28),
        const SizedBox(height: 8),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < m.results.length; i++)
                Expanded(child: _card(context, m, m.results[i], i)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _buttons([
          BigButton('Исправить', color: Pal.ink, onTap: ctrl.undo),
          const SizedBox(width: 16),
          BigButton(
            'На карту',
            icon: Icons.map,
            color: const Color(0xFF2DB85A),
            onTap: ctrl.nextRound,
          ),
        ]),
        const SizedBox(height: 6),
      ],
    );
  }

  Widget _card(BuildContext context, Match m, ResultLine r, int index) {
    final p = m.byId(r.playerId);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: noMotion(context) ? 1 : 0, end: 1),
      duration: Duration(milliseconds: 350 + 220 * index),
      curve: Interval(
        index * 220 / (350 + 220 * index),
        1,
        curve: Curves.easeOutBack,
      ),
      builder: (_, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: tint(Color(p.color), 0.75),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: r.place == 1 ? Pal.gold : Pal.ink,
            width: 3,
          ),
        ),
        child: FittedBox(
          child: SizedBox(
            width: 120,
            child: Column(
              children: [
                Text('${r.place} место', style: const TextStyle(fontSize: 20)),
                Stickman(
                  color: p.color,
                  size: 60,
                  pose: r.place == 1 ? Pose.cheer : Pose.stand,
                ),
                Text(p.name, style: const TextStyle(fontSize: 14)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.vpn_key,
                      size: 18,
                      color: Color(0xFFB57800),
                    ),
                    Text(' +${r.points}', style: const TextStyle(fontSize: 18)),
                  ],
                ),
                SizedBox(
                  height: 96,
                  child: r.item != null
                      ? Column(
                          children: [
                            ItemImage(r.item!, size: 56),
                            Text(
                              r.item!.title,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        )
                      : r.lostLife
                      ? const Column(
                          children: [
                            Icon(
                              Icons.heart_broken,
                              size: 48,
                              color: Pal.danger,
                            ),
                            Text('-1 жизнь', style: TextStyle(fontSize: 13)),
                          ],
                        )
                      : r.shielded
                      ? const Column(
                          children: [
                            Icon(
                              Icons.shield,
                              size: 48,
                              color: Color(0xFF2F7DF6),
                            ),
                            Text('щит спас', style: TextStyle(fontSize: 13)),
                          ],
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class WinnerView extends StatelessWidget {
  const WinnerView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = ctrl.match!;
    final winner = m.byId(m.winnerId!);
    return Confetti(
      child: SizedBox.expand(
        child: _scroll([
          const TitleText('ПОБЕДА!', size: 48, color: Pal.gold),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PopIn(
                child: Stickman(
                  color: winner.color,
                  size: min(140, MediaQuery.sizeOf(context).height * 0.35),
                  pose: Pose.cheer,
                ),
              ),
              const ItemImage.chest(size: 100),
            ],
          ),
          TitleText(winner.name, size: 30),
          const SizedBox(height: 14),
          BigButton('В меню', onTap: ctrl.abandonMatch),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }
}
