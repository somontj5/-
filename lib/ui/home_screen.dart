import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../theme.dart';
import 'games_screen.dart';
import 'rules_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<TextEditingController> _names = [];
  int _count = 4;

  @override
  void initState() {
    super.initState();
    final saved = context.read<AppController>().savedNames;
    for (var i = 0; i < 6; i++) {
      _names.add(TextEditingController(text: i < saved.length ? saved[i] : ''));
    }
    if (saved.length >= 2) _count = saved.length.clamp(2, 6);
  }

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _start() async {
    final ctrl = context.read<AppController>();
    if (ctrl.match != null) {
      final ok = await confirm(context, 'Начать заново?',
          'Незаконченная партия будет удалена.',
          ok: 'НАЧАТЬ');
      if (!ok || !mounted) return;
    }
    final names = <String>[];
    for (var i = 0; i < _count; i++) {
      names.add(_names[i].text.trim().isEmpty
          ? 'Игрок ${i + 1}'
          : _names[i].text.trim());
    }
    if (names.toSet().length != names.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Имена игроков должны отличаться.')),
      );
      return;
    }
    ctrl.startMatch([
      for (var i = 0; i < _count; i++)
        (name: names[i], color: Pal.playerColors[i]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('1234 PARTY QUEST'),
        actions: [
          IconButton(
            tooltip: 'Правила',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const RulesScreen())),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (ctrl.match != null) ...[
              Panel(
                color: const Color(0xFFEFE3B8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Heading('Есть незаконченная партия', size: 18),
                    const SizedBox(height: 4),
                    Text(
                      'Раунд ${ctrl.match!.round}, игроков: ${ctrl.match!.players.length}.',
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: ctrl.resumeMatch,
                      child: const Text('ПРОДОЛЖИТЬ'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
            const Center(child: ScrollBanner('Новая партия')),
            const SizedBox(height: 6),
            Text(
              'Кто играет? Цвет фишки закрепляется за номером места за столом.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Pal.inkSoft),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Row(
                children: [
                  const Expanded(child: Heading('Игроков', size: 18)),
                  IconButton.outlined(
                    onPressed:
                        _count > 2 ? () => setState(() => _count--) : null,
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 44,
                    child: Center(
                      child: Text('$_count',
                          style: const TextStyle(
                              fontFamily: 'Oswald', fontSize: 26)),
                    ),
                  ),
                  IconButton.outlined(
                    onPressed:
                        _count < 6 ? () => setState(() => _count++) : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < _count; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: Color(Pal.playerColors[i]),
                        shape: BoxShape.circle,
                        border: Border.all(color: Pal.ink, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Text('${i + 1}',
                          style: const TextStyle(
                              fontFamily: 'Oswald',
                              color: Colors.white,
                              fontSize: 18)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _names[i],
                        textCapitalization: TextCapitalization.words,
                        maxLength: 14,
                        decoration: InputDecoration(
                          hintText: 'Игрок ${i + 1}',
                          counterText: '',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.flag_outlined),
              label: const Text('НАЧАТЬ ПАРТИЮ'),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const GamesScreen())),
                    icon: const Icon(Icons.casino_outlined),
                    label: Text('ИГРЫ (${ctrl.games.length})'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const SettingsScreen())),
                    icon: const Icon(Icons.tune),
                    label: const Text('НАСТРОЙКИ'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
