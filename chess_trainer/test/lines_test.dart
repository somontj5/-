import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_trainer/data/lines.dart';

void check(OpeningLine l, List<String> path, String label, List<String> bad) {
  final g = ch.Chess();
  for (var i = 0; i < path.length; i++) {
    ch.Move? found;
    for (final m in g.generate_moves()) {
      if (normSan(g.move_to_san(m)) == normSan(path[i])) found = m;
    }
    if (found == null) {
      bad.add('${l.id} $label: ход ${i + 1} ${path[i]}');
      return;
    }
    g.make_move(found);
  }
  if (path.last.endsWith('#') && !g.in_checkmate) bad.add('${l.id} $label: нет мата');
}

void walk(OpeningLine l, TreeNode n, int ply, List<String> bad) {
  if (l.isUserPly(ply) && n.kids.length > 1) {
    bad.add('${l.id}: у вас несколько ходов на полуходе $ply: ${n.kids.keys}');
  }
  for (final k in n.kids.values) {
    walk(l, k, ply + 1, bad);
  }
}

void main() {
  test('все пути легальны, у вас один ход в каждой позиции', () {
    final bad = <String>[];
    for (final l in allLines) {
      for (var i = 0; i < l.paths.length; i++) {
        check(l, l.paths[i], i == 0 ? 'главный' : 'вариант $i', bad);
      }
      walk(l, l.tree, 0, bad);
    }
    expect(bad, isEmpty);
  });

  test('у каждого дебюта минимум 3 ловушки; боковые пути не обрываются', () {
    final bad = <String>[];
    for (final o in allLines.where((l) => l.kind == LineKind.opening)) {
      final n = allLines.where((l) => l.isTrap && l.parents.contains(o.id)).length;
      if (n < 3) bad.add('${o.id}: ловушек $n');
    }
    for (final l in allLines) {
      for (var i = 1; i < l.pathInfo.length; i++) {
        final pi = l.pathInfo[i];
        if (pi.rejoin == null && pi.moves.length < l.moves.length - 6) {
          bad.add('${l.id} путь $i короче главного: ${pi.moves.length}/${l.moves.length}');
        }
      }
      for (var i = 0; i < l.viewInfo.length; i++) {
        check(l, l.viewInfo[i].moves, 'просмотр $i', bad);
      }
      if (l.isTrap || l.kind == LineKind.opening) {
        if (l.why == null) bad.add('${l.id}: нет «зачем»');
      }
    }
    expect(bad, isEmpty);
  });

  test('связи дебют → ловушки ссылаются на существующие линии', () {
    final ids = allLines.map((l) => l.id).toSet();
    for (final l in allLines) {
      for (final p in l.parents) {
        expect(ids.contains(p), isTrue, reason: '${l.id} -> $p');
        final parent = allLines.firstWhere((x) => x.id == p);
        expect(parent.kind, LineKind.opening);
        expect(parent.side, l.side);
      }
    }
    for (final t in allLines.where((l) => l.isTrap)) {
      expect(t.theme, isNotNull, reason: t.id);
    }
  });
}
