import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/data/lines.dart';
import 'package:chess_trainer/main.dart';
import 'package:chess_trainer/ui/line_screen.dart';
import 'package:chess_trainer/ui/board.dart';

void main() {
  testWidgets('тренировка: ошибка сбрасывает, верный проход даёт серию', (t) async {
    SharedPreferences.setMockInitialValues({});
    await progress.load();
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final line = allLines.firstWhere((l) => l.id == 't_fool'); // чёрные: 1.f3 e5 2.g4 Qh4#
    await t.pumpWidget(MaterialApp(home: TrainScreen(line: line)));
    await t.pump(const Duration(seconds: 1));
    final st = t.state(find.byType(TrainScreen)) as dynamic;
    expect(st.ply, 1); // бот сыграл 1.f3

    // чёрные снизу: неверный ход d7-d5 -> ошибка
    Future<void> tapSq(String sq) async {
      final file = 'abcdefgh'.indexOf(sq[0]);
      final rank = int.parse(sq[1]) - 1;
      final board = find.byType(BoardView);
      final r = t.getRect(board);
      final cell = r.width / 8;
      // flipped: колонка = 7-file, строка = rank
      await t.tapAt(Offset(r.left + (7 - file + 0.5) * cell, r.top + (rank + 0.5) * cell));
      await t.pump();
    }

    await tapSq('d7');
    await tapSq('d5');
    expect(progress.of('t_fool').fails, 1);
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(st.ply, 1); // заново, снова после 1.f3

    await tapSq('e7');
    await tapSq('e5');
    await t.pump(const Duration(seconds: 1));
    expect(st.ply, 3);
    await tapSq('d8');
    await tapSq('h4');
    await t.pump(const Duration(seconds: 1));
    expect(st.finished, isTrue);
    expect(progress.streakOf('t_fool'), 1);
  });
}
