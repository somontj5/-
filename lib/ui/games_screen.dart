import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_controller.dart';
import '../theme.dart';

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<AppController>();
    final games = ctrl.games;
    final active = games.where((g) => g.enabled).length;
    return Scaffold(
      appBar: AppBar(title: const Text('ИГРЫ НА КОЛЕСЕ')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Pal.accent,
        foregroundColor: Pal.paperLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Pal.ink, width: 2),
        ),
        onPressed: () => showGameEditor(context),
        icon: const Icon(Icons.add),
        label: const Text('НОВАЯ ИГРА',
            style: TextStyle(fontFamily: 'Oswald', letterSpacing: 1)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            Text(
              active < 2
                  ? 'На колесе должно быть минимум 2 игры, сейчас: $active.'
                  : 'На колесе: $active из ${games.length}. '
                      'Выключенные игры остаются в списке, но не выпадают.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: active < 2 ? Pal.accent : Pal.inkSoft),
            ),
            const SizedBox(height: 12),
            for (final g in games)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Panel(
                  padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
                  onTap: () => showGameEditor(context, game: g),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Heading(g.name, size: 18),
                            if (g.waterRole.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text('Роль «воды»: ${g.waterRole}',
                                    style: const TextStyle(
                                        color: Pal.accent, fontSize: 13)),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              g.rules.isEmpty ? 'Правила не заполнены.' : g.rules,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Pal.inkSoft, fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: g.enabled,
                        onChanged: (v) {
                          g.enabled = v;
                          ctrl.updateGame(g);
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showGameEditor(BuildContext context, {MiniGame? game}) async {
  final ctrl = context.read<AppController>();
  final name = TextEditingController(text: game?.name ?? '');
  final role = TextEditingController(text: game?.waterRole ?? '');
  final rules = TextEditingController(text: game?.rules ?? '');
  String? error;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(game == null ? 'НОВАЯ ИГРА' : 'РЕДАКТИРОВАТЬ'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                maxLength: 30,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                    labelText: 'Название', errorText: error, counterText: ''),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: role,
                maxLength: 20,
                decoration: const InputDecoration(
                  labelText: 'Роль «воды» (если есть)',
                  hintText: 'Волк, Искатель, Убийца…',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: rules,
                minLines: 4,
                maxLines: 8,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Правила и как определить места',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (game != null)
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Pal.accent),
              onPressed: () async {
                final ok = await confirm(ctx, 'Удалить «${game.name}»?',
                    'Игру нельзя будет вернуть.');
                if (ok && ctx.mounted) {
                  ctrl.deleteGame(game.id);
                  Navigator.pop(ctx);
                }
              },
              child: const Text('УДАЛИТЬ'),
            ),
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('ОТМЕНА')),
          FilledButton(
            onPressed: () {
              final n = name.text.trim();
              if (n.isEmpty) {
                setS(() => error = 'Введите название');
                return;
              }
              final clash = ctrl.games.any((g) =>
                  g.id != game?.id && g.name.toLowerCase() == n.toLowerCase());
              if (clash) {
                setS(() => error = 'Такая игра уже есть');
                return;
              }
              if (game == null) {
                ctrl.addGame(MiniGame(
                  id: ctrl.newGameId(),
                  name: n,
                  waterRole: role.text.trim(),
                  rules: rules.text.trim(),
                ));
              } else {
                game
                  ..name = n
                  ..waterRole = role.text.trim()
                  ..rules = rules.text.trim();
                ctrl.updateGame(game);
              }
              Navigator.pop(ctx);
            },
            child: const Text('СОХРАНИТЬ'),
          ),
        ],
      ),
    ),
  );
  name.dispose();
  role.dispose();
  rules.dispose();
}

Future<bool> confirm(BuildContext context, String title, String text,
    {String ok = 'ДА'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title.toUpperCase()),
      content: Text(text),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ОТМЕНА')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}
