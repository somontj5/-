import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/main.dart';
import 'package:chess_trainer/ui/board.dart';
import 'package:chess_trainer/ui/puzzle_screen.dart';

void main() {
  testWidgets('ошибка не заканчивает задачу: можно исправиться', (t) async {
    SharedPreferences.setMockInitialValues({});
    await puzzles.load(
        text: 'a|rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2|g1f3 b8c6|1000|fork');
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: PuzzleScreen()));
    await t.pump(const Duration(seconds: 1));
    final st = t.state(find.byType(PuzzleScreen)) as dynamic;

    Future<void> tapSq(String sq) async {
      final r = t.getRect(find.byType(BoardView));
      final cell = r.width / 8;
      // задача за чёрных — доска перевёрнута
      await t.tapAt(Offset(r.left + (7 - 'abcdefgh'.indexOf(sq[0]) + 0.5) * cell,
          r.top + (int.parse(sq[1]) - 1 + 0.5) * cell));
      await t.pump();
    }

    await tapSq('d7');
    await tapSq('d6');
    expect(st.done, isFalse);
    expect(st.message, contains('Неверно'));
    expect(st.idx, 1);
    await t.pump(const Duration(seconds: 1));

    await tapSq('b8');
    await tapSq('c6');
    await t.pump(const Duration(seconds: 1));
    expect(st.done, isTrue);
    expect(st.message, contains('не с первой'));
    expect(puzzles.failed.containsKey('a'), isTrue);
    expect(puzzles.failedTotal, 1);
  });
}
