import 'package:flutter_test/flutter_test.dart';
import 'package:party_quest/models/models.dart';
import 'package:party_quest/state/app_controller.dart';

import 'board_test.dart' show make;

void main() {
  test('очки за места, последний теряет жизнь, отмена возвращает', () async {
    final c = await make(players: 4);
    c.submitResults(['p0', 'p1', 'p2', 'p3']);
    expect([for (final p in c.match!.players) p.points], [20, 15, 10, 5]);
    expect(c.match!.byId('p3').lives, 2);
    c.undo();
    expect(c.match!.byId('p0').points, 0);
  });

  test('новый раунд возвращает на поле, рулетка не повторяет игру', () async {
    final c = await make();
    final id = c.wheelGames.first.id;
    c.confirmGame(id);
    c.submitResults(['p0', 'p1', 'p2']);
    c.nextRound();
    expect(c.match!.round, 2);
    expect(c.match!.phase, Phase.board);
    expect(c.wheelGames.any((g) => g.id == id), false);
  });

  test('настройки переживают сохранение', () async {
    final c = await make();
    c.updateSettings((s) => s.chestsToWin = 2);
    expect(AppController(c.prefsForTest).settings.chestsToWin, 2);
  });
}
