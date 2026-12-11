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

    return Scaffold(
      appBar: AppBar(title: const Text('НАСТРОЙКИ')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Section('Победа и сундуки', [
              _Stepper(
                label: 'Сундуков для победы',
                value: s.chestsToWin,
                min: 1,
                max: 10,
                onChanged: (v) => ctrl.updateSettings((s) => s.chestsToWin = v),
              ),
              _Stepper(
                label: 'Цена сундука: от',
                value: s.chestMin,
                min: 1,
                max: 60,
                onChanged: (v) => ctrl.updateSettings((s) {
                  s.chestMin = v;
                  if (s.chestMax < v) s.chestMax = v;
                }),
              ),
              _Stepper(
                label: 'Цена сундука: до',
                value: s.chestMax,
                min: 1,
                max: 80,
                onChanged: (v) => ctrl.updateSettings((s) {
                  s.chestMax = v;
                  if (s.chestMin > v) s.chestMin = v;
                }),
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Предметы сгорают при смерти'),
                value: s.loseItemsOnDeath,
                onChanged: (v) =>
                    ctrl.updateSettings((s) => s.loseItemsOnDeath = v),
              ),
            ]),
            _Section('Очки за места', [
              for (var i = 0; i < 6; i++)
                _Stepper(
                  label: '${i + 1} место',
                  value: s.pointsForPlace(i),
                  min: 0,
                  max: 30,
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
                  'Стандарт: 10 / 8 / 6 / 4. Лишние места получают значение '
                  'последнего.',
                  style: TextStyle(color: Pal.inkSoft, fontSize: 13),
                ),
              ),
            ]),
            _Section('Раунды', [
              _Stepper(
                label: 'Предметы лучшим местам',
                value: s.itemWinners,
                min: 0,
                max: 4,
                onChanged: (v) => ctrl.updateSettings((s) => s.itemWinners = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Не повторять игру два раза подряд'),
                value: s.noRepeat,
                onChanged: (v) => ctrl.updateSettings((s) => s.noRepeat = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Порядок хода по итогам игры'),
                subtitle: const Text(
                    'Иначе порядок каждый раунд случайный.',
                    style: TextStyle(fontSize: 13)),
                value: s.orderByResults,
                onChanged: (v) =>
                    ctrl.updateSettings((s) => s.orderByResults = v),
              ),
            ]),
            const SizedBox(height: 4),
            OutlinedButton(
              onPressed: () async {
                final ok = await confirm(
                    context,
                    'Сбросить настройки?',
                    'Правила вернутся к стандартным. Список игр не изменится.',
                    ok: 'СБРОСИТЬ');
                if (ok) {
                  ctrl.updateSettings((s) {
                    final d = Settings();
                    s.maxLives = d.maxLives;
                    s.respawnLives = d.respawnLives;
                    s.chestsToWin = d.chestsToWin;
                    s.chestMin = d.chestMin;
                    s.chestMax = d.chestMax;
                    s.placePoints = d.placePoints;
                    s.itemWinners = d.itemWinners;
                    s.noRepeat = d.noRepeat;
                    s.loseItemsOnDeath = d.loseItemsOnDeath;
                    s.orderByResults = d.orderByResults;
                  });
                }
              },
              child: const Text('СБРОСИТЬ К СТАНДАРТУ'),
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
          Heading(title, size: 17, color: Pal.accent),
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
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove, size: 18),
          ),
          SizedBox(
            width: 40,
            child: Center(
              child: Text('$value',
                  style: const TextStyle(fontFamily: 'Oswald', fontSize: 22)),
            ),
          ),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add, size: 18),
          ),
        ],
      ),
    );
  }
}
