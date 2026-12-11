import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'board_view.dart';
import 'phases.dart' show PlayerDot;

void showPlayerSheet(BuildContext context, String playerId) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ChangeNotifierProvider<AppController>.value(
      value: context.read<AppController>(),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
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
            PlayerDot(player: p, size: 30),
            const SizedBox(width: 10),
            Expanded(child: Heading(p.name, size: 26)),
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
                icon: const Icon(Icons.favorite, color: Pal.accent),
                label: 'Жизни',
                value: '${p.lives} / ${s.maxLives}',
                onMinus: () => ctrl.adjust(p, lives: -1),
                onPlus: () => ctrl.adjust(p, lives: 1),
              ),
              const Divider(),
              _Counter(
                icon: const Icon(Icons.stars_outlined),
                label: 'Очки (ключи)',
                value: '${p.points}',
                onMinus: () => ctrl.adjust(p, points: -1),
                onPlus: () => ctrl.adjust(p, points: 1),
              ),
              const Divider(),
              _Counter(
                icon: const Icon(Icons.inventory_2_outlined, color: Pal.gold),
                label: 'Сундуки',
                value: '${p.chests} / ${s.chestsToWin}',
                onMinus: () => ctrl.adjust(p, chests: -1),
                onPlus: () => ctrl.adjust(p, chests: 1),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Кнопки ± — ручная поправка, если где-то ошиблись.',
          style: TextStyle(color: Pal.inkSoft, fontSize: 13),
        ),
        if (p.hasShield)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Row(children: [
              Icon(Icons.shield, color: Pal.good, size: 18),
              SizedBox(width: 6),
              Text('Щит активен'),
            ]),
          ),
        const SizedBox(height: 16),
        const Heading('Предметы', size: 17, color: Pal.accent),
        const SizedBox(height: 8),
        if (p.items.isEmpty)
          const Text('Пока нет предметов.',
              style: TextStyle(color: Pal.inkSoft))
        else
          for (final it in p.items.toSet())
            _ItemRow(player: p, item: it, count: p.items.where((e) => e == it).length),
        const SizedBox(height: 16),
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
        title: const Text('ИМЯ ИГРОКА'),
        content: TextField(controller: tc, maxLength: 14, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('ОТМЕНА')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, tc.text),
              child: const Text('ОК')),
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
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
          IconButton.outlined(
              visualDensity: VisualDensity.compact,
              onPressed: onMinus,
              icon: const Icon(Icons.remove, size: 18)),
          SizedBox(
            width: 62,
            child: Center(
              child: Text(value,
                  style: const TextStyle(fontFamily: 'Oswald', fontSize: 20)),
            ),
          ),
          IconButton.outlined(
              visualDensity: VisualDensity.compact,
              onPressed: onPlus,
              icon: const Icon(Icons.add, size: 18)),
        ],
      );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.player, required this.item, required this.count});
  final Player player;
  final ItemType item;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.read<AppController>();
    final reason = ctrl.itemBlockReason(player, item);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(itemIcon(item), size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Heading('${item.title}${count > 1 ? '  ×$count' : ''}',
                          size: 17),
                      Text(item.rule, style: const TextStyle(fontSize: 13.5)),
                    ],
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 14)),
                  onPressed: reason != null
                      ? null
                      : () async {
                          Player? target;
                          if (item.needsTarget) {
                            target = await _pickTarget(context, ctrl, player);
                            if (target == null) return;
                          }
                          ctrl.useItem(player, item, target: target);
                          if (context.mounted) Navigator.pop(context);
                        },
                  child: const Text('ЮЗ'),
                ),
              ],
            ),
            if (reason != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(reason,
                    style: const TextStyle(color: Pal.accent, fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }

  Future<Player?> _pickTarget(
      BuildContext context, AppController ctrl, Player me) {
    final others = ctrl.match!.players.where((p) => p.id != me.id).toList();
    return showDialog<Player>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('ЦЕЛЬ: ${item.title.toUpperCase()}'),
        children: [
          for (final o in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, o),
              child: Row(children: [
                PlayerDot(player: o),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(o.name, style: const TextStyle(fontSize: 17))),
                Hearts(lives: o.lives, max: ctrl.settings.maxLives, size: 14),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Строка предметов с кнопкой использования — для экрана хода.
class ItemWrap extends StatelessWidget {
  const ItemWrap({super.key, required this.player});
  final Player player;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final it in player.items.toSet())
          ActionChip(
            backgroundColor: Pal.paperLight,
            side: const BorderSide(color: Pal.ink, width: 2),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            avatar: Icon(itemIcon(it), size: 18),
            label: Text(
              '${it.title}${player.items.where((e) => e == it).length > 1 ? ' ×${player.items.where((e) => e == it).length}' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            onPressed: () => showPlayerSheet(context, player.id),
          ),
      ],
    );
  }
}
