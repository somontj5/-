import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'board_view.dart';
import 'player_sheet.dart';
import 'wheel.dart';

class PhaseBody extends StatelessWidget {
  const PhaseBody({super.key, required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) => switch (match.phase) {
        Phase.order => _OrderPhase(match: match),
        Phase.board => _BoardPhase(match: match),
        Phase.wheel => _WheelPhase(match: match),
        Phase.play => _PlayPhase(match: match),
        Phase.results => _ResultsPhase(match: match),
        Phase.rewards => _RewardsPhase(match: match),
        Phase.finished => _FinishedPhase(match: match),
      };
}

// ------------------------------------------------------------------- порядок

class _OrderPhase extends StatelessWidget {
  const _OrderPhase({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.read<AppController>();
    final rolled = ctrl.orderRolls.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Кто ходит первым?', size: 22),
        const SizedBox(height: 4),
        Text(
          'Бросьте кубики сами и перетащите игроков в нужном порядке — или '
          'доверьте бросок приложению.',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: Pal.inkSoft),
        ),
        const SizedBox(height: 12),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorder: (a, b) {
            if (b > a) b--;
            final ids = [...match.order];
            ids.insert(b, ids.removeAt(a));
            ctrl.orderRolls = {};
            ctrl.setOrder(ids);
          },
          children: [
            for (var i = 0; i < match.order.length; i++)
              Padding(
                key: ValueKey(match.order[i]),
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 30,
                        child: Text('${i + 1}',
                            style: const TextStyle(
                                fontFamily: 'Oswald', fontSize: 24)),
                      ),
                      PlayerDot(player: match.byId(match.order[i])),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(match.byId(match.order[i]).name,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w700)),
                      ),
                      if (rolled)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Row(children: [
                            const Icon(Icons.casino_outlined, size: 18),
                            const SizedBox(width: 3),
                            Text('${ctrl.orderRolls[match.order[i]] ?? '-'}',
                                style: const TextStyle(
                                    fontFamily: 'Oswald', fontSize: 18)),
                          ]),
                        ),
                      ReorderableDragStartListener(
                        index: i,
                        child: const Icon(Icons.drag_handle),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        OutlinedButton.icon(
          onPressed: ctrl.rollForOrder,
          icon: const Icon(Icons.casino_outlined),
          label: const Text('БРОСИТЬ КУБИКИ ЗА ВСЕХ'),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: ctrl.beginFirstRound,
          child: const Text('К КАРТЕ'),
        ),
      ],
    );
  }
}

class PlayerDot extends StatelessWidget {
  const PlayerDot({super.key, required this.player, this.size = 22});
  final Player player;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Color(player.color),
          shape: BoxShape.circle,
          border: Border.all(color: Pal.ink, width: 2),
        ),
      );
}

// --------------------------------------------------------------------- карта

class _BoardPhase extends StatelessWidget {
  const _BoardPhase({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final p = ctrl.current;
    final chest = match.chest;
    final last = match.turn == match.order.length - 1;
    final tiles = [
      TileType.plus1,
      TileType.plus2,
      TileType.minus1,
      TileType.minus2,
      TileType.item,
      TileType.damage,
      TileType.empty,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PlayerDot(player: p, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ход ${match.turn + 1} из ${match.order.length}',
                      style: const TextStyle(color: Pal.inkSoft, fontSize: 13)),
                  Heading(p.name, size: 26),
                ],
              ),
            ),
            IconButton.outlined(
              tooltip: 'Карточка игрока',
              onPressed: () => showPlayerSheet(context, p.id),
              icon: const Icon(Icons.person_outline),
            ),
          ],
        ),
        if (last)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Ходит последним — станет «водой» в следующей игре.',
              style: TextStyle(color: Pal.accent),
            ),
          ),
        const SizedBox(height: 14),
        Panel(
          color: chest != null ? Pal.paperLight : Pal.paperDark,
          child: Row(
            children: [
              const Icon(Icons.inventory_2_outlined, size: 34, color: Pal.gold),
              const SizedBox(width: 12),
              Expanded(
                child: chest == null
                    ? const Text('Сундука на карте нет.')
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Heading('Сундук на точке №${chest.spot}', size: 18),
                          Text(
                            'Цена: ${chest.cost} оч. '
                            '${p.points >= chest.cost ? 'У ${p.name} хватает.' : 'Не хватает: ${chest.cost - p.points}.'}',
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Heading('Куда встал игрок?', size: 16, color: Pal.accent),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.95,
          children: [
            for (final t in tiles)
              TileGlyph(type: t, onTap: () => ctrl.applyTile(t)),
            _ChestTile(
              enabled: ctrl.canOpenChest,
              onTap: ctrl.openChest,
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          chest == null
              ? 'Нажми на клетку, на которую попала фишка — эффект применится.'
              : 'Сундук открывай, только если фишка стоит на точке №${chest.spot}.',
          style: const TextStyle(color: Pal.inkSoft, fontSize: 13),
        ),
        if (p.items.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Heading('Предметы игрока', size: 16, color: Pal.accent),
          const SizedBox(height: 6),
          ItemWrap(player: p),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: ctrl.endTurn,
          icon: const Icon(Icons.check),
          label: Text(last ? 'ХОД ЗАКОНЧЕН — К КОЛЕСУ' : 'ХОД ЗАКОНЧЕН'),
        ),
      ],
    );
  }
}

class _ChestTile extends StatelessWidget {
  const _ChestTile({required this.enabled, required this.onTap});
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: TileGlyph(
        type: TileType.chest,
        onTap: enabled ? onTap : null,
      ),
    );
  }
}

