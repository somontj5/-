import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../theme.dart';
import 'fx.dart';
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
  bool _digital = true;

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
      final ok = await confirm(
        context,
        'Начать заново?',
        'Незаконченная партия будет удалена.',
        ok: 'Начать',
      );
      if (!ok || !mounted) return;
    }
    final names = <String>[];
    for (var i = 0; i < _count; i++) {
      names.add(
        _names[i].text.trim().isEmpty
            ? 'Игрок ${i + 1}'
            : _names[i].text.trim(),
      );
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
    ], digital: _digital);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    return GameScaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Правила',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RulesScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const PopIn(child: _Logo()),
            const SizedBox(height: 18),
            if (ctrl.match != null) ...[
              Panel(
                color: Pal.accentSoft,
                borderColor: Pal.accentSoft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Heading('Есть незаконченная партия', size: 18),
                    const SizedBox(height: 4),
                    Text(
                      'Раунд ${ctrl.match!.round}, игроков: ${ctrl.match!.players.length}.',
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: ctrl.resumeMatch,
                      child: const Text('Продолжить'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
            const Heading('Новая партия', size: 24),
            const SizedBox(height: 4),
            Text(
              'Кто играет? Цвет закрепляется за номером места за столом.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Pal.inkSoft),
            ),
            const SizedBox(height: 14),
            Panel(
              child: Row(
                children: [
                  const Expanded(child: Heading('Игроков', size: 18)),
                  IconButton.outlined(
                    onPressed: _count > 2
                        ? () => setState(() => _count--)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 44,
                    child: Center(
                      child: Text(
                        '$_count',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: _count < 6
                        ? () => setState(() => _count++)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < _count; i++)
              Appear(
                key: ValueKey('seat-$i'),
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          PlayerDot(color: Pal.playerColors[i], size: 40),
                          Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontFamily: titleFont,
                              color: Colors.white,
                              fontSize: 18,
                            ),
                          ),
                        ],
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
              ),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Поле и карточки в игре'),
                subtitle: Text(
                  _digital
                      ? 'Бумажная карта и колода не нужны.'
                      : 'Играем на бумажной карте, приложение считает.',
                  style: const TextStyle(fontSize: 13),
                ),
                value: _digital,
                onChanged: (v) => setState(() => _digital = v),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Начать партию'),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const GamesScreen()),
                    ),
                    icon: const Icon(Icons.casino_outlined),
                    label: Text('Игры (${ctrl.games.length})'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsScreen()),
                    ),
                    icon: const Icon(Icons.tune),
                    label: const Text('Настройки'),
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

/// Название игры: четыре разноцветные фишки с цифрами.
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 4; i++)
              Transform.rotate(
                angle: i.isEven ? -0.12 : 0.12,
                child: Container(
                  width: 58,
                  height: 62,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Color(Pal.playerColors[i]),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: shade(Color(Pal.playerColors[i]), 0.5),
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontFamily: titleFont,
                      fontSize: 34,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'PARTY QUEST',
          style: TextStyle(
            fontFamily: titleFont,
            fontSize: 26,
            letterSpacing: 3,
            color: Pal.gold,
          ),
        ),
      ],
    );
  }
}
