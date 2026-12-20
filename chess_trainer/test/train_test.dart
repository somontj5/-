import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/data/lines.dart';
import 'package:chess_trainer/logic/engine.dart';
import 'package:chess_trainer/main.dart';
import 'package:chess_trainer/ui/line_screen.dart';
import 'package:chess_trainer/ui/board.dart';

void main() {
  testWidgets('ошибка не сбрасывает, подсказка — один ход, чистый проход считается', (t) async {
    SharedPreferences.setMockInitialValues({});
    await progress.load();
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final line = allLines.firstWhere((l) => l.id == 't_blackburne');
    await t.pumpWidget(MaterialApp(home: TrainScreen(line: line)));
    await t.pump(const Duration(seconds: 1));
    final st = t.state(find.byType(TrainScreen)) as dynamic;
    expect(st.ply, 1);

    Future<void> tapSq(String sq) async {
      final file = 'abcdefgh'.indexOf(sq[0]);
      final rank = int.parse(sq[1]) - 1;
      final r = t.getRect(find.byType(BoardView));
      final cell = r.width / 8;
      await t.tapAt(Offset(r.left + (7 - file + 0.5) * cell, r.top + (rank + 0.5) * cell));
      await t.pump();
    }

    Future<void> playRest() async {
      while (!st.finished && st.canMove) {
        final m = moveFromSan(st.game, (st.path as List<String>)[st.ply as int])!;
        await tapSq(m.fromAlgebraic);
        await tapSq(m.toAlgebraic);
        await t.pump(const Duration(seconds: 1));
      }
    }

    // неверный ход: линия не сбрасывается, можно повторить
    await tapSq('d7');
    await tapSq('d5');
    expect(st.mistakes, 1);
    expect(st.ply, 1);
    expect(st.message, contains('Неверно'));
    await t.pump(const Duration(seconds: 3));
    expect(st.ply, 1);

    // подсказка: одна стрелка, линия не перезапускается
    await t.tap(find.text('Подсказка'));
    await t.pump();
    expect(st.arrow, isNotNull);
    expect(st.hints, 1);
    expect(st.ply, 1);
    await playRest();
    expect(st.finished, isTrue);
    expect(progress.streakOf('t_blackburne'), 0); // проход с ошибкой/подсказкой не засчитан

    // автоматически идёт новый круг
    await t.pump(const Duration(seconds: 5));
    expect(st.finished, isFalse);
    await t.pump(const Duration(seconds: 1));
    await playRest();
    expect(st.finished, isTrue);
    expect(progress.streakOf('t_blackburne'), 1);
    await t.pump(const Duration(seconds: 5));
  });
}
