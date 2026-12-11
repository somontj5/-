import 'package:flutter_test/flutter_test.dart';
import 'package:party_quest/models/models.dart';
import 'package:party_quest/state/app_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppController> make({int players = 4}) async {
  SharedPreferences.setMockInitialValues({});
  final c = AppController(await SharedPreferences.getInstance());
  c.startMatch([
    for (var i = 0; i < players; i++) (name: 'P${i + 1}', color: 0xFF000000 + i),
  ]);
  c.beginFirstRound();
  return c;
}

void main() {
  test('очки за места 10/8/6/4 и потеря жизни у последнего', () async {
    final c = await make();
    c.endTurn();
    c.endTurn();
    c.endTurn();
    c.endTurn();
    c.confirmGame(c.games.first.id);
    c.finishPlay();
    c.submitResults(['p2', 'p0', 'p3', 'p1']);
    final m = c.match!;
    expect(m.byId('p2').points, 10);
    expect(m.byId('p0').points, 8);
    expect(m.byId('p3').points, 6);
    expect(m.byId('p1').points, 4);
    expect(m.byId('p1').lives, 2);
    expect(m.byId('p2').lives, 3);
    expect(m.rewards.length, 2);
    expect(m.byId('p2').items.length, 1);
    expect(m.byId('p3').items.length, 0);
  });

  test('клетки очков не уводят в минус', () async {
    final c = await make();
    final p = c.current;
    c.applyTile(TileType.minus2);
    expect(p.points, 0);
    c.applyTile(TileType.plus2);
    c.applyTile(TileType.plus1);
    c.applyTile(TileType.minus1);
    expect(p.points, 2);
  });

  test('урон: щит гасит, на нуле жизней игрок возрождается', () async {
    final c = await make();
    final p = c.current;
    p.items.add(ItemType.shield);
    c.useItem(p, ItemType.shield);
    c.applyTile(TileType.damage);
    expect(p.lives, 3);
    expect(p.hasShield, false);
    c.applyTile(TileType.damage);
    c.applyTile(TileType.damage);
    expect(p.lives, 1);
    p.items.add(ItemType.dice);
    c.applyTile(TileType.damage);
    expect(p.lives, c.settings.respawnLives);
    expect(p.deaths, 1);
    expect(p.items, isEmpty);
  });

  test('сундук открывается только при достаточных очках, победа', () async {
    final c = await make(players: 2);
    c.settings.chestsToWin = 1;
    final p = c.current;
    final cost = c.match!.chest!.cost;
    p.points = cost - 1;
    expect(c.canOpenChest, false);
    p.points = cost + 3;
    expect(c.canOpenChest, true);
    c.openChest();
    expect(p.points, 3);
    expect(c.match!.phase, Phase.finished);
    expect(c.match!.winnerId, p.id);
  });

  test('последний сходивший становится водой, отмена действия работает', () async {
    final c = await make(players: 3);
    final last = c.match!.order.last;
    c.endTurn();
    c.endTurn();
    c.endTurn();
    expect(c.match!.waterId, last);
    expect(c.match!.phase, Phase.wheel);
    c.undo();
    expect(c.match!.phase, Phase.board);
  });

  test('колесо не повторяет прошлую игру', () async {
    final c = await make();
    c.match!.lastGameId = c.games.first.id;
    expect(c.wheelGames.any((g) => g.id == c.games.first.id), false);
  });

  test('аптечка и истребитель', () async {
    final c = await make();
    final a = c.current;
    final b = c.match!.players.firstWhere((p) => p.id != a.id);
    a.items.addAll([ItemType.fighter, ItemType.medkit]);
    expect(c.itemBlockReason(a, ItemType.medkit), isNotNull);
    c.useItem(a, ItemType.fighter, target: b);
    expect(b.lives, 2);
    c.useItem(a, ItemType.medkit); // жизни полные — не сработает
    expect(a.items, contains(ItemType.medkit));
    a.lives = 1;
    c.useItem(a, ItemType.medkit);
    expect(a.lives, 2);
    expect(a.items, isEmpty);
  });
}
