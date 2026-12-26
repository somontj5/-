import 'package:flutter_test/flutter_test.dart';
import 'package:party_quest/models/board.dart';

void main() {
  test('поле связное, без тупиков, шесть точек клада', () {
    expect(Board.links.every((l) => l.length >= 2), true);
    final seen = {0};
    final queue = [0];
    while (queue.isNotEmpty) {
      for (final n in Board.links[queue.removeLast()]) {
        if (seen.add(n)) queue.add(n);
      }
    }
    expect(seen.length, Board.nodes.length);
    expect(
      [
        for (final n in Board.nodes)
          if (n.chestNo != null) n.chestNo!,
      ]..sort(),
      [1, 2, 3, 4, 5, 6],
    );
  });

  test('назад идти нельзя, до любой клетки клада есть путь', () {
    for (var a = 0; a < Board.nodes.length; a++) {
      for (final prev in Board.links[a]) {
        expect(Board.nexts(a, prev), isNot(contains(prev)));
        expect(Board.reachable(a, 1, prev: prev), isNot(contains(prev)));
        for (var no = 1; no <= 6; no++) {
          expect(
            Board.distance(a, Board.chestNode(no), prev: prev),
            isNonNegative,
          );
        }
      }
    }
  });
}
