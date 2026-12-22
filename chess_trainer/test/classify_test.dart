import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_trainer/logic/analysis.dart';

Mark run(String uci, int bestCp, int afterOppCp, String best,
    {bool book = false}) {
  final pos = ch.Chess();
  final mv = moveFromUci(pos, uci)!;
  return classifyMove(
    pos: pos,
    move: mv,
    before: PosEval(bestCp, best),
    after: PosEval(afterOppCp, ''),
    inBook: book,
  );
}

void main() {
  test('классы по потере win%', () {
    expect(run('e2e4', 30, -30, 'e2e4'), Mark.best);
    expect(run('d2d4', 30, -25, 'e2e4'), isIn([Mark.excellent, Mark.good, Mark.best]));
    expect(run('d2d4', 30, 150, 'e2e4'), isIn([Mark.inaccuracy, Mark.mistake]));
    expect(run('d2d4', 30, 900, 'e2e4'), Mark.blunder);
    expect(run('e2e4', 30, -30, 'e2e4', book: true), Mark.book);
  });
}
