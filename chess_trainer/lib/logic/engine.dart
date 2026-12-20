import 'dart:math';

import 'package:chess/chess.dart' as ch;

import '../data/lines.dart';
import 'analysis.dart';
import 'progress.dart';
import 'uci.dart';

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
    final mine = allLines
        .where((l) => l.side == userSide && progress.isUnlocked(l))
        .toList();
    final learned = mine.where((l) => progress.isLearned(l.id)).toList();
    final started = mine.where((l) => progress.starsOf(l.id) > 0).toList();
    final seen = {...learned, ...started}.toList();
    return seen.isNotEmpty ? seen : mine.take(2).toList();
  }

  double _weight(OpeningLine l) {
    if (progress.isDue(l.id)) return 5; // пора повторить — чаще
    if (progress.isLearned(l.id)) return 3;
    return 1;
  }

  /// Пути (главные и боковые), всё ещё совпадающие с ходами партии.
  List<(OpeningLine, List<String>)> matching(List<String> history) {
    final res = <(OpeningLine, List<String>)>[];
    for (final l in pool) {
      for (final path in l.paths) {
        if (path.length < history.length) continue;
        var ok = true;
        for (var i = 0; i < history.length; i++) {
          if (normSan(path[i]) != history[i]) {
            ok = false;
            break;
          }
        }
        if (ok) res.add((l, path));
      }
    }
    return res;
  }

  /// Ход из книги (выученных линий) или null, если книга закончилась.
  BotChoice? bookMove(ch.Chess g, List<String> history) {
    final ply = history.length;
    final cands = matching(history).where((c) => c.$2.length > ply).toList();
    if (cands.isNotEmpty) {
      final total = cands.fold<double>(0, (s, c) => s + _weight(c.$1));
      var r = _rnd.nextDouble() * total;
      for (final c in cands) {
        r -= _weight(c.$1);
        if (r <= 0) {
          final m = moveFromSan(g, c.$2[ply]);
          if (m != null) return BotChoice(m, c.$1);
        }
      }
      final c = cands.last;
      final m = moveFromSan(g, c.$2[ply]);
      if (m != null) return BotChoice(m, c.$1);
    }
    return null;
  }

  BotChoice choose(ch.Chess g, List<String> history) =>
      bookMove(g, history) ?? BotChoice(_engineMove(g), null);

  /// Книга, а после неё — Stockfish с ограничением силы.
  /// Если движка нет, играет простой встроенный бот.
  Future<BotChoice> chooseSmart(
      ch.Chess g, List<String> history, UciEngine? engine) async {
    final b = bookMove(g, history);
    if (b != null) return b;
    if (engine != null && engine.ready) {
      final r = await engine.analyse(g.fen, ms: 700);
      if (r != null) {
        final m = moveFromUci(g, r.best);
        if (m != null) return BotChoice(m, null);
      }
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
