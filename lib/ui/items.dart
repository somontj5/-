/// Предметы: картинки, сундучок игрока и всплывающие сообщения.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'fx.dart';

class ItemImage extends StatelessWidget {
  ItemImage(CardType card, {super.key, required this.size}) : name = card.name;
  const ItemImage.chest({super.key, required this.size}) : name = 'chest';

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/items/$name.png',
    width: size,
    height: size,
    cacheWidth: 256,
    filterQuality: FilterQuality.medium,
  );
}

/// Сундучок игрока. Использовать предмет может только тот, чей ход, и до
/// броска кубика.
Future<void> showBag(BuildContext context, String playerId) async {
  final ctrl = context.read<AppController>();
  final card = await showDialog<CardType>(
    context: context,
    builder: (ctx) {
      final m = ctrl.match!;
      final p = m.byId(playerId);
      final mine = m.current.id == p.id;
      return Dialog(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Сундучок: ${p.name}',
                  style: TextStyle(
                    fontSize: 20,
                    color: shade(Color(p.color), 0.15),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  !mine
                      ? 'Предмет можно применить только в свой ход.'
                      : m.dice == null
                      ? 'Нажмите на предмет, чтобы применить.'
                      : 'Кубик уже брошен — предметы до броска.',
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 10),
                if (p.cards.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Пусто. Предметы дают за места в играх '
                      'и на клетках с подарком.',
                    ),
                  )
                else
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in CardType.values)
                        if (p.cards.contains(c))
                          _ItemTile(
                            card: c,
                            count: p.cards.where((e) => e == c).length,
                            enabled: mine && ctrl.canUseCard(c),
                            onTap: () => Navigator.pop(ctx, c),
                          ),
                    ],
                  ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Закрыть'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  if (card == null || !context.mounted) return;
  if (!card.needsTarget) {
    ctrl.useCard(card);
    return;
  }
  final target = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text('${card.title}: на кого?'),
      content: Wrap(
        spacing: 10,
        runSpacing: 12,
        children: [
          for (final q in ctrl.targetsFor(card))
            BigButton(
              q.name,
              size: 16,
              color: Color(q.color),
              onTap: () => Navigator.pop(ctx, q.id),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Отмена'),
        ),
      ],
    ),
  );
  if (target != null) ctrl.useCard(card, targetId: target);
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.card,
    required this.count,
    required this.enabled,
    required this.onTap,
  });
  final CardType card;
  final int count;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: ValueKey('item-${card.name}'),
    onTap: enabled ? onTap : null,
    child: Container(
      width: 116,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: enabled ? const Color(0xFFFFF1C2) : const Color(0xFFEDEAE0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: enabled ? Pal.ink : Pal.line,
          width: enabled ? 3 : 2,
        ),
      ),
      child: Column(
        children: [
          ItemImage(card, size: 56),
          Text(
            '${card.title} ×$count',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 2),
          SizedBox(
            height: 40,
            child: Text(
              card.rule,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Очередь коротких сообщений сверху по центру. Нажатиям не мешает.
class Toasts extends StatefulWidget {
  const Toasts({super.key, required this.incoming});
  final List<Notice> incoming;

  @override
  State<Toasts> createState() => _ToastsState();
}

class _ToastsState extends State<Toasts> {
  final List<Notice> _queue = [];
  Timer? _timer;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _take();
  }

  @override
  void didUpdateWidget(Toasts old) {
    super.didUpdateWidget(old);
    _take();
  }

  void _take() {
    _queue.addAll(widget.incoming);
    if (_timer == null && _queue.isNotEmpty) _schedule();
  }

  void _schedule() {
    _timer = Timer(
      Duration(milliseconds: _queue.first.severe ? 3200 : 1900),
      () {
        setState(() {
          _queue.removeAt(0);
          _shown++;
          _timer = null;
          if (_queue.isNotEmpty) _schedule();
        });
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_queue.isEmpty) return const SizedBox.shrink();
    final n = _queue.first;
    final width = MediaQuery.sizeOf(context).width;
    return IgnorePointer(
      child: Stack(
        children: [
          if (n.item == CardType.fighter && !noMotion(context))
            TweenAnimationBuilder<double>(
              key: ValueKey('jet-$_shown'),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 1100),
              curve: Curves.easeInOut,
              builder: (_, t, child) => Positioned(
                left: -140 + t * (width + 280),
                top: MediaQuery.sizeOf(context).height * (0.5 - 0.15 * t),
                child: child!,
              ),
              child: ItemImage(CardType.fighter, size: 130),
            ),
          Align(
            alignment: const Alignment(0, -0.2),
            child: PopIn(
              key: ValueKey(_shown),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 360),
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: n.severe ? Pal.danger : Pal.paper,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Pal.ink, width: 3),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (n.item != null) ...[
                      ItemImage(n.item!, size: 44),
                      const SizedBox(width: 8),
                    ] else if (n.chest) ...[
                      const ItemImage.chest(size: 44),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        n.text,
                        style: TextStyle(
                          fontSize: 15,
                          color: n.severe ? Colors.white : Pal.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
