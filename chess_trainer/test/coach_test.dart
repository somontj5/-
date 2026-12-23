import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/logic/coach.dart';
import 'package:chess_trainer/logic/uci.dart';

ch.Chess game(String sans) {
  final g = ch.Chess();
  for (final s in sans.split(' ')) {
    expect(g.move(s), isTrue, reason: s);
  }
  return g;
}

void main() {
  test('лучший ход движка никогда не считается ошибкой', () {
    final pos = ch.Chess();
    final mv = moveFromUci(pos, 'e2e4')!;
    final m = classifyMove(
        pos: pos,
        move: mv,
        before: const PosEval(50, 'e2e4'),
        after: const PosEval(100, ''), // разброс поисков: «потеря» 150
        inBook: false);
    expect(isBad(m), isFalse);
  });

  test('упущенный мат — «упущено»', () {
    final pos = game('e4 e5 Bc4 Nc6 Qh5 Nf6');
    final m = classifyMove(
        pos: pos,
        move: moveFromUci(pos, 'd2d3')!,
        before: const PosEval(9999, 'h5f7'),
        after: const PosEval(-600, ''),
        inBook: false);
    expect(m, Mark.miss);
  });

  test('зевок объясняется: что выиграет соперник', () {
    final pos = game('e4 e5 Nf3 Nc6');
    final text = explainMove(
      pos: pos,
      move: moveFromUci(pos, 'f3d4')!,
      mark: Mark.blunder,
      before: const PosEval(30, 'f1b5', [EngLine(30, 'f1b5', 'f1b5 a7a6')]),
      after: const PosEval(300, 'e5d4', [EngLine(300, 'e5d4', 'e5d4 c2c3')]),
    );
    expect(text, contains('exd4'));
    expect(text, contains('фигуру'));
    expect(text, contains('Bb5'));
  });

  test('пропущенный мат сопернику называется прямо', () {
    final pos = game('f3 e5');
    final text = explainMove(
      pos: pos,
      move: moveFromUci(pos, 'g2g4')!,
      mark: Mark.blunder,
      before: const PosEval(-80, 'e2e4'),
      after: const PosEval(9999, 'd8h4', [EngLine(9999, 'd8h4', 'd8h4')]),
    );
    expect(text, contains('мат в 1'));
    expect(text, contains('Qh4'));
  });

  test('хороший ход: угроза и развитие названы', () {
    final pos = game('e4 e5');
    expect(purpose(pos, moveFromUci(pos, 'g1f3')!), contains('пешку'));
    expect(purpose(pos, moveFromUci(pos, 'b1c3')!), contains('коня'));
  });
}