// -------------------------------------------------------------------- колесо

class _WheelPhase extends StatefulWidget {
  const _WheelPhase({required this.match});
  final Match match;

  @override
  State<_WheelPhase> createState() => _WheelPhaseState();
}

class _WheelPhaseState extends State<_WheelPhase> {
  final _wheel = GlobalKey<FortuneWheelState>();
  MiniGame? _picked;
  bool _spinning = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = widget.match;
    final games = ctrl.wheelGames;
    final water = m.waterId == null ? null : m.byId(m.waterId!);

    if (games.length < 2) {
      return Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Heading('Мало игр', size: 20),
            const SizedBox(height: 6),
            const Text(
                'Для колеса нужно хотя бы 2 включённые игры. Добавьте игры '
                'через меню «Список игр».'),
            if (games.length == 1) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ctrl.confirmGame(games.first.id),
                child: Text('ИГРАТЬ В «${games.first.name.toUpperCase()}»'),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (water != null)
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.water_drop, color: Color(0xFF2F5D8A)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    const TextSpan(text: '«Вода» в этой игре: '),
                    TextSpan(
                        text: water.name,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ])),
                ),
                TextButton(
                  onPressed: _spinning ? null : () => _chooseWater(context),
                  child: const Text('СМЕНИТЬ'),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        FortuneWheel(
          key: _wheel,
          games: games,
          enabled: !_spinning,
          onResult: (g) => setState(() {
            _picked = g;
            _spinning = false;
          }),
        ),
        const SizedBox(height: 14),
        if (_picked == null)
          FilledButton.icon(
            onPressed: _spinning
                ? null
                : () {
                    setState(() => _spinning = true);
                    _wheel.currentState?.spin();
                  },
            icon: const Icon(Icons.autorenew),
            label: Text(_spinning ? 'КРУТИТСЯ…' : 'КРУТИТЬ КОЛЕСО'),
          )
        else ...[
          GameCard(game: _picked!, water: water),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => ctrl.confirmGame(_picked!.id),
            icon: const Icon(Icons.play_arrow),
            label: const Text('ИГРАЕМ'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              setState(() {
                _picked = null;
                _spinning = true;
              });
              WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _wheel.currentState?.spin());
            },
            child: const Text('КРУТИТЬ ЗАНОВО'),
          ),
        ],
      ],
    );
  }

  Future<void> _chooseWater(BuildContext context) async {
    final ctrl = context.read<AppController>();
    final m = widget.match;
    final id = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('КТО «ВОДА»?'),
        children: [
          for (final p in m.players)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p.id),
              child: Row(children: [
                PlayerDot(player: p),
                const SizedBox(width: 10),
                Text(p.name, style: const TextStyle(fontSize: 17)),
              ]),
            ),
        ],
      ),
    );
    if (id != null) ctrl.reassignWater(id);
  }
}

class GameCard extends StatelessWidget {
  const GameCard({super.key, required this.game, this.water});
  final MiniGame game;
  final Player? water;

