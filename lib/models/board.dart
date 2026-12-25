/// Игровое поле: та же карта, что и на бумаге, на сетке 10 × 7.
library;

enum Cell { start, checkpoint, empty, plus1, plus2, minus1, minus2, card, damage, chest }

class BoardNode {
  const BoardNode(this.id, this.x, this.y, this.cell, [this.chestNo]);
  final int id;
  final int x; // 0..9, как на карте слева направо
  final int y; // 0..6, сверху вниз
  final Cell cell;

  /// Номер точки сундука 1..6 (только для клеток сундука).
  final int? chestNo;
}

class Board {
  Board._();

  static const columns = 10;
  static const rows = 7;
  static const start = 0;

  // S старт, C чекпоинт, o пусто, a +1, b +2, c −1, d −2, k карточка,
  // x урон, 1..6 точки сундука, точка — клетки нет.
  static const _map = [
    'SoakokackC',
    'o...4....o',
    'c...b....a',
    'ox2d1bk3do',
    'a...b....o',
    'k...5....6',
    'Caokoaoocx',
  ];

  static const _cells = {
    'S': Cell.start,
    'C': Cell.checkpoint,
    'o': Cell.empty,
    'a': Cell.plus1,
    'b': Cell.plus2,
    'c': Cell.minus1,
    'd': Cell.minus2,
    'k': Cell.card,
    'x': Cell.damage,
  };

  static final List<BoardNode> nodes = _build();

  static List<BoardNode> _build() {
    final out = <BoardNode>[];
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        final ch = _map[y][x];
        if (ch == '.') continue;
        final no = int.tryParse(ch);
        out.add(BoardNode(out.length, x, y, no != null ? Cell.chest : _cells[ch]!, no));
      }
    }
    return out;
  }

  /// Соседи — клетки рядом по горизонтали или вертикали.
  static final List<List<int>> links = [
    for (final a in nodes)
      [
        for (final b in nodes)
          if ((a.x - b.x).abs() + (a.y - b.y).abs() == 1) b.id
      ]
  ];

  static int chestNode(int no) => nodes.firstWhere((n) => n.chestNo == no).id;

  /// Куда можно прийти ровно за [steps] шагов без разворота назад.
  /// Если путь идёт через [stopAt], там разрешено остановиться раньше.
  static Set<int> reachable(int from, int steps, {int? stopAt}) {
    final out = <int>{};
    final seen = <(int, int, int)>{};
    void walk(int node, int prev, int left) {
      if (!seen.add((node, prev, left))) return;
      if (left == 0) {
        out.add(node);
        return;
      }
      for (final next in links[node]) {
        if (next == prev) continue;
        if (next == stopAt) out.add(next);
        walk(next, node, left - 1);
      }
    }

    walk(from, -1, steps);
    return out;
  }

  /// Путь ровно в [steps] шагов без разворота — для анимации фишки.
  /// Короче, если игрок остановился на сундуке раньше. null — пути нет.
  static List<int>? path(int from, int to, int steps) {
    List<int>? walk(int node, int prev, int left) {
      if (left == 0) return node == to ? [node] : null;
      for (final next in links[node]) {
        if (next == prev) continue;
        final tail = walk(next, node, left - 1);
        if (tail != null) return [node, ...tail];
      }
      return null;
    }

    for (var n = steps; n > 0; n--) {
      final found = walk(from, -1, n);
      if (found != null) return found;
    }
    return null;
  }

  static int nearestCheckpoint(int from) {
    final visited = {from};
    var front = [from];
    while (front.isNotEmpty) {
      for (final n in front) {
        if (nodes[n].cell == Cell.checkpoint) return n;
      }
      front = [
        for (final n in front)
          for (final next in links[n])
            if (visited.add(next)) next
      ];
    }
    return start;
  }
}
