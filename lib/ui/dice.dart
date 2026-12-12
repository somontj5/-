import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../theme.dart';

/// Кубики в приложении. Нужны тем, у кого нет настоящих: в настройках
/// их можно выключить совсем или выбрать 1 или 2 кубика.
class DiceBox extends StatefulWidget {
  const DiceBox({super.key});

  @override
  State<DiceBox> createState() => _DiceBoxState();
}

class _DiceBoxState extends State<DiceBox> {
  List<int> _values = [];

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final count = ctrl.settings.diceCount;
    final values = _values.length == count ? _values : <int>[];
    return Panel(
      child: Row(
        children: [
          if (values.isEmpty)
            const Expanded(
              child: Text('Кубик в приложении', style: TextStyle(fontSize: 16)),
            )
          else
            Expanded(
              child: Wrap(
                spacing: 10,
                children: [
                  for (final v in values) DiceFace(value: v),
                  if (values.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: Text('= ${values.fold<int>(0, (a, b) => a + b)}',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
            onPressed: () => setState(() => _values = ctrl.rollDice(count)),
            child: Text(values.isEmpty ? 'Бросить' : 'Ещё раз'),
          ),
        ],
      ),
    );
  }
}

/// Грань кубика, нарисованная точками.
class DiceFace extends StatelessWidget {
  const DiceFace({super.key, required this.value, this.size = 52});
  final int value;
  final double size;

  static const _dots = <int, List<Offset>>{
    1: [Offset(.5, .5)],
    2: [Offset(.27, .27), Offset(.73, .73)],
    3: [Offset(.27, .27), Offset(.5, .5), Offset(.73, .73)],
    4: [Offset(.27, .27), Offset(.73, .27), Offset(.27, .73), Offset(.73, .73)],
    5: [
      Offset(.27, .27),
      Offset(.73, .27),
      Offset(.5, .5),
      Offset(.27, .73),
      Offset(.73, .73)
    ],
    6: [
      Offset(.27, .25),
      Offset(.73, .25),
      Offset(.27, .5),
      Offset(.73, .5),
      Offset(.27, .75),
      Offset(.73, .75)
    ],
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Pal.paper,
        borderRadius: BorderRadius.circular(size * 0.2),
        border: Border.all(color: Pal.ink, width: 1.5),
      ),
      child: Stack(
        children: [
          for (final o in _dots[value.clamp(1, 6)]!)
            Positioned(
              left: o.dx * size - size * 0.07,
              top: o.dy * size - size * 0.07,
              child: Container(
                width: size * 0.14,
                height: size * 0.14,
                decoration: const BoxDecoration(
                    color: Pal.ink, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}