  @override
  Widget build(BuildContext context) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Heading(game.name, size: 22),
          if (game.waterRole.isNotEmpty && water != null) ...[
            const SizedBox(height: 4),
            Text('${game.waterRole}: ${water!.name}',
                style: const TextStyle(
                    color: Pal.accent, fontWeight: FontWeight.w700)),
          ] else if (game.waterRole.isEmpty && water != null) ...[
            const SizedBox(height: 4),
            Text('Особой роли нет, «вода» играет как все.',
                style: const TextStyle(color: Pal.inkSoft, fontSize: 13)),
          ],
          const SizedBox(height: 8),
          Text(game.rules.isEmpty ? 'Правила не заполнены.' : game.rules),
        ],
      ),
    );
  }
}

// --------------------------------------------------------------------- игра

class _PlayPhase extends StatelessWidget {
  const _PlayPhase({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.read<AppController>();
    final game = ctrl.gameById(match.gameId);
    final water = match.waterId == null ? null : match.byId(match.waterId!);
    final anyItems = match.players.any((p) => p.items.isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (game != null) GameCard(game: game, water: water),
        if (anyItems) ...[
          const SizedBox(height: 12),
          Text(
            'Предметы можно использовать прямо сейчас: нажми на игрока вверху.',
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Pal.inkSoft),
          ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: ctrl.finishPlay,
          icon: const Icon(Icons.emoji_events_outlined),
          label: const Text('ИГРА ОКОНЧЕНА — ВЫБРАТЬ МЕСТА'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: ctrl.backToWheel,
          child: const Text('ВЕРНУТЬСЯ К КОЛЕСУ'),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------- итоги

class _ResultsPhase extends StatefulWidget {
  const _ResultsPhase({required this.match});
  final Match match;

  @override
  State<_ResultsPhase> createState() => _ResultsPhaseState();
}

class _ResultsPhaseState extends State<_ResultsPhase> {
  final List<String> _ranking = [];

  @override
  Widget build(BuildContext context) {
    final ctrl = context.read<AppController>();
    final settings = context.watch<AppController>().settings;
    final m = widget.match;
    final n = m.players.length;

    // последнее место подставляется автоматически, когда остался один игрок
    final ranking = [..._ranking];
    final rest = m.players.where((p) => !ranking.contains(p.id)).toList();
    if (rest.length == 1) ranking.add(rest.first.id);
    final complete = ranking.length == n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Кто какое место занял?', size: 22),
        const SizedBox(height: 4),
        Text(
          'Нажимай на игроков по порядку: сначала победитель. '
          'Ошибся — нажми на игрока в таблице, чтобы убрать его и всех после.',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: Pal.inkSoft),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < n; i++) _slot(i, ranking, settings, m),
        const SizedBox(height: 10),
        if (rest.length > 1) ...[
          const Heading('Ещё не распределены', size: 15, color: Pal.accent),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in rest)
                ActionChip(
                  backgroundColor: Pal.paperLight,
                  side: const BorderSide(color: Pal.ink, width: 2),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                  avatar: PlayerDot(player: p, size: 16),
                  label: Text(p.name,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  onPressed: () => setState(() => _ranking.add(p.id)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: complete ? () => ctrl.submitResults(ranking) : null,
          icon: const Icon(Icons.done_all),
          label: const Text('ПОДТВЕРДИТЬ И НАЧИСЛИТЬ ОЧКИ'),
        ),
      ],
    );
  }

  Widget _slot(int i, List<String> ranking, Settings settings, Match m) {
    final filled = i < ranking.length;
    final p = filled ? m.byId(ranking[i]) : null;
    final isLast = i == m.players.length - 1;
    final pts = settings.pointsForPlace(i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        dashed: !filled,
        shadow: filled,
        color: filled ? Pal.paperLight : Pal.paper,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: filled && i < _ranking.length
            ? () => setState(() => _ranking.removeRange(i, _ranking.length))
            : null,
        child: Row(
          children: [
            SizedBox(
              width: 36,
              child: Text('${i + 1}',
                  style: TextStyle(
                      fontFamily: 'Oswald',
                      fontSize: 28,
                      color: filled ? Pal.ink : Pal.inkSoft)),
            ),
            if (p != null) ...[
              PlayerDot(player: p),
              const SizedBox(width: 10),
              Expanded(
                child: Text(p.name,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ] else
              const Expanded(
                  child: Text('—', style: TextStyle(color: Pal.inkSoft))),
            if (isLast && m.players.length > 1)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.heart_broken, color: Pal.accent, size: 20),
              ),
            Text('+$pts',
                style: const TextStyle(
                    fontFamily: 'Oswald', fontSize: 22, color: Pal.good)),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ награды

class _RewardsPhase extends StatelessWidget {
  const _RewardsPhase({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = match;
    final lines = [...m.results]..sort((a, b) => a.place.compareTo(b.place));
    final allRevealed = m.rewards.every((r) => r.revealed);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Результаты раунда', size: 22),
        const SizedBox(height: 10),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(
            children: [
              for (final r in lines)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 30,
                        child: Text('${r.place}',
                            style: const TextStyle(
                                fontFamily: 'Oswald', fontSize: 22)),
                      ),
                      PlayerDot(player: m.byId(r.playerId), size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(m.byId(r.playerId).name)),
                      Text('+${r.points}',
                          style: const TextStyle(
                              fontFamily: 'Oswald',
                              fontSize: 18,
                              color: Pal.good)),
                      const SizedBox(width: 10),
                      Text('= ${m.byId(r.playerId).points}',
                          style: const TextStyle(color: Pal.inkSoft)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (m.rewards.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Heading('Предметы победителям', size: 17, color: Pal.accent),
          const SizedBox(height: 8),
          for (var i = 0; i < m.rewards.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _RewardCard(
                reward: m.rewards[i],
                player: m.byId(m.rewards[i].playerId),
                onReveal: () => ctrl.revealReward(i),
              ),
            ),
        ],
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: allRevealed ? ctrl.nextRound : null,
          icon: const Icon(Icons.arrow_forward),
          label: Text(allRevealed
              ? 'СЛЕДУЮЩИЙ РАУНД'
              : 'СНАЧАЛА ОТКРОЙТЕ ПРЕДМЕТЫ'),
        ),
      ],
    );
  }
}

class _RewardCard extends StatelessWidget {
  const _RewardCard(
      {required this.reward, required this.player, required this.onReveal});
  final Reward reward;
  final Player player;
  final VoidCallback onReveal;

  @override
  Widget build(BuildContext context) {
    if (!reward.revealed) {
      return Panel(
        onTap: onReveal,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            PlayerDot(player: player, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${player.name} — нажми, чтобы открыть',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
            ),
            const Icon(Icons.card_giftcard, size: 30),
          ],
        ),
      );
    }
    return Panel(
      color: const Color(0xFFEFE3B8),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(itemIcon(reward.item), size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.name, style: const TextStyle(color: Pal.inkSoft)),
                Heading(reward.item.title, size: 19),
                Text(reward.item.rule, style: const TextStyle(fontSize: 13.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ финиш

class _FinishedPhase extends StatelessWidget {
  const _FinishedPhase({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.read<AppController>();
    final winner = match.byId(match.winnerId!);
    final table = ctrl.standings();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          color: const Color(0xFFEFE3B8),
          padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
          child: Column(
            children: [
              const Icon(Icons.emoji_events, size: 52, color: Pal.gold),
              const SizedBox(height: 6),
              const Heading('Победитель', size: 16, color: Pal.accent),
              const SizedBox(height: 2),
              Text(winner.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: 'Oswald', fontSize: 38)),
              Text('Сундуков: ${winner.chests}',
                  style: const TextStyle(fontSize: 16)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Heading('Итоговая таблица', size: 17, color: Pal.accent),
        const SizedBox(height: 6),
        Panel(
          child: Column(
            children: [
              for (var i = 0; i < table.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text('${i + 1}',
                            style: const TextStyle(
                                fontFamily: 'Oswald', fontSize: 20)),
                      ),
                      PlayerDot(player: table[i], size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(table[i].name)),
                      const Icon(Icons.inventory_2_outlined,
                          size: 16, color: Pal.gold),
                      Text(' ${table[i].chests}   ',
                          style: const TextStyle(fontFamily: 'Oswald')),
                      Text('${table[i].points} оч.',
                          style: const TextStyle(color: Pal.inkSoft)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () {
            ctrl.startMatch([
              for (final p in match.players) (name: p.name, color: p.color)
            ]);
          },
          icon: const Icon(Icons.replay),
          label: const Text('РЕВАНШ С ТЕМИ ЖЕ'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: ctrl.abandonMatch,
          child: const Text('В ГЛАВНОЕ МЕНЮ'),
        ),
        if (ctrl.canUndo)
          TextButton(
            onPressed: ctrl.undo,
            child: const Text('ОТМЕНИТЬ ПОСЛЕДНЕЕ ДЕЙСТВИЕ'),
          ),
      ],
    );
  }
}
