import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../theme.dart';
import 'fx.dart';

/// Кубики в приложении. Нужны тем, у кого нет настоящих: в настройках
/// их можно выключить совсем или выбрать 1 или 2 кубика.
class DiceBox extends StatefulWidget {
  const DiceBox({super.key});

  @override
  State<DiceBox> createState() => _DiceBoxState();
}

class _DiceBoxState extends State<DiceBox> {
  List<int> _values = [];
  int _roll = 0;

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
                  for (var i = 0; i < values.length; i++)
                    RollingDice(
                        key: ValueKey('$_roll-$i'), value: values[i]),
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
            onPressed: () => setState(() {
              _values = ctrl.rollDice(count);
              _roll++;
            }),
            child: Text(values.isEmpty ? 'Бросить' : 'Ещё раз'),
          ),
        ],
      ),
    );
  }
}

/// Кубик катится: крутится, меняя грани, и останавливается на [value].
class RollingDice extends StatelessWidget {
  const RollingDice({super.key, required this.value, this.size = 52});
  final int value;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: noMotion(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, t, __) => Transform.rotate(
          angle: (1 - t) * 4 * pi,
          child: DiceFace(
            value: t > 0.85 ? value : 1 + ((t * 17).floor() + value) % 6,
            size: size,
          ),
        ),
      );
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.22),
        boxShadow: const [
          BoxShadow(color: Color(0xFF9C90C9), offset: Offset(0, 3)),
        ],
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
                    color: Pal.dark, shape: BoxShape.circle),
              ),
            ),
        ],
      ),
    );
  }
}
