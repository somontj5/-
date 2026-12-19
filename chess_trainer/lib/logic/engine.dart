import 'dart:math';

import 'package:chess/chess.dart' as ch;

import '../data/lines.dart';
import 'progress.dart';

/// Находит ход по записи SAN (без учёта + и #).
ch.Move? moveFromSan(ch.Chess g, String san) {
  final want = normSan(san);
  for (final m in g.generate_moves()) {
    if (normSan(g.move_to_san(m)) == want) return m;
  }
  return null;
}

/// Находит ход по клеткам (пешка всегда превращается в ферзя).
ch.Move? moveFromSquares(ch.Chess g, String from, String to) {
  ch.Move? res;
  for (final m in g.generate_moves({'square': from})) {
    if (m.toAlgebraic == to) {
      if (m.promotion == null || m.promotion == ch.Chess.QUEEN) res = m;
    }
  }
  return res;
}

class BotChoice {
  final ch.Move move;
  final OpeningLine? line;
  BotChoice(this.move, this.line);
}

/// Бот, который намеренно ведёт партию в линии, выученные игроком.
/// Чем больше линий выучено, тем разнообразнее его ходы.
class BotBrain {
  final Progress progress;
  final Side userSide;
  final Random _rnd = Random();

  BotBrain(this.progress, this.userSide);

  /// Линии, в которые бот готов вести игрока.
  List<OpeningLine> get pool {
    final mine = allLines.where((l) => l.side == userSide).toList();
    final learned = mine.where((l) => progress.isLearned(l.id)).toList();
    final started = mine.where((l) => progress.of(l.id).streak > 0).toList();
    final seen = {...learned, ...started}.toList();
    return seen.isNotEmpty ? seen : mine.take(2).toList();
  }

  bool get hasStudied => allLines
      .where((l) => l.side == userSide)
      .any((l) => progress.isLearned(l.id) || progress.of(l.id).streak > 0);

  double _weight(OpeningLine l) {
    if (progress.isLearned(l.id)) return 3;
    return 1;
  }

  /// Линии, всё ещё совпадающие с ходами партии.
  List<OpeningLine> matching(List<String> history) {
    return pool.where((l) {
      if (l.moves.length < history.length) return false;
      for (var i = 0; i < history.length; i++) {
        if (normSan(l.moves[i]) != history[i]) return false;
      }
      return true;
    }).toList();
  }

  BotChoice choose(ch.Chess g, List<String> history) {
    final ply = history.length;
    final cands = matching(history).where((l) => l.moves.length > ply).toList();
    if (cands.isNotEmpty) {
      final total = cands.fold<double>(0, (s, l) => s + _weight(l));
      var r = _rnd.nextDouble() * total;
      for (final l in cands) {
        r -= _weight(l);
        if (r <= 0) {
          final m = moveFromSan(g, l.moves[ply]);
          if (m != null) return BotChoice(m, l);
        }
      }
      final l = cands.last;
      final m = moveFromSan(g, l.moves[ply]);
      if (m != null) return BotChoice(m, l);
    }
    return BotChoice(_engineMove(g), null);
  }

  // ───── простая оценка: материал, глубина 2 ─────
  static const _val = {'p': 1.0, 'n': 3.0, 'b': 3.1, 'r': 5.0, 'q': 9.0, 'k': 0.0};

  double _eval(ch.Chess g) {
    var s = 0.0;
    for (var i = 0; i <= 119; i++) {
      if ((i & 0x88) != 0) continue;
      final p = g.board[i];
      if (p == null) continue;
      final v = _val[p.type.name]!;
      s += p.color == ch.Color.WHITE ? v : -v;
    }
    return s;
  }

  ch.Move _engineMove(ch.Chess g) {
    final moves = g.generate_moves();
    final me = g.turn == ch.Color.WHITE ? 1.0 : -1.0;
    ch.Move best = moves.first;
    var bestScore = -1e9;
    for (final m in moves) {
      g.make_move(m);
      double score;
      if (g.in_checkmate) {
        score = 1000;
      } else {
        final replies = g.generate_moves();
        if (replies.isEmpty) {
          score = 0;
        } else {
          var worst = 1e9;
          for (final r in replies) {
            g.make_move(r);
            final e = g.in_checkmate ? -1000.0 : me * _eval(g);
            g.undo_move();
            if (e < worst) worst = e;
          }
          score = worst;
        }
      }
      g.undo_move();
      score += _rnd.nextDouble() * 0.4;
      if (score > bestScore) {
        bestScore = score;
        best = m;
      }
    }
    return best;
  }
}
