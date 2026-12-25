import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'board_phase.dart';
import 'dice.dart';
import 'fx.dart';
import 'player_sheet.dart';
import 'wheel.dart';

class PhaseBody extends StatelessWidget {
  const PhaseBody({super.key, required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) => switch (match.phase) {
    Phase.order => _OrderPhase(match: match),
    Phase.board =>
      match.digital
          ? DigitalBoardPhase(match: match)
          : _BoardPhase(match: match),
    Phase.wheel => _WheelPhase(match: match),
    Phase.play => _PlayPhase(match: match),
    Phase.results => _ResultsPhase(match: match),
    Phase.summary => _SummaryPhase(match: match),
    Phase.finished => _FinishedPhase(match: match),
  };
}

// ------------------------------------------------------------------- порядок

class _OrderPhase extends StatelessWidget {
  const _OrderPhase({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final rolled = ctrl.orderRolls.isNotEmpty;
    final showDice = ctrl.settings.showDice || match.digital;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Кто ходит первым', size: 22),
        const SizedBox(height: 4),
        Text(
          match.digital
              ? 'Нажмите кнопку, чтобы бросить за всех, или перетащите '
                    'игроков в нужном порядке.'
              : showDice
              ? 'Бросьте настоящие кубики и перетащите игроков в нужном '
                    'порядке, либо нажмите кнопку и приложение бросит за всех.'
              : 'Перетащите игроков в нужном порядке.',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: Pal.inkSoft),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      PlayerDot(color: match.byId(match.order[i]).color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          match.byId(match.order[i]).name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (rolled)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Text(
                            '${ctrl.orderRolls[match.order[i]] ?? '-'}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Pal.accent,
                            ),
                          ),
                        ),
                      ReorderableDragStartListener(
                        index: i,
                        child: const Icon(
                          Icons.drag_handle,
                          color: Pal.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (showDice) ...[
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: ctrl.rollForOrder,
            icon: const Icon(Icons.casino_outlined),
            label: const Text('Бросить кубики за всех'),
          ),
        ],
        const SizedBox(height: 10),
        FilledButton(
          onPressed: ctrl.beginFirstRound,
          child: const Text('Дальше'),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------- стол

class _BoardPhase extends StatefulWidget {
  const _BoardPhase({required this.match});
  final Match match;

  @override
  State<_BoardPhase> createState() => _BoardPhaseState();
}

class _BoardPhaseState extends State<_BoardPhase> {
  String? _selected;

  static const _tiles = [
    TileType.plus1,
    TileType.plus2,
    TileType.minus1,
    TileType.minus2,
    TileType.damage,
    TileType.chest,
  ];

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = widget.match;
    final s = ctrl.settings;
    final selected = m.players.where((p) => p.id == _selected).firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Кто встал на клетку', size: 22),
        const SizedBox(height: 4),
        Text(
          'Выберите игрока, потом нажмите на клетку, на которую он попал. '
          'Действие применится сразу.',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: Pal.inkSoft),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in m.players)
              ChoiceChip(
                selected: p.id == _selected,
                showCheckmark: false,
                avatar: PlayerDot(color: p.color, size: 16),
                label: Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                selectedColor: Pal.accentSoft,
                backgroundColor: Pal.paperLight,
                side: BorderSide(
                  color: p.id == _selected ? Pal.accent : Pal.line,
                  width: p.id == _selected ? 2 : 1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                onSelected: (_) => setState(() => _selected = p.id),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (selected == null)
          const Panel(
            color: Pal.paperDark,
            borderColor: Pal.paperDark,
            child: Text(
              'Сначала выберите игрока.',
              style: TextStyle(color: Pal.inkSoft),
            ),
          )
        else
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PlayerDot(color: selected.color, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        selected.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => showPlayerSheet(context, selected.id),
                      child: const Text('Подробнее'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: _MiniStat(
                        label: 'Очки',
                        value: '${selected.points}',
                        onMinus: () => ctrl.adjustPoints(selected, -1),
                        onPlus: () => ctrl.adjustPoints(selected, 1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MiniStat(
                        label: 'Жизни',
                        value: '${selected.lives}/${s.maxLives}',
                        onMinus: () => ctrl.changeLives(selected, -1),
                        onPlus: selected.lives < s.maxLives
                            ? () => ctrl.changeLives(selected, 1)
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Сундуки: ${selected.chests} из ${s.chestsToWin}',
                  style: const TextStyle(color: Pal.inkSoft),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.25,
          children: [
            for (final t in _tiles)
              TileButton(
                type: t,
                chestCost: s.chestCost,
                enabled:
                    selected != null &&
                    (t != TileType.chest || ctrl.canOpenChest(selected)),
                onTap: selected == null
                    ? null
                    : () => ctrl.applyTile(selected, t),
              ),
          ],
        ),
        if (selected != null && !ctrl.canOpenChest(selected))
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'На сундук нужно ${s.chestCost} очков, не хватает '
              '${s.chestCost - selected.points}.',
              style: const TextStyle(color: Pal.inkSoft, fontSize: 13),
            ),
          ),
        if (s.showDice) ...[const SizedBox(height: 16), const DiceBox()],
        const SizedBox(height: 20),
        const Divider(),
        const SizedBox(height: 10),
        const Heading('Кто сходил последним', size: 16),
        const SizedBox(height: 2),
        const Text(
          'Он будет «водой» в следующей игре.',
          style: TextStyle(color: Pal.inkSoft, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in m.players)
              ChoiceChip(
                selected: p.id == m.waterId,
                showCheckmark: false,
                avatar: PlayerDot(color: p.color, size: 16),
                label: Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                selectedColor: Pal.accentSoft,
                backgroundColor: Pal.paperLight,
                side: BorderSide(
                  color: p.id == m.waterId ? Pal.accent : Pal.line,
                  width: p.id == m.waterId ? 2 : 1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                onSelected: (_) => ctrl.reassignWater(p.id),
              ),
          ],
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: m.waterId == null ? null : ctrl.endBoard,
          icon: const Icon(Icons.casino_outlined),
          label: Text(
            m.waterId == null
                ? 'Выберите, кто сходил последним'
                : 'Все сходили, к колесу',
          ),
        ),
      ],
    );
  }
}

/// Диалог выбора одного игрока.
Future<String?> pickPlayer(
  BuildContext context,
  List<Player> players, {
  required String title,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        for (final p in players)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, p.id),
            child: Row(
              children: [
                PlayerDot(color: p.color),
                const SizedBox(width: 10),
                Text(p.name, style: const TextStyle(fontSize: 17)),
              ],
            ),
          ),
      ],
    ),
  );
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: Pal.paper,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Pal.inkSoft, fontSize: 13)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onMinus,
                icon: const Icon(Icons.remove),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onPlus,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Иконка клетки с действием (как на карте), а не сама клетка поля.
class TileButton extends StatelessWidget {
  const TileButton({
    super.key,
    required this.type,
    required this.chestCost,
    required this.onTap,
    this.enabled = true,
  });

