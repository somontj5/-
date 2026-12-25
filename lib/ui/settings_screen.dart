import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';
import 'games_screen.dart' show confirm;

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final s = ctrl.settings;
    final inMatch = ctrl.match != null;

    return GameScaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Section('Кубики', [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Кубик в приложении'),
                subtitle: const Text(
                    'Для игры за столом. С полем в игре кубик есть всегда.',
                    style: TextStyle(fontSize: 13)),
                value: s.showDice,
                onChanged: (v) => ctrl.updateSettings((s) => s.showDice = v),
              ),
                _Stepper(
                  label: 'Сколько кубиков',
                  value: s.diceCount,
                  min: 1,
                  max: 2,
                  onChanged: (v) => ctrl.updateSettings((s) => s.diceCount = v),
                ),
            ]),
            _Section('Победа и сундуки', [
              _Stepper(
                label: 'Сундуков для победы',
                value: s.chestsToWin,
                min: 1,
                max: 10,
                onChanged: (v) => ctrl.updateSettings((s) => s.chestsToWin = v),
              ),
              _Stepper(
                label: 'Цена сундука (очков)',
                value: s.chestCost,
                min: 5,
                max: 200,
                step: 5,
                onChanged: (v) => ctrl.updateSettings((s) => s.chestCost = v),
              ),
            ]),
            _Section('Жизни', [
              _Stepper(
                label: 'Максимум жизней',
                value: s.maxLives,
                min: 1,
                max: 6,
                onChanged: (v) => ctrl.updateSettings((s) {
                  s.maxLives = v;
                  if (s.respawnLives > v) s.respawnLives = v;
                }),
              ),
              _Stepper(
                label: 'Жизней после возрождения',
                value: s.respawnLives,
                min: 1,
                max: s.maxLives,
                onChanged: (v) => ctrl.updateSettings((s) => s.respawnLives = v),
              ),
            ]),
            _Section('Очки за места', [
              for (var i = 0; i < 6; i++)
                _Stepper(
                  label: '${i + 1} место',
                  value: s.pointsForPlace(i),
                  min: 0,
                  max: 100,
                  step: 5,
                  onChanged: (v) => ctrl.updateSettings((s) {
                    final list = [...s.placePoints];
                    while (list.length <= i) {
                      list.add(0);
                    }
                    list[i] = v;
                    s.placePoints = list;
                  }),
                ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Стандарт: 20 / 15 / 10 / 5. Лишние места получают значение '
                  'последнего.',
                  style: TextStyle(color: Pal.inkSoft, fontSize: 13),
                ),
              ),
            ]),
            _Section('Раунды', [
              _Stepper(
                label: 'Карточки лучшим местам',
                value: s.cardWinners,
                min: 0,
                max: 4,
                onChanged: (v) => ctrl.updateSettings((s) => s.cardWinners = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Не повторять игру два раза подряд'),
                value: s.noRepeat,
                onChanged: (v) => ctrl.updateSettings((s) => s.noRepeat = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Можно остановиться на сундуке раньше'),
                subtitle: const Text('Не тратя все шаги кубика. Поле в игре.',
                    style: TextStyle(fontSize: 13)),
                value: s.stopAtChest,
                onChanged: (v) => ctrl.updateSettings((s) => s.stopAtChest = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Карточки сгорают при смерти'),
                value: s.loseCardsOnDeath,
                onChanged: (v) =>
                    ctrl.updateSettings((s) => s.loseCardsOnDeath = v),
              ),
            ]),
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: () async {
                final ok = await confirm(
                    context,
                    'Сбросить настройки?',
                    'Правила вернутся к стандартным. Список игр не изменится.',
                    ok: 'Сбросить');
                if (ok) {
                  ctrl.updateSettings((s) {
                    final d = Settings();
                    s.maxLives = d.maxLives;
                    s.respawnLives = d.respawnLives;
                    s.chestsToWin = d.chestsToWin;
                    s.chestCost = d.chestCost;
                    s.placePoints = d.placePoints;
                    s.cardWinners = d.cardWinners;
                    s.noRepeat = d.noRepeat;
                    s.showDice = d.showDice;
                    s.diceCount = d.diceCount;
                    s.stopAtChest = d.stopAtChest;
                    s.loseCardsOnDeath = d.loseCardsOnDeath;
                  });
                }
              },
              child: const Text('Сбросить к стандарту'),
            ),
            if (inMatch)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Изменения применяются сразу, в том числе к идущей партии.',
                  style: TextStyle(color: Pal.inkSoft, fontSize: 13),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Heading(title, size: 17),
          const SizedBox(height: 6),
          Panel(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final int step;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: value > min ? () => onChanged((value - step).clamp(min, max)) : null,
            icon: const Icon(Icons.remove, size: 18),
          ),
          SizedBox(
            width: 48,
            child: Center(
              child: Text('$value',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700)),
            ),
          ),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: value < max ? () => onChanged((value + step).clamp(min, max)) : null,
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}
