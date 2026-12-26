import 'package:flutter_test/flutter_test.dart';
import 'package:party_quest/models/board.dart';
import 'package:party_quest/models/games.dart';
import 'package:party_quest/models/models.dart';
import 'package:party_quest/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppController> make({int players = 3}) async {
  SharedPreferences.setMockInitialValues({});
  final c = AppController(await SharedPreferences.getInstance());
  c.startMatch([
    for (var i = 0; i < players; i++)
      (name: 'P${i + 1}', color: 0xFF000000 + i),
  ]);
  return c;
}

/// Доводит ход до конца: на развилках берёт первый путь.
void walk(AppController c) {
  while (c.match!.walking) {
    if (c.match!.offer) c.skipChest();
    c.stepTo(c.stepOptions.first);
  }
  if (c.match!.offer) c.skipChest();
}

/// Ставит фишку перед клеткой и делает один шаг на неё.
void land(AppController c, int node) {
  final m = c.match!;
  final from = Board.links[node].first;
  m.current
    ..position = from
    ..prev = -1;
  m
    ..dice = 1
    ..stepsLeft = 1
    ..moved = false;
  c.stepTo(node);
}

int nodeOf(Cell cell) => Board.nodes.firstWhere((n) => n.cell == cell).id;

void playRound(AppController c) {
  while (c.match!.phase == Phase.board) {
    c.rollMove();
    walk(c);
    c.endTurn();
  }
  c.revealGame();
  c.openResults();
}

