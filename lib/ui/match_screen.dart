import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/board.dart';
import '../models/models.dart';
import '../sfx.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'dice.dart';
import 'home_screen.dart';
import 'hud.dart';
import 'items.dart';
import 'map_view.dart';
import 'phases.dart';

/// Большая игра.
class MatchScreen extends StatefulWidget {
  const MatchScreen({super.key});

  @override
  State<MatchScreen> createState() => _MatchScreenState();
}

class _MatchScreenState extends State<MatchScreen> {
  Timer? _walk;

  @override
  void dispose() {
    _walk?.cancel();
    super.dispose();
  }

  /// Пока дорога одна, фишка идёт сама, шаг за шагом.
  void _schedule(AppController ctrl, Match m) {
    if (_walk != null || ctrl.stepOptions.length != 1) return;
    // первый шаг — когда кубик докрутится
    final first = m.stepsLeft == m.dice;
    _walk = Timer(Duration(milliseconds: first ? 950 : 320), () {
      _walk = null;
      if (!mounted) return;
      // пока открыт диалог, фишка ждёт
      if (ModalRoute.of(context)?.isCurrent ?? false) {
        ctrl.autoStep();
      } else {
        setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = ctrl.match;
    if (m == null) return const SizedBox.shrink();
    if (m.phase == Phase.board) _schedule(ctrl, m);
    final notices = ctrl.takeNotices();

    final Widget screen = switch (m.phase) {
      Phase.board => _board(ctrl, m),
      Phase.wheel => Backdrop(
        dim: 0.65,
        child: GameReel(key: ValueKey(m.round)),
      ),
      Phase.play => const Backdrop(dim: 0.65, child: RulesView()),
      Phase.results => Backdrop(
        dim: 0.65,
        child: PlacesView(key: ValueKey('places-${m.round}')),
      ),
      Phase.summary => const Backdrop(dim: 0.65, child: AwardsView()),
      Phase.finished => const Backdrop(child: WinnerView()),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ctrl.leaveToMenu();
      },
      child: Stack(
        children: [
          Positioned.fill(child: screen),
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: Toasts(incoming: notices),
            ),
          ),
        ],
      ),
    );
  }

