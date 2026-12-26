import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../games/arena.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';
import 'quick_screen.dart';

enum Slot { human, bot, off }

/// Кто играет: каждый цвет — человек, бот или пусто.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.board});
  final bool board;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _slots = [Slot.human, Slot.bot, Slot.bot, Slot.bot];

  List<int> get _used =>
      [for (var i = 0; i < 4; i++) if (_slots[i] != Slot.off) i];

  Future<void> _go() async {
    final fighters = [
      for (final i in _used)
        Fighter(Pal.playerNames[i], Pal.playerColors[i], bot: _slots[i] == Slot.bot)
    ];
    if (!widget.board) {
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => QuickScreen(fighters: fighters)));
      return;
    }
    final ctrl = context.read<AppController>();
    Navigator.pop(context);
    ctrl.startMatch(
      [for (final f in fighters) (name: f.name, color: f.color)],
      bots: {for (var i = 0; i < fighters.length; i++) if (fighters[i].bot) i},
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    return Backdrop(
      child: Column(
        children: [
          Row(
            children: [
              BigButton('Назад',
                  color: Pal.danger, onTap: () => Navigator.pop(context)),
              const Expanded(child: Center(child: TitleText('Кто играет?', size: 30))),
              const SizedBox(width: 90),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: GestureDetector(
                        key: ValueKey('slot-$i'),
                        onTap: () => setState(() =>
                            _slots[i] = Slot.values[(_slots[i].index + 1) % 3]),
                        child: Board2D(
                          color: _slots[i] == Slot.off
                              ? Pal.line
                              : tint(Color(Pal.playerColors[i]), 0.75),
                          child: Column(
                            children: [
                              Expanded(
                                child: Opacity(
                                  opacity: _slots[i] == Slot.off ? 0.25 : 1,
                                  child: FittedBox(
                                    child: Stickman(
                                        color: Pal.playerColors[i], size: 100),
                                  ),
                                ),
                              ),
                              Text(Pal.playerNames[i]),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  switch (_slots[i]) {
                                    Slot.human => 'ЧЕЛОВЕК',
                                    Slot.bot => 'БОТ',
                                    Slot.off => 'НЕТ',
                                  },
                                  style: const TextStyle(fontSize: 22),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.board) ...[
                BigButton('Сундуков: ${ctrl.settings.chestsToWin}',
                    color: const Color(0xFF9B5DE5),
                    onTap: () => ctrl.updateSettings(
                        (s) => s.chestsToWin = s.chestsToWin % 3 + 1)),
                const SizedBox(width: 16),
              ],
              BigButton(_used.length < 2 ? 'Нужно 2 игрока' : 'Играть',
                  icon: Icons.play_arrow,
                  color: const Color(0xFF2DB85A),
                  onTap: _used.length < 2 ? null : _go),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