void main() {
  test('ходят по очереди, кубик раз за ход, назад фишка не идёт', () async {
    final c = await make();
    for (var turn = 0; turn < 60 && c.match!.phase == Phase.board; turn++) {
      final p = c.match!.current;
      c.rollMove();
      final dice = c.match!.dice;
      c.rollMove();
      expect(c.match!.dice, dice);
      c.endTurn(); // пока не дошли, ход не передать
      expect(c.match!.current.id, p.id);
      var previous = p.prev;
      while (c.match!.walking) {
        expect(c.stepOptions, isNot(contains(previous)));
        previous = p.position;
        c.stepTo(c.stepOptions.last);
        if (c.match!.offer) c.skipChest();
      }
      // направление запоминается и на следующий ход
      if (p.prev != -1) {
        expect(Board.nexts(p.position, p.prev), isNot(contains(p.prev)));
      }
      c.endTurn();
    }
    expect(c.match!.phase, Phase.wheel);
  });

  test('игры не повторяются, пока не сыграны все', () async {
    final c = await make();
    final seen = <String>[];
    for (var i = 0; i < liveGames.length; i++) {
      playRound(c);
      seen.add(c.match!.gameId!);
      c.submitResults([for (final p in c.rankedPlayers) p.id]);
      c.nextRound();
    }
    expect(seen.toSet().length, liveGames.length);
  });

  test('награды: ключи, предметы лучшим, последний теряет жизнь', () async {
    final c = await make(players: 4);
    playRound(c);
    c.match!.gameId = 'roosters';
    for (final p in c.match!.players) {
      p
        ..points = 0
        ..lives = 3
        ..cards = [];
    }
    c.submitResults(['p0', 'p1', 'p2']); // не все места — не принимаем
    expect(c.match!.phase, Phase.results);
    c.submitResults(['p0', 'p1', 'p2', 'p3']);
    expect([for (final p in c.match!.players) p.points], [20, 15, 10, 5]);
    expect([for (final p in c.match!.players) p.cards.length], [1, 1, 0, 0]);
    expect(c.match!.byId('p3').lives, 2);
    c.undo();
    expect(c.match!.phase, Phase.results);
    expect(c.match!.byId('p0').points, 0);
  });

  test('ведущий: водит без места или занимает среднее', () async {
    final c = await make(players: 4);
    playRound(c);
    c.match!.gameId = 'fox';
    expect(c.hostOutside!.id, 'p3');
    expect(c.rankedPlayers.length, 3);
    c.match!.gameId = 'zombie';
    expect(c.rankedPlayers.length, 4);
    expect(c.fixedHostPlace, 2); // третье место из четырёх
    c.match!.gameId = 'roosters';
    c.submitResults([...c.match!.order]);
    c.nextRound();
    expect(c.match!.order.last, 'p0'); // ведущий меняется по кругу
  });

  test('клетки действуют сами: ключи, предмет, урон и щит', () async {
    final c = await make();
    final p = c.match!.current;
    land(c, nodeOf(Cell.plus2));
    expect(p.points, 2);
    land(c, nodeOf(Cell.card));
    expect(p.cards.length, 1);
    p.shield = true;
    land(c, nodeOf(Cell.damage));
    expect([p.lives, p.shield], [3, false]);
    p.lives = 1;
    land(c, nodeOf(Cell.damage));
    expect(p.deaths, 1);
    expect(p.cards, isEmpty);
    expect(Board.nodes[p.position].cell, Cell.checkpoint);
  });

  test('предметы только до броска кубика', () async {
    final c = await make();
    final m = c.match!;
    final a = m.current;
    final b = m.byId('p1');
    a.cards = [...CardType.values];
    b.position = 5;
    c.useCard(CardType.teleport, targetId: b.id);
    expect([a.position, b.position], [5, 0]);
    c.useCard(CardType.fighter); // без цели не играется
    expect(a.cards, contains(CardType.fighter));
    c.useCard(CardType.fighter, targetId: b.id);
    expect(b.lives, 2);
    expect(c.canUseCard(CardType.medkit), false);
    a.lives = 2;
    c.useCard(CardType.medkit);
    expect(a.lives, 3);
    c.useCard(CardType.dice);
    c.rollMove();
    expect(c.canUseCard(CardType.shield), false);
    expect(c.canUndo, false); // перебросить кубик отменой нельзя
    walk(c);
    c.endTurn();
    expect([c.match!.turn, c.match!.dice], [0, null]); // ходит ещё раз
  });

  test('клад: открывается мимоходом, переезжает подальше', () async {
    final c = await make();
    final m = c.match!;
    final p = m.current..points = 60;
    final no = m.chestNo;
    final node = Board.chestNode(no);
    p
      ..position = Board.links[node].first
      ..prev = -1;
    m
      ..dice = 3
      ..stepsLeft = 3;
    c.stepTo(node);
    expect(m.offer, true);
    expect(c.stepOptions, isEmpty); // ждём решения
    c.openChest();
    expect([c.match!.current.chests, c.match!.current.points], [1, 10]);
    expect(c.match!.chestNo, isNot(no));
    final next = Board.chestNode(c.match!.chestNo);
    for (final q in c.match!.players) {
      expect(Board.distance(q.position, next, prev: q.prev), greaterThan(0));
    }
    walk(c);
    expect(c.match!.moved, true);
  });

  test('партия доигрывается до победы и переживает сохранение', () async {
    final c = await make(players: 6);
    for (var i = 0; i < 4000 && c.match!.phase != Phase.finished; i++) {
      final m = c.match!;
      switch (m.phase) {
        case Phase.board:
          if (m.dice == null) {
            c.rollMove();
          } else if (m.offer) {
            c.openChest();
          } else if (m.walking) {
            // идём к кладу кратчайшей дорогой
            final goal = Board.chestNode(m.chestNo);
            final options = [...c.stepOptions]
              ..sort(
                (a, b) => Board.distance(
                  a,
                  goal,
                  prev: m.current.position,
                ).compareTo(Board.distance(b, goal, prev: m.current.position)),
              );
            c.stepTo(options.first);
          } else {
            c.endTurn();
          }
        case Phase.wheel:
          c.revealGame();
        case Phase.play:
          c.openResults();
        case Phase.results:
          c.submitResults([for (final p in c.rankedPlayers) p.id]..shuffle());
        case Phase.summary:
          c.nextRound();
        case Phase.finished:
          break;
      }
      if (i % 50 == 0) {
        final restored = AppController(c.prefsForTest).match!;
        expect(restored.toJson(), c.match!.toJson());
      }
    }
    expect(c.match!.phase, Phase.finished);
  });
}
