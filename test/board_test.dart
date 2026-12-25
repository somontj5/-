import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_quest/main.dart';
import 'package:party_quest/models/board.dart';
import 'package:party_quest/models/models.dart';
import 'package:party_quest/state/app_controller.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppController> make({int players = 3}) async {
  SharedPreferences.setMockInitialValues({});
  final c = AppController(await SharedPreferences.getInstance());
  c.startMatch([
    for (var i = 0; i < players; i++) (name: 'P${i + 1}', color: 0xFF000000 + i),
  ], digital: true);
  c.beginFirstRound();
  return c;
}

int nodeOf(Cell cell) => Board.nodes.firstWhere((n) => n.cell == cell).id;

/// Ставит игрока рядом с клеткой и делает ход на неё.
void land(AppController c, int node) {
  final m = c.match!;
  m.current.position = Board.links[node].first;
  m.dice = [1];
  m.moved = false;
  c.moveTo(node);
}

void main() {
  test('поле связное, без тупиков, шесть точек сундука', () {
    expect(Board.links.every((l) => l.length >= 2), true);
    final seen = {0};
    final queue = [0];
    while (queue.isNotEmpty) {
      for (final n in Board.links[queue.removeLast()]) {
        if (seen.add(n)) queue.add(n);
      }
    }
    expect(seen.length, Board.nodes.length);
    expect([for (final n in Board.nodes) if (n.chestNo != null) n.chestNo!]..sort(),
        [1, 2, 3, 4, 5, 6]);
  });

  test('ход ровно на выпавшее число, без разворота', () {
    expect(Board.reachable(Board.start, 1), Board.links[Board.start].toSet());
    expect(Board.reachable(Board.start, 2).contains(Board.start), false);
    expect(Board.reachable(Board.start, 3, stopAt: 1).contains(1), true);
  });

  test('последний ходивший становится «водой», кубик раз за ход', () async {
    final c = await make();
    for (var i = 0; i < 3; i++) {
      expect(c.match!.turn, i);
      c.rollMove();
      final dice = c.match!.dice;
      c.rollMove();
      expect(c.match!.dice, dice);
      c.endTurn(); // не сходив, ход не передать
      expect(c.match!.turn, i);
      c.moveTo(c.moveTargets.first);
      c.endTurn();
    }
    expect(c.match!.phase, Phase.wheel);
    expect(c.match!.waterId, c.match!.order.last);
  });

  test('клетки действуют сами: очки, карточка, урон и щит', () async {
    final c = await make();
    final p = c.match!.current;
    land(c, nodeOf(Cell.plus2));
    expect(p.points, 2);
    land(c, nodeOf(Cell.card));
    expect(p.cards.length, 1);
    p.shield = true;
    land(c, nodeOf(Cell.damage));
    expect(p.lives, 3);
    expect(p.shield, false);
    p.lives = 1;
    land(c, nodeOf(Cell.damage));
    expect(p.deaths, 1);
    expect(p.cards, isEmpty);
    expect(Board.nodes[p.position].cell, Cell.checkpoint);
  });

  test('карточки: телепорт, истребитель, аптечка, кубик', () async {
    final c = await make();
    final m = c.match!;
    final a = m.current;
    final b = m.byId(m.order[1]);
    a.cards = [...CardType.values];
    b.position = 5;
    c.useCard(CardType.teleport, targetId: b.id);
    expect([a.position, b.position], [5, 0]);
    c.useCard(CardType.fighter); // без цели не играется
    expect(a.cards.contains(CardType.fighter), true);
    c.useCard(CardType.fighter, targetId: b.id);
    expect(b.lives, 2);
    expect(c.canUseCard(CardType.medkit), false);
    a.lives = 2;
    c.useCard(CardType.medkit);
    expect(a.lives, 3);
    c.useCard(CardType.dice);
    c.rollMove();
    c.moveTo(c.moveTargets.first);
    c.endTurn();
    expect(c.match!.turn, 0);
    expect(c.match!.dice, isNull);
  });

  test('сундук открывается только на активной точке и переезжает', () async {
    final c = await make();
    final m = c.match!;
    final p = m.current..points = 60;
    final no = m.chestNo;
    expect(c.canOpenBoardChest, false);
    land(c, Board.chestNode(no));
    c.openBoardChest();
    expect(p.chests, 1);
    expect(p.points, 10);
    expect(c.match!.chestNo, isNot(no));
  });

  test('призёры получают карточки, поле переживает сохранение', () async {
    final c = await make(players: 4);
    c.submitResults([...c.match!.order]);
    expect(c.match!.players.where((p) => p.cards.length == 1).length, 2);
    c.nextRound();
    c.rollMove();
    final restored = AppController(c.prefsForTest).match!;
    expect(restored.digital, true);
    expect(restored.dice, c.match!.dice);
    expect(restored.chestNo, c.match!.chestNo);
  });

  testWidgets('партия на узком телефоне без переполнений', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // пульсация подсветки бесконечна, pumpAndSettle её не дождётся
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final c = await make(players: 6);
    for (final p in c.match!.players) {
      p.cards = [...CardType.values];
    }
    await t.pumpWidget(
        ChangeNotifierProvider.value(value: c, child: const HelperApp()));
    await t.tap(find.text('Бросить кубик'));
    await t.pumpAndSettle();
    final target = find.byKey(ValueKey('cell-${c.moveTargets.first}'));
    await t.ensureVisible(target);
    await t.tap(target);
    await t.pumpAndSettle();
    expect(c.match!.moved, true);
    expect(t.takeException(), isNull);
  });

  test('путь фишки: по соседним клеткам, ровно в число шагов', () {
    for (final to in Board.reachable(Board.start, 5)) {
      final path = Board.path(Board.start, to, 5)!;
      expect(path.length, 6);
      expect(path.last, to);
      for (var i = 1; i < path.length; i++) {
        expect(Board.links[path[i - 1]], contains(path[i]));
      }
    }
  });

  testWidgets('с анимациями: ход, колесо и победа без ошибок', (t) async {
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = await make();
    await t.pumpWidget(
        ChangeNotifierProvider.value(value: c, child: const HelperApp()));
    Future<void> run() async {
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 250));
      }
    }

    await t.tap(find.text('Бросить кубик'));
    await run();
    c.moveTo(c.moveTargets.first);
    await run();
    // подсветка остановилась, когда ходить некуда
    expect(t.binding.hasScheduledFrame, false);

    c.match!.phase = Phase.wheel;
    c.match!.waterId = c.match!.order.last;
    c.updateSettings((_) {});
    await run();
    await t.ensureVisible(find.text('Крутить колесо'));
    await t.pump();
    await t.tap(find.text('Крутить колесо'));
    await run();
    expect(find.text('Играем'), findsOneWidget);

    c.finishMatchNow();
    await run();
    expect(find.text('Победитель'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
