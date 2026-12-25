import 'package:flutter/material.dart';

import '../games/arena.dart';
import '../games/games.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'game_screen.dart';

/// Мини-игры без поля, со счётом побед.
class QuickScreen extends StatefulWidget {
  const QuickScreen({super.key, required this.fighters});
  final List<Fighter> fighters;

  @override
  State<QuickScreen> createState() => _QuickScreenState();
}

class _QuickScreenState extends State<QuickScreen> {
  late final _wins = List<int>.filled(widget.fighters.length, 0);

  Future<void> _play(GameInfo g) async {
    final rank = await playGame(context, g, widget.fighters);
    if (rank != null && mounted) setState(() => _wins[rank.first]++);
  }

  @override
  Widget build(BuildContext context) {
    return Backdrop(
      child: Column(
        children: [
          Row(
            children: [
              BigButton('Назад',
                  color: Pal.danger, onTap: () => Navigator.pop(context)),
              const Spacer(),
              for (var i = 0; i < widget.fighters.length; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Board2D(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    color: Color(widget.fighters[i].color),
                    child: Text('★ ${_wins[i]}',
                        style: const TextStyle(color: Colors.white, fontSize: 18)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.extent(
              maxCrossAxisExtent: 220,
              childAspectRatio: 1.5,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              padding: const EdgeInsets.only(bottom: 10),
              children: [
                for (final g in allGames)
                  GestureDetector(
                    onTap: () => _play(g),
                    child: Board2D(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          children: [
                            Icon(g.icon, size: 48, color: Pal.orange),
                            Text(g.name, style: const TextStyle(fontSize: 20)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
