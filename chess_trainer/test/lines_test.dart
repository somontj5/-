import 'dart:io';

import 'package:chess/chess.dart' as ch;
import 'package:chess_trainer/data/explain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_trainer/data/archive.dart';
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

  test('к каждому ходу каждой линии есть объяснение', () {
    Explain.parse(File('assets/explain.txt').readAsStringSync());
    final bad = <String>[];
    for (final l in allLines) {
      for (final p in l.paths) {
        for (var i = 0; i < p.length; i++) {
          if (Explain.of(p, i) == null) bad.add('${l.id}: ${plyLabel(i, p[i])}');
        }
      }
    }
    expect(bad, isEmpty);
  });

  test('боковые пути есть в базе мастеров', () {
    for (final l in allLines) {
      for (var i = 1; i < l.paths.length; i++) {
        expect(kArchive[l.id]![i].$1, l.paths[i].length, reason: '${l.id} $i');
      }
    }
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