  Widget _board(AppController ctrl, Match m) => Scaffold(
    backgroundColor: const Color(0xFF2A86B8),
    body: LayoutBuilder(
      builder: (context, box) {
        final screen = box.biggest;
        final safe = MediaQuery.paddingOf(context);
        final edge = max(safe.left, safe.right);
        // на экранах у́же 20:9 панели ужимаются, чтобы карта была крупнее
        final wide = (screen.width * 0.18).clamp(100.0, 176.0);
        final spare = MapGeometry.spare(screen) - edge;
        final narrow = (screen.width * 0.135).clamp(96.0, wide);
        final panel = spare.clamp(narrow, wide);
        final geo = MapGeometry(screen, panel + edge);

        Widget hole(Rect rect, Widget child) => Positioned.fromRect(
          rect: rect,
          child: Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: child),
          ),
        );

        // по кругу: левый верх, правый верх, правый низ, левый низ
        final n = m.players.length;
        final leftCount = (n + 1) ~/ 2, rightCount = n - leftCount;
        Widget seat(int i) {
          final right = i >= 1 && (n <= 2 || i <= rightCount);
          // номер сверху вниз в своём столбце
          final row = right ? i - 1 : (i == 0 ? 0 : n - i);
          final count = right ? rightCount : leftCount;
          final y = count == 1 ? -1.0 : -1.0 + 2 * row / (count - 1);
          final slot = (screen.height - 8) / max(2, count);
          final top = count == 1
              ? 4.0
              : 4 + row * (screen.height - 8 - slot) / (count - 1);
          return Positioned(
            left: right ? null : edge + 4,
            right: right ? edge + 4 : null,
            top: top,
            width: panel - 6,
            height: slot - 3,
            child: PlayerPanel(
              player: m.players[i],
              settings: ctrl.settings,
              active: m.players[i].id == m.current.id,
              alignment: Alignment(right ? 1 : -1, y),
            ),
          );
        }

        return Stack(
          children: [
            Positioned.fill(
              child: MapView(
                geo: geo,
                match: m,
                options: ctrl.stepOptions,
                finishes: ctrl.finishCells,
                cost: ctrl.settings.chestCost,
                onStep: ctrl.stepTo,
              ),
            ),
            for (var i = 0; i < n; i++) seat(i),
            hole(geo.grid(0.45, 0.45, 3.55, 2.55), _turnCard(ctrl, m)),
            hole(geo.grid(4.45, 0.45, 8.55, 2.55), _roundCard(ctrl, m)),
            hole(geo.grid(0.45, 3.45, 3.55, 5.55), _menu(ctrl)),
            hole(geo.grid(4.45, 3.45, 8.55, 5.55), _actions(ctrl, m)),
            if (m.offer) Positioned.fill(child: _offer(ctrl, m)),
          ],
        );
      },
    ),
  );

  Widget _plate({required Widget child, double width = 180}) => Container(
    width: width,
    padding: const EdgeInsets.all(7),
    decoration: BoxDecoration(
      color: Pal.paper.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Pal.ink, width: 2.5),
    ),
    child: child,
  );

  Widget _turnCard(AppController ctrl, Match m) {
    final p = m.current;
    final hint = m.walking
        ? (ctrl.stepOptions.length > 1
              ? 'Развилка! Нажмите, куда идти'
              : 'Идём... осталось ${m.stepsLeft}')
        : m.event ??
              (m.dice == null ? 'Предмет (если нужно) и кубик' : 'Ход сделан');
    return _plate(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Ходит ${p.name}',
            textAlign: TextAlign.center,
            style: TextStyle(color: shade(Color(p.color), 0.1), fontSize: 17),
          ),
          Text(
            hint,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _roundCard(AppController ctrl, Match m) => _plate(
    width: 170,
    child: Row(
      children: [
        const ItemImage.chest(size: 40),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Раунд ${m.round}', style: const TextStyle(fontSize: 15)),
              Text(
                'Клад на точке ${m.chestNo}',
                style: const TextStyle(fontSize: 11),
              ),
              Text(
                'Шагов до него: ${Board.distance(m.current.position, Board.chestNode(m.chestNo), prev: m.current.prev)}',
                style: const TextStyle(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _menu(AppController ctrl) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _small('menu', Icons.menu, _pause),
      const SizedBox(width: 4),
      _small('help', Icons.help, () => showRules(context)),
      const SizedBox(width: 4),
      _small('undo', Icons.undo, ctrl.canUndo ? ctrl.undo : null),
      const SizedBox(width: 4),
      ValueListenableBuilder(
        valueListenable: Sfx.on,
        builder: (_, on, __) => _small(
          'sound',
          on ? Icons.volume_up : Icons.volume_off,
          Sfx.toggle,
        ),
      ),
    ],
  );

  Widget _small(String key, IconData icon, VoidCallback? onTap) =>
      IconButton.filled(
        key: ValueKey(key),
        style: IconButton.styleFrom(
          backgroundColor: Pal.ink,
          disabledBackgroundColor: Pal.ink.withValues(alpha: 0.5),
        ),
        icon: Icon(
          icon,
          color: onTap == null ? Pal.line : Colors.white,
          size: 22,
        ),
        onPressed: onTap,
      );

  Widget _actions(AppController ctrl, Match m) {
    final p = m.current;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.dice != null) ...[
            RollingDice(
              key: ValueKey('dice-${m.round}-${m.turn}-${m.dice}'),
              value: m.dice!,
              size: 52,
            ),
            const SizedBox(width: 10),
          ],
          if (m.dice == null) ...[
            BigButton(
              'Сундучок ${p.cards.length}',
              size: 15,
              color: const Color(0xFF9B5DE5),
              onTap: () => showBag(context, p.id),
            ),
            const SizedBox(width: 10),
            BigButton(
              'Кубик',
              icon: Icons.casino,
              size: 24,
              onTap: ctrl.rollMove,
            ),
          ] else if (m.moved)
            BigButton(
              'Дальше',
              icon: Icons.arrow_forward,
              size: 22,
              color: const Color(0xFF2DB85A),
              onTap: m.offer ? null : ctrl.endTurn,
            ),
        ],
      ),
    );
  }

  Widget _offer(AppController ctrl, Match m) => ColoredBox(
    color: Colors.black54,
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: _plate(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ItemImage.chest(size: 110),
              Text(
                '${m.current.name} нашёл клад!',
                style: const TextStyle(fontSize: 20),
              ),
              Text(
                'Открыть за ${ctrl.settings.chestCost} ключей? '
                'Есть ${m.current.points}.',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  BigButton(
                    'Открыть',
                    color: const Color(0xFFD99100),
                    onTap: ctrl.openChest,
                  ),
                  const SizedBox(width: 12),
                  BigButton('Мимо', color: Pal.ink, onTap: ctrl.skipChest),
                ],
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _pause() async {
    final ctrl = context.read<AppController>();
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Пауза'),
        content: const Text('Партия сохраняется сама.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Играть дальше'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'menu'),
            child: const Text('В меню'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'quit'),
            child: const Text(
              'Удалить партию',
              style: TextStyle(color: Pal.danger),
            ),
          ),
        ],
      ),
    );
    if (action == 'menu') ctrl.leaveToMenu();
    if (action == 'quit') ctrl.abandonMatch();
  }
}
