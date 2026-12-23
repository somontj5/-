import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/explain.dart';
import 'data/lines.dart';
import 'logic/games.dart';
import 'logic/progress.dart';
import 'logic/puzzles.dart';
import 'ui/analysis_tab.dart';
import 'ui/bot_game_screen.dart';
import 'ui/friend_screen.dart';
import 'ui/line_screen.dart';
import 'ui/progress_tab.dart';
import 'ui/puzzle_screen.dart';
import 'ui/theme.dart';

final progress = Progress();
final puzzles = PuzzleStore();
final games = GameStore();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await progress.load();
  await puzzles.load();
  await games.load();
  await Explain.load();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.edge,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const ChessTrapApp());
}

class ChessTrapApp extends StatelessWidget {
  const ChessTrapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chess Trap Trainer',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    const pages = [
      _Tabbed(
        title: 'Учить',
        tabs: ['Дебюты', 'Ловушки'],
        children: [
          LineList(kind: LineKind.opening),
          LineList(kind: LineKind.trap),
        ],
      ),
      PuzzleHome(),
      _Tabbed(
        title: 'Играть',
        tabs: ['С ботом', 'С другом'],
        children: [BotSetup(), FriendHome(embedded: true)],
      ),
      AnalysisTab(),
      ProgressTab(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: ListenableBuilder(
        listenable: Listenable.merge([progress, puzzles]),
        builder: (context, _) {
          Widget icon(IconData i, int n) => n > 0
              ? Badge(
                  label: Text('$n'),
                  backgroundColor: C.gold,
                  textColor: const Color(0xFF21201D),
                  child: Icon(i))
              : Icon(i);
          return NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(
                  icon: icon(Icons.school, progress.dueLines.length),
                  label: 'Учить'),
              NavigationDestination(
                  icon: icon(Icons.extension, puzzles.dueCount),
                  label: 'Задачи'),
              const NavigationDestination(
                  icon: Icon(Icons.sports_esports), label: 'Играть'),
              const NavigationDestination(
                  icon: Icon(Icons.analytics), label: 'Анализ'),
              const NavigationDestination(
                  icon: Icon(Icons.insights), label: 'Прогресс'),
            ],
          );
        },
      ),
    );
  }
}

/// Раздел с вкладками наверху.
class _Tabbed extends StatelessWidget {
  final String title;
  final List<String> tabs;
  final List<Widget> children;
  const _Tabbed(
      {required this.title, required this.tabs, required this.children});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      key: ValueKey(title),
      length: tabs.length,
      child: Column(children: [
        TabBar(
          labelColor: C.green,
          unselectedLabelColor: C.sub,
          indicatorColor: C.green,
          labelStyle:
              const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          tabs: [for (final t in tabs) Tab(text: t)],
        ),
        Expanded(child: TabBarView(children: children)),
      ]),
    );
  }
}

class LineList extends StatelessWidget {
  final LineKind kind;
  const LineList({super.key, required this.kind});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: progress,
      builder: (context, _) {
        final lines = allLines.where((l) => l.kind == kind).toList();
        final learned = progress.learnedOf(kind);
        final due = progress.dueLines.where((l) => l.kind == kind).length;
        final isTrap = kind == LineKind.trap;
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          children: [
            _Summary(
              learned: learned,
              total: lines.length,
              hint: isTrap
                  ? 'Ловушка открывается, когда выучен дебют, в котором она встречается.'
                  : 'Выучите дебют — под ним откроются ловушки.',
            ),
            if (due > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: C.gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10)),
                child: Row(children: [
                  const Icon(Icons.schedule, color: C.gold),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Text('Пора повторить: $due',
                          style: const TextStyle(
                              color: C.gold, fontWeight: FontWeight.w800))),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => TrainScreen(
                            line: progress.dueLines
                                .firstWhere((l) => l.kind == kind)))),
                    child: const Text('Повторить',
                        style: TextStyle(
                            color: C.gold, fontWeight: FontWeight.w900)),
                  ),
                ]),
              ),
            ],
            for (final side in Side.values) ...[
              Padding(
                padding: const EdgeInsets.only(top: 22, bottom: 8),
                child: Row(children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: side == Side.white ? Colors.white : Colors.black,
                      border: Border.all(color: C.sub, width: 1.5),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(side == Side.white ? 'ЗА БЕЛЫХ' : 'ЗА ЧЁРНЫХ',
                      style: const TextStyle(
                          fontSize: 12,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                          color: C.sub)),
                ]),
              ),
              Container(
                decoration: BoxDecoration(
                    color: C.surface, borderRadius: BorderRadius.circular(12)),
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final e
                      in lines.where((l) => l.side == side).toList().asMap().entries) ...[
                    if (e.key > 0)
                      const Divider(height: 1, thickness: 1, indent: 76),
                    _tile(context, e.value),
                  ],
                ]),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _tile(BuildContext context, OpeningLine l) {
    final open = progress.isUnlocked(l);
    final done = progress.isLearned(l.id);
    final due = progress.isDue(l.id);
    String sub;
    Color subColor = C.sub;
    if (!open) {
      final names = l.parents
          .map((id) => allLines.firstWhere((x) => x.id == id).title)
          .join(' / ');
      sub = 'Выучите: $names';
    } else if (due) {
      sub = 'Пора повторить';
      subColor = C.gold;
    } else if (done) {
      sub = 'Выучено · повтор через ${progress.daysLeft(l.id)} дн.';
      subColor = C.green;
    } else {
      final n = l.paths.length;
      sub = '${(l.moves.length + 1) ~/ 2} ходов · путей: $n';
    }
    final unlocks = l.kind == LineKind.opening ? progress.unlockedBy(l.id) : [];
    return InkWell(
      onTap: () {
        if (!open) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Сначала выучите: ${l.parents.map((id) => allLines.firstWhere((x) => x.id == id).title).join(' или ')}')));
          return;
        }
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => LineScreen(line: l)));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(children: [
          PieceTile(line: l, locked: !open),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: open ? C.text : C.sub)),
              const SizedBox(height: 3),
              Text(sub,
                  style: TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600, color: subColor)),
              if (unlocks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('Открывает ловушек: ${unlocks.length}',
                      style: const TextStyle(
                          fontSize: 12, color: C.blue, fontWeight: FontWeight.w600)),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          if (open && !done)
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${progress.starsOf(l.id)}/${progress.totalStars(l.id)}',
                  style: const TextStyle(
                      color: C.gold, fontWeight: FontWeight.w900, fontSize: 13)),
              const Icon(Icons.star_rounded, color: C.gold, size: 18),
            ]),
          if (open && done)
            Icon(due ? Icons.schedule : Icons.check_circle,
                color: due ? C.gold : C.green, size: 24),
        ]),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final int learned;
  final int total;
  final String hint;
  const _Summary({required this.learned, required this.total, required this.hint});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration:
          BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$learned',
              style: const TextStyle(
                  fontSize: 34, fontWeight: FontWeight.w900, color: C.green, height: 1)),
          Text(' / $total выучено',
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: C.sub)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : learned / total,
            minHeight: 8,
            backgroundColor: C.surface2,
            color: C.green,
          ),
        ),
        const SizedBox(height: 10),
        Text(hint, style: const TextStyle(fontSize: 12.5, color: C.sub, height: 1.3)),
      ]),
    );
  }
}
