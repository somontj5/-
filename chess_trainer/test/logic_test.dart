import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/data/lines.dart';
import 'package:chess_trainer/logic/engine.dart';
import 'package:chess_trainer/logic/progress.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('ошибка и подсказка обнуляют серию, 3 чистых = выучено', () async {
    final p = Progress();
    await p.load();
    p.recordClean('t_fool');
    p.recordClean('t_fool');
    expect(p.streakOf('t_fool'), 2);
    p.recordFail('t_fool');
    expect(p.streakOf('t_fool'), 0);
    p.recordClean('t_fool');
    p.recordHint('t_fool');
    expect(p.streakOf('t_fool'), 0);
    for (var i = 0; i < Progress.goal; i++) {
      p.recordClean('t_fool');
    }
    expect(p.isLearned('t_fool'), isTrue);
  });

  test('бот ведёт в выученную ловушку и растёт разнообразие', () async {
    final p = Progress();
    await p.load();
    for (var i = 0; i < 3; i++) {
      p.recordClean('t_scholar');
    }
    final bot = BotBrain(p, Side.white);
    expect(bot.pool.map((l) => l.id), ['t_scholar']);
    // Бот чёрными отвечает ходами ловушки
    final g = ch.Chess();
    final hist = <String>[];
    for (var i = 0; i < 6; i++) {
      final m = i.isEven
          ? moveFromSan(g, parsePgn('1.e4 e5 2.Bc4 Nc6 3.Qh5 Nf6')[i])!
          : bot.choose(g, hist).move;
      hist.add(normSan(g.move_to_san(m)));
      g.make_move(m);
    }
    expect(hist, ['e4', 'e5', 'Bc4', 'Nc6', 'Qh5', 'Nf6']);
    // выучили больше — пул шире
    for (var i = 0; i < 3; i++) {
      p.recordClean('t_legal');
      p.recordClean('o_w_ruy');
    }
    expect(bot.pool.length, 3);
    // вне книги бот играет легальный ход
    final g2 = ch.Chess();
    g2.move('h4');
    final c = bot.choose(g2, ['h4']);
    expect(c.line, isNull);
    expect(g2.generate_moves().any((m) => m.from == c.move.from && m.to == c.move.to), isTrue);
  });
}
