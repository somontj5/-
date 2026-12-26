import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../theme.dart';
import 'backdrop.dart';

/// Кто играет (2-6 человек), имена и пара настроек.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _on = [true, true, true, true, false, false];
  final _names = List.of(Pal.playerNames);

  List<int> get _used => [
    for (var i = 0; i < 6; i++)
      if (_on[i]) i,
  ];

  Future<void> _rename(int i) async {
    var value = _names[i];
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('Имя игрока'),
        content: TextFormField(
          initialValue: value,
          autofocus: true,
          maxLength: 12,
          onChanged: (v) => value = v,
          onFieldSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [BigButton('Готово', onTap: () => Navigator.pop(ctx, value))],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      setState(() => _names[i] = name.trim());
    }
  }

  void _start() {
    final ctrl = context.read<AppController>();
    Navigator.pop(context);
    ctrl.startMatch([
      for (final i in _used) (name: _names[i], color: Pal.playerColors[i]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final s = ctrl.settings;
    return Backdrop(
      dim: 0.6,
      child: Column(
        children: [
          Row(
            children: [
              BigButton(
                'Назад',
                color: Pal.danger,
                onTap: () => Navigator.pop(context),
              ),
              const Expanded(
                child: Center(
                  child: FittedBox(child: TitleText('Кто играет?', size: 30)),
                ),
              ),
              const SizedBox(width: 90),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 6; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        key: ValueKey('slot-$i'),
                        onTap: () => setState(() => _on[i] = !_on[i]),
                        child: Board2D(
                          padding: const EdgeInsets.all(5),
                          color: _on[i]
                              ? tint(Color(Pal.playerColors[i]), 0.75)
                              : Pal.line,
                          child: Column(
                            children: [
                              Expanded(
                                child: Opacity(
                                  opacity: _on[i] ? 1 : 0.25,
                                  child: FittedBox(
                                    child: Stickman(
                                      color: Pal.playerColors[i],
                                      size: 100,
                                    ),
                                  ),
                                ),
                              ),
                              GestureDetector(
                                key: ValueKey('name-$i'),
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _rename(i),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Row(
                                      children: [
                                        Text(_names[i]),
                                        const Icon(Icons.edit, size: 14),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  _on[i] ? 'ИГРАЕТ' : 'НЕТ',
                                  style: const TextStyle(fontSize: 18),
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
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                BigButton(
                  'Кладов до победы: ${s.chestsToWin}',
                  size: 15,
                  color: const Color(0xFF9B5DE5),
                  onTap: () => ctrl.updateSettings(
                    (s) => s.chestsToWin = s.chestsToWin % 3 + 1,
                  ),
                ),
                const SizedBox(width: 12),
                BigButton(
                  'Предметы за места: 1-${s.cardWinners}',
                  size: 15,
                  color: const Color(0xFF2F7DF6),
                  onTap: () => ctrl.updateSettings(
                    (s) => s.cardWinners = s.cardWinners % 3 + 1,
                  ),
                ),
                const SizedBox(width: 12),
                BigButton(
                  _used.length < 2 ? 'Нужно 2 игрока' : 'Играть',
                  icon: Icons.play_arrow,
                  color: const Color(0xFF2DB85A),
                  onTap: _used.length < 2 ? null : _start,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
