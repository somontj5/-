import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/data/lines.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/logic/uci.dart';
import 'package:chess_trainer/ui/board.dart';
import 'package:chess_trainer/ui/friend_screen.dart';
import 'package:chess_trainer/ui/mark_style.dart';

/// Заглушка движка: любая позиция равна, лучший ход — первый легальный.
Future<List<EngLine>> fakeSearch(String fen) async {
  await Future<void>.delayed(const Duration(milliseconds: 200));
  final m = ch.Chess.fromFEN(fen).generate_moves().first;
  final u = '${m.fromAlgebraic}${m.toAlgebraic}';
  return [EngLine(0, u, u)];
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GameAnalyzer.debugSearch = fakeSearch;
  });
  tearDown(() => GameAnalyzer.debugSearch = null);

  testWidgets('значок своего хода появляется сразу и не пропадает после ответа',
      (t) async {
    await OpeningBook.load('');
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(
        home: FriendGameScreen(mine: Side.white, analysisOn: true)));
    await t.pump(const Duration(seconds: 1));

    Future<void> tapSq(String sq) async {
      final r = t.getRect(find.byType(BoardView));
      final cell = r.width / 8;
      await t.tapAt(Offset(r.left + ('abcdefgh'.indexOf(sq[0]) + 0.5) * cell,
          r.top + (8 - int.parse(sq[1]) + 0.5) * cell));
      await t.pump();
    }

    Finder onBoard() => find.descendant(
        of: find.byType(BoardView), matching: find.byType(MarkBadge));

    await tapSq('e2');
    await tapSq('e4');
    // никаких нажатий: значок должен нарисоваться сам
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(onBoard(), findsOneWidget);

    await tapSq('e7');
    await tapSq('e5');
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(onBoard(), findsNWidgets(2));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}
