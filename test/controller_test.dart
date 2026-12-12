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
  test('очки за места 20/15/10/5 и потеря жизни у последнего', () async {
    final c = await make();
    c.reassignWater('p3');
    c.endBoard();
    c.confirmGame(c.games.first.id);
    c.finishPlay();
    c.submitResults(['p2', 'p0', 'p3', 'p1']);
    final m = c.match!;
    expect(m.byId('p2').points, 20);
    expect(m.byId('p0').points, 15);
    expect(m.byId('p3').points, 10);
    expect(m.byId('p1').points, 5);
    expect(m.byId('p1').lives, 2);
    expect(m.byId('p2').lives, 3);
    expect(m.phase, Phase.summary);
    expect(c.cardTakers.map((p) => p.id), ['p2', 'p0']);
  });

  test('клетки очков не уводят в минус', () async {
    final c = await make();
    final p = c.match!.byId('p0');
    c.applyTile(p, TileType.minus2);
    expect(p.points, 0);
    c.applyTile(p, TileType.plus2);
    c.applyTile(p, TileType.plus1);
    c.applyTile(p, TileType.minus1);
    expect(p.points, 2);
  });

  test('клетка влияет только на выбранного игрока', () async {
    final c = await make();
    final a = c.match!.byId('p0');
    final b = c.match!.byId('p1');
    c.applyTile(b, TileType.plus2);
    expect(a.points, 0);
    expect(b.points, 2);
  });

  test('урон и ручная правка жизней, смерть возрождает', () async {
    final c = await make();
    final p = c.match!.byId('p0');
    c.applyTile(p, TileType.damage);
    expect(p.lives, 2);
    c.changeLives(p, 1);
    expect(p.lives, 3);
    c.changeLives(p, 1); // выше максимума нельзя
    expect(p.lives, 3);
    c.changeLives(p, -1);
    c.changeLives(p, -1);
    expect(p.lives, 1);
    c.changeLives(p, -1);
    expect(p.lives, c.settings.respawnLives);
    expect(p.deaths, 1);
  });

  test('сундук стоит 50 очков, списывается и ведёт к победе', () async {
    final c = await make(players: 2);
    expect(c.settings.chestCost, 50);
    c.settings.chestsToWin = 2;
    final p = c.match!.byId('p0');
    p.points = 49;
    expect(c.canOpenChest(p), false);
    c.applyTile(p, TileType.chest);
    expect(p.chests, 0);
    expect(p.points, 49);
    p.points = 120;
    c.applyTile(p, TileType.chest);
    expect(p.points, 70);
    expect(p.chests, 1);
    expect(c.match!.phase, Phase.board);
    c.applyTile(p, TileType.chest);
    expect(p.points, 20);
    expect(c.match!.phase, Phase.finished);
    expect(c.match!.winnerId, 'p0');
  });

  test('без выбора «воды» к колесу не перейти, отмена возвращает назад', () async {
    final c = await make(players: 3);
    c.endBoard();
    expect(c.match!.phase, Phase.board);
    c.reassignWater('p2');
    c.endBoard();
    expect(c.match!.phase, Phase.wheel);
    c.undo();
    expect(c.match!.phase, Phase.board);
  });

  test('новый раунд сбрасывает «воду» и возвращает на стол', () async {
    final c = await make();
    c.reassignWater('p1');
    c.endBoard();
    c.confirmGame(c.games.first.id);
    c.finishPlay();
    c.submitResults(['p0', 'p1', 'p2', 'p3']);
    c.nextRound();
    expect(c.match!.round, 2);
    expect(c.match!.phase, Phase.board);
    expect(c.match!.waterId, isNull);
  });

  test('колесо не повторяет прошлую игру', () async {
    final c = await make();
    c.match!.lastGameId = c.games.first.id;
    expect(c.wheelGames.any((g) => g.id == c.games.first.id), false);
  });

  test('кубик бросается по выбору: 1 или 2, значения 1..6', () async {
    final c = await make();
    for (var i = 0; i < 50; i++) {
      final one = c.rollDice(1);
      final two = c.rollDice(2);
      expect(one.length, 1);
      expect(two.length, 2);
      expect([...one, ...two].every((v) => v >= 1 && v <= 6), true);
    }
    expect(c.settings.showDice, true);
  });

  test('партия и настройки переживают сохранение', () async {
    final c = await make();
    c.applyTile(c.match!.byId('p0'), TileType.plus2);
    c.settings.showDice = false;
    c.updateSettings((s) => s.chestCost = 60);
    final restored = AppController(c.prefsForTest);
    expect(restored.match!.byId('p0').points, 2);
    expect(restored.settings.showDice, false);
    expect(restored.settings.chestCost, 60);
  });
}
