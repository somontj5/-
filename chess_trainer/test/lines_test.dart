import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_trainer/data/lines.dart';

void main() {
  test('все линии легальны, ловушки с # кончаются матом', () {
    final bad = <String>[];
    for (final l in allLines) {
      final g = ch.Chess();
      var ok = true;
      for (var i = 0; i < l.moves.length; i++) {
        ch.Move? found;
        for (final m in g.generate_moves()) {
          if (normSan(g.move_to_san(m)) == normSan(l.moves[i])) found = m;
        }
        if (found == null) {
          bad.add('${l.id}: ход ${i + 1} ${l.moves[i]}');
          ok = false;
          break;
        }
        g.move(found);
      }
      if (ok && l.moves.last.endsWith('#') && !g.in_checkmate) {
        bad.add('${l.id}: нет мата');
      }
    }
    expect(bad, isEmpty);
  });
}