  final TileType type;
  final int chestCost;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, Widget icon, String label) = switch (type) {
      TileType.plus1 || TileType.plus2 => (
        Pal.good,
        Pal.goodSoft,
        Text(
          '+${type.pointsDelta}',
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
        ),
        'очки',
      ),
      TileType.minus1 || TileType.minus2 => (
        Pal.danger,
        Pal.dangerSoft,
        Text(
          '−${type.pointsDelta.abs()}',
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
        ),
        'очки',
      ),
      TileType.damage => (
        Pal.danger,
        Pal.dangerSoft,
        const Icon(Icons.heart_broken, size: 30),
        'урон −1 жизнь',
      ),
      TileType.chest => (
        Pal.gold,
        Pal.goldSoft,
        const Icon(Icons.inventory_2_outlined, size: 30),
        'сундук −$chestCost',
      ),
    };
    final on = enabled && onTap != null;
    return Opacity(
      opacity: on ? 1 : 0.4,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: on ? onTap : null,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: fg),
            child: IconTheme(
              data: IconThemeData(color: fg),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  icon,
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
              'через меню «Список игр».',
            ),
            if (games.length == 1) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ctrl.confirmGame(games.first.id),
                child: Text('Играть в «${games.first.name}»'),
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
                const Icon(Icons.water_drop_outlined, color: Pal.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: '«Вода»: '),
                        TextSpan(
                          text: water.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _spinning ? null : () => _chooseWater(context),
                  child: const Text('Сменить'),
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
            label: Text(_spinning ? 'Крутится…' : 'Крутить колесо'),
          )
        else ...[
          PopIn(
            child: GameCard(game: _picked!, water: water),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => ctrl.confirmGame(_picked!.id),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Играем'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              setState(() {
                _picked = null;
                _spinning = true;
              });
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _wheel.currentState?.spin(),
              );
            },
            child: const Text('Крутить заново'),
          ),
        ],
      ],
    );
  }

  Future<void> _chooseWater(BuildContext context) async {
    final ctrl = context.read<AppController>();
    final id = await pickPlayer(
      context,
      widget.match.players,
      title: 'Кто «вода»',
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
            Text(
              '${game.waterRole}: ${water!.name}',
              style: const TextStyle(
                color: Pal.accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ] else if (game.waterRole.isEmpty && water != null) ...[
            const SizedBox(height: 4),
            const Text(
              'Особой роли нет, «вода» играет как все.',
              style: TextStyle(color: Pal.inkSoft, fontSize: 13),
            ),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (game != null) GameCard(game: game, water: water),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: ctrl.finishPlay,
          icon: const Icon(Icons.emoji_events_outlined),
          label: const Text('Игра окончена, выбрать места'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: ctrl.backToWheel,
          child: const Text('Вернуться к колесу'),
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

    // последнее место подставляется само, когда остался один игрок
    final ranking = [..._ranking];
    final rest = m.players.where((p) => !ranking.contains(p.id)).toList();
    if (rest.length == 1) ranking.add(rest.first.id);
    final complete = ranking.length == n;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('Кто какое место занял', size: 22),
        const SizedBox(height: 4),
        Text(
          'Нажимайте на игроков по порядку, начиная с победителя. '
          'Ошиблись: нажмите на игрока в таблице, он и все после него '
          'вернутся в список.',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: Pal.inkSoft),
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
                  side: const BorderSide(color: Pal.line),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  avatar: PlayerDot(color: p.color, size: 16),
                  label: Text(
                    p.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () => setState(() => _ranking.add(p.id)),
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: complete ? () => ctrl.submitResults(ranking) : null,
          icon: const Icon(Icons.done_all),
          label: const Text('Подтвердить и начислить очки'),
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
        color: filled ? Pal.paperLight : Pal.paperDark,
        borderColor: filled ? Pal.line : Pal.paperDark,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        onTap: filled && i < _ranking.length
            ? () => setState(() => _ranking.removeRange(i, _ranking.length))
            : null,
        child: Row(
          children: [
            SizedBox(
              width: 34,
              child: Text(
                '${i + 1}',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: filled ? Pal.ink : Pal.inkSoft,
                ),
              ),
            ),
            if (p != null) ...[
              PlayerDot(color: p.color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ] else
              const Expanded(
                child: Text('—', style: TextStyle(color: Pal.inkSoft)),
              ),
            if (isLast && m.players.length > 1)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(Icons.heart_broken, color: Pal.danger, size: 20),
              ),
            Text(
              '+$pts',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Pal.good,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ итоги раунда

class _SummaryPhase extends StatelessWidget {
  const _SummaryPhase({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = match;
    final lines = [...m.results]..sort((a, b) => a.place.compareTo(b.place));
    final takers = ctrl.cardTakers;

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
                Appear(
                  index: r.place,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 28,
                          child: Text(
                            '${r.place}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        PlayerDot(color: m.byId(r.playerId).color, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(m.byId(r.playerId).name)),
                        CountUp(
                          r.points,
                          prefix: '+',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: Pal.good,
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '= ${m.byId(r.playerId).points}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(color: Pal.inkSoft),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (lines.length > 1) ...[
          const SizedBox(height: 12),
          Panel(
            color: Pal.dangerSoft,
            borderColor: Pal.dangerSoft,
            child: Row(
              children: [
                const Icon(Icons.heart_broken, color: Pal.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${m.byId(lines.last.playerId).name} занял последнее '
                    'место: минус жизнь (щит спасает). Если нужно поправить, '
                    'жизни меняются кнопками + и − в карточке игрока.',
                  ),
                ),
              ],
            ),
          ),
        ],
        if (takers.isNotEmpty) ...[
          const SizedBox(height: 12),
          Panel(
            color: Pal.accentSoft,
            borderColor: Pal.accentSoft,
            child: Row(
              children: [
                const Icon(Icons.style_outlined, color: Pal.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: m.digital
                              ? 'Получили по карточке: '
                              : 'Берут карточку из колоды: ',
                        ),
                        TextSpan(
                          text: takers.map((p) => p.name).join(', '),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: m.digital
                              ? '. Разыграть можно в свой ход.'
                              : '. Действие карточки приложение не считает, жизни '
                                    'правятся кнопками + и −.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: ctrl.nextRound,
          icon: const Icon(Icons.arrow_forward),
          label: const Text('Следующий раунд'),
        ),
      ],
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
    return Confetti(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Panel(
            color: Pal.goldSoft,
            borderColor: Pal.gold,
            padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
            child: Column(
              children: [
                const PopIn(
                  child: Icon(Icons.emoji_events, size: 72, color: Pal.gold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Победитель',
                  style: TextStyle(
                    color: Pal.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  winner.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontFamily: titleFont, fontSize: 34),
                ),
                Text(
                  'Сундуков: ${winner.chests}',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Heading('Итоговая таблица', size: 17),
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
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        PlayerDot(color: table[i].color, size: 18),
                        const SizedBox(width: 8),
                        Expanded(child: Text(table[i].name)),
                        const Icon(
                          Icons.inventory_2_outlined,
                          size: 16,
                          color: Pal.gold,
                        ),
                        Text(
                          ' ${table[i].chests}   ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${table[i].points} оч.',
                          style: const TextStyle(color: Pal.inkSoft),
                        ),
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
                for (final p in match.players) (name: p.name, color: p.color),
              ], digital: match.digital);
            },
            icon: const Icon(Icons.replay),
            label: const Text('Реванш с теми же'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: ctrl.abandonMatch,
            child: const Text('В главное меню'),
          ),
          if (ctrl.canUndo)
            TextButton(
              onPressed: ctrl.undo,
              child: const Text('Отменить последнее действие'),
            ),
        ],
      ),
    );
  }
}
