import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';

void showPlayerSheet(BuildContext context, String playerId) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ChangeNotifierProvider<AppController>.value(
      value: context.read<AppController>(),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (ctx, sc) => _PlayerSheet(playerId: playerId, controller: sc),
      ),
    ),
  );
}

class _PlayerSheet extends StatelessWidget {
  const _PlayerSheet({required this.playerId, required this.controller});
  final String playerId;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final m = ctrl.match;
    if (m == null) return const SizedBox.shrink();
    final p = m.byId(playerId);
    final s = ctrl.settings;

    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        Row(
          children: [
            PlayerDot(color: p.color, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(p.name,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w700)),
            ),
            IconButton(
              tooltip: 'Переименовать',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _rename(context, ctrl, p),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Panel(
          child: Column(
            children: [
              _Counter(
                icon: const Icon(Icons.favorite, color: Pal.danger),
                label: 'Жизни',
                value: '${p.lives} / ${s.maxLives}',
                onMinus: () => ctrl.changeLives(p, -1),
                onPlus: p.lives < s.maxLives ? () => ctrl.changeLives(p, 1) : null,
              ),
              const Divider(),
              _Counter(
                icon: const Icon(Icons.key_outlined, color: Pal.accent),
                label: 'Очки (ключи)',
                value: '${p.points}',
                onMinus: () => ctrl.adjustPoints(p, -1),
                onPlus: () => ctrl.adjustPoints(p, 1),
              ),
              const Divider(),
              _Counter(
                icon: const Icon(Icons.inventory_2_outlined, color: Pal.gold),
                label: 'Сундуки',
                value: '${p.chests} / ${s.chestsToWin}',
                onMinus: () => ctrl.adjustChests(p, -1),
                onPlus: () => ctrl.adjustChests(p, 1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Кнопки + и − пригодятся, если нужно учесть карточку или поправить ошибку.',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: Pal.inkSoft),
        ),
        const SizedBox(height: 14),
        Text('Смертей за партию: ${p.deaths}',
            style: const TextStyle(color: Pal.inkSoft, fontSize: 13)),
      ],
    );
  }

  Future<void> _rename(
      BuildContext context, AppController ctrl, Player p) async {
    final tc = TextEditingController(text: p.name);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Имя игрока'),
        content: TextField(controller: tc, maxLength: 14, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, tc.text),
              child: const Text('Готово')),
        ],
      ),
    );
    tc.dispose();
    if (res != null) ctrl.renamePlayer(p, res);
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.icon,
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });
  final Widget icon;
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
          IconButton.outlined(
              onPressed: onMinus, icon: const Icon(Icons.remove, size: 20)),
          SizedBox(
            width: 64,
            child: Center(
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700)),
            ),
          ),
          IconButton.outlined(
              onPressed: onPlus, icon: const Icon(Icons.add, size: 20)),
        ],
      );
}
