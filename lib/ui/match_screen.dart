import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'fx.dart';
import 'games_screen.dart';
import 'phases.dart';
import 'player_sheet.dart';
import 'rules_screen.dart';
import 'settings_screen.dart';

class MatchScreen extends StatelessWidget {
  const MatchScreen({super.key});

  static String phaseTitle(Phase p) => switch (p) {
        Phase.order => 'Порядок хода',
        Phase.board => 'Ходы',
        Phase.wheel => 'Колесо',
        Phase.play => 'Игра',
        Phase.results => 'Итоги игры',
        Phase.summary => 'Итоги раунда',
        Phase.finished => 'Победа',
      };

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = ctrl.match;
    if (m == null) return const SizedBox.shrink();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) _flushNotices(context);
    });

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ctrl.leaveToMenu();
      },
      child: GameScaffold(
        appBar: AppBar(
          titleSpacing: 16,
          title: Row(
            children: [
              Text('Раунд ${m.round}'),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  phaseTitle(m.phase),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 15,
                      color: Pal.accent,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Отменить последнее действие',
              onPressed: ctrl.canUndo ? ctrl.undo : null,
              icon: const Icon(Icons.undo),
            ),
            PopupMenuButton<String>(
              color: Pal.paperLight,
              onSelected: (v) => _menu(context, v),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'home', child: Text('В меню (партия сохранится)')),
                PopupMenuItem(value: 'rules', child: Text('Правила')),
                PopupMenuItem(value: 'games', child: Text('Список игр')),
                PopupMenuItem(value: 'settings', child: Text('Настройки')),
                PopupMenuItem(value: 'log', child: Text('Журнал партии')),
                PopupMenuItem(value: 'end', child: Text('Завершить партию')),
                PopupMenuItem(value: 'quit', child: Text('Выйти без сохранения')),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _Scoreboard(match: m),
              const Divider(height: 0),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: AnimatedSwitcher(
                        duration: Duration(
                            milliseconds: noMotion(context) ? 0 : 350),
                        switchInCurve: Curves.easeOutCubic,
                        transitionBuilder: (child, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween(
                                    begin: const Offset(0.12, 0),
                                    end: Offset.zero)
                                .animate(a),
                            child: child,
                          ),
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(m.phase),
                          child: PhaseBody(match: m),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _menu(BuildContext context, String v) async {
    final ctrl = context.read<AppController>();
    switch (v) {
      case 'home':
        ctrl.leaveToMenu();
      case 'rules':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const RulesScreen()));
      case 'games':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const GamesScreen()));
      case 'settings':
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => const SettingsScreen()));
      case 'log':
        _showLog(context, ctrl.match!.log);
      case 'end':
        if (ctrl.match!.phase == Phase.finished) return;
        final ok = await confirm(
            context,
            'Завершить партию?',
            'Победителем станет тот, у кого больше сундуков, а при равенстве — очков.',
            ok: 'Завершить');
        if (ok) ctrl.finishMatchNow();
      case 'quit':
        final ok = await confirm(context, 'Выйти без сохранения?',
            'Текущая партия будет удалена.',
            ok: 'Удалить');
        if (ok) ctrl.abandonMatch();
    }
  }

  void _showLog(BuildContext context, List<String> log) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (_, sc) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Heading('Журнал партии', size: 20),
            ),
            const Divider(height: 0),
            Expanded(
              child: log.isEmpty
                  ? const Center(child: Text('Пока пусто.'))
                  : ListView.separated(
                      controller: sc,
                      padding: const EdgeInsets.all(14),
                      itemCount: log.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final line = log[log.length - 1 - i];
                        return Text(line, style: const TextStyle(fontSize: 14.5));
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _flushNotices(BuildContext context) {
    final ctrl = context.read<AppController>();
    final list = ctrl.takeNotices();
    if (list.isEmpty) return;
    final messenger = ScaffoldMessenger.of(context);
    final severe = list.where((n) => n.severe).toList();
    final soft = list.where((n) => !n.severe).toList();
    if (soft.isNotEmpty) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(soft.map((e) => e.text).join('\n')),
        ));
    }
    if (severe.isNotEmpty) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Внимание'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final n in severe)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(n.text, style: const TextStyle(fontSize: 16)),
                ),
            ],
          ),
          actions: [
            FilledButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Понятно')),
          ],
        ),
      );
    }
  }
}

class _Scoreboard extends StatelessWidget {
  const _Scoreboard({required this.match});
  final Match match;

  @override
  Widget build(BuildContext context) {
    final settings = context.read<AppController>().settings;
    final showWater = match.phase == Phase.wheel ||
        match.phase == Phase.play ||
        match.phase == Phase.results;

    return Container(
      color: const Color(0x40000000),
      height: 108,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        itemCount: match.players.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final p = match.players[i];
          final isWater = showWater && p.id == match.waterId;
          return SizedBox(
            width: 132,
            child: Panel(
              padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
              borderColor: Color(p.color),
              borderWidth: match.digital &&
                      match.phase == Phase.board &&
                      p.id == match.current.id
                  ? 4
                  : 2,
              onTap: () => showPlayerSheet(context, p.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      PlayerDot(color: p.color, size: 12),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 14.5)),
                      ),
                      if (isWater)
                        const Icon(Icons.water_drop, size: 14, color: Pal.accent),
                    ],
                  ),
                  Hearts(lives: p.lives, max: settings.maxLives, size: 15),
                  Row(
                    children: [
                      CountUp(p.points,
                          style: const TextStyle(
                              fontFamily: titleFont,
                              fontSize: 18,
                              color: Pal.gold)),
                      const Text(' оч.',
                          style: TextStyle(fontSize: 12, color: Pal.inkSoft)),
                      const Spacer(),
                      const Icon(Icons.inventory_2_outlined,
                          size: 14, color: Pal.gold),
                      Text(' ${p.chests}',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
