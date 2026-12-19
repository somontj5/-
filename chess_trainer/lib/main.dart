import 'package:flutter/material.dart';

import 'data/lines.dart';
import 'logic/progress.dart';
import 'logic/puzzles.dart';
import 'ui/bot_game_screen.dart';
import 'ui/line_screen.dart';
import 'ui/puzzle_screen.dart';

final progress = Progress();
final puzzles = PuzzleStore();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await progress.load();
  await puzzles.load();
  runApp(const ChessTrapApp());
}

class ChessTrapApp extends StatelessWidget {
  const ChessTrapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Chess Trap Trainer',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF2E7D4F), brightness: Brightness.light),
      ),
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
    final pages = [
      const LineList(kind: LineKind.trap),
      const LineList(kind: LineKind.opening),
      const PuzzleHome(),
      const BotSetup(),
    ];
    return Scaffold(
      body: SafeArea(child: pages[_tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.bolt), label: 'Ловушки'),
          NavigationDestination(icon: Icon(Icons.menu_book), label: 'Дебюты'),
          NavigationDestination(icon: Icon(Icons.extension), label: 'Задачи'),
          NavigationDestination(icon: Icon(Icons.smart_toy), label: 'Бот'),
        ],
      ),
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
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Text(kind == LineKind.trap ? 'Ловушки' : 'Дебюты',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              'Выучено $learned из ${lines.length}. Линия считается выученной, '
              'когда вы ${Progress.goal} раза подряд сыграли её без ошибок и подсказок.',
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: lines.isEmpty ? 0 : learned / lines.length),
            if (kind == LineKind.trap)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                    'Ловушки открываются, когда выучен дебют, в котором они встречаются.'),
              ),
            if (due > 0)
              Card(
                color: Colors.amber.shade100,
                child: ListTile(
                  leading: const Icon(Icons.replay),
                  title: Text('Пора повторить: $due'),
                  subtitle: const Text('Помечены значком часов в списке'),
                ),
              ),
            for (final side in Side.values) ...[
              Padding(
                padding: const EdgeInsets.only(top: 16, bottom: 4),
                child: Text(
                  side == Side.white ? 'Играете белыми' : 'Играете чёрными',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final l in lines.where((l) => l.side == side))
                _tile(context, l),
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
    final s = progress.streakOf(l.id);
    String sub;
    if (!open) {
      final names = l.parents
          .map((id) => allLines.firstWhere((x) => x.id == id).title)
          .join(' / ');
      sub = 'Закрыто · выучите: $names';
    } else if (done) {
      final d = progress.daysLeft(l.id);
      sub = due ? 'Пора повторить' : 'Выучено · повтор через $d дн.';
    } else {
      sub = 'Серия $s из ${Progress.goal} · ${(l.moves.length + 1) ~/ 2} ходов';
    }
    final unlocks = l.kind == LineKind.opening ? progress.unlockedBy(l.id) : [];
    if (unlocks.isNotEmpty) sub += ' · ловушек под ним: ${unlocks.length}';
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: !open
              ? Colors.grey.shade400
              : due
                  ? Colors.amber
                  : done
                      ? Colors.green
                      : Colors.grey.shade300,
          child: Icon(
              !open
                  ? Icons.lock
                  : due
                      ? Icons.schedule
                      : done
                          ? Icons.check
                          : (l.isTrap ? Icons.bolt : Icons.school),
              color: done || !open ? Colors.white : Colors.black54),
        ),
        title: Text(l.title),
        subtitle: Text(sub),
        trailing: Icon(open ? Icons.chevron_right : null),
        onTap: () {
          if (!open) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('Сначала выучите дебют: ${l.parents.map((id) => allLines.firstWhere((x) => x.id == id).title).join(' или ')}')));
            return;
          }
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => LineScreen(line: l)));
        },
      ),
    );
  }
}
