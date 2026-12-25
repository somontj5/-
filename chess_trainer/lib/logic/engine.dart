import 'dart:math';

import 'package:chess/chess.dart' as ch;

import '../data/lines.dart';
import 'analysis.dart';
import 'progress.dart';
import 'uci.dart';

Side randomSide() => Random().nextBool() ? Side.white : Side.black;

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

/// Уровень бота. До 1320 Stockfish не умеет играть слабо сам, поэтому бот
/// выбирает из нескольких его вариантов «по-человечески» и иногда зевает.
/// Числа рейтинга приблизительные.
class BotLevel {
  final int elo;
  final double spread; // чем больше, тем чаще берёт ход похуже
  final double random; // доля полностью случайных ходов
  final int ms;
  const BotLevel(this.elo, {this.spread = 0, this.random = 0, this.ms = 700});

  bool get human => spread > 0;
  bool get max => elo >= 3200;

  /// Ограничение силы для движка (null — без ограничения).
  int? get uciElo => human || max ? null : elo;

  /// Новички дебютных линий не знают.
  bool get usesBook => elo >= 1300;
  String get label => max ? 'Макс' : '$elo';

  static const all = [
    BotLevel(400, spread: 18, random: 0.25, ms: 120),
    BotLevel(700, spread: 11, random: 0.12, ms: 150),
    BotLevel(1000, spread: 7, random: 0.05, ms: 200),
    BotLevel(1300, spread: 4, random: 0.02, ms: 250),
    BotLevel(1600),
    BotLevel(1800),
    BotLevel(2000),
    BotLevel(2300),
    BotLevel(2600, ms: 1000),
    BotLevel(3200, ms: 3000),
  ];

  static BotLevel of(int elo) =>
      all.firstWhere((l) => l.elo >= elo, orElse: () => all.last);
}

/// Выбор хода слабым ботом из вариантов движка [lines] (лучший первым).
String pickHuman(
    List<EngLine> lines, List<String> legal, BotLevel level, Random rnd) {
  // Мат в один видят почти все.
  if (lines.first.cp >= 9999 && rnd.nextDouble() > level.random) {
    return lines.first.best;
  }
  if (rnd.nextDouble() < level.random) return legal[rnd.nextInt(legal.length)];
  final best = winPct(lines.first.cp);
  final w = [for (final l in lines) exp((winPct(l.cp) - best) / level.spread)];
  var r = rnd.nextDouble() * w.fold(0.0, (s, x) => s + x);
  for (var i = 0; i < lines.length; i++) {
    r -= w[i];
    if (r <= 0) return lines[i].best;
  }
  return lines.first.best;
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
      ch.Chess g, List<String> history, UciEngine? engine,
      {BotLevel level = const BotLevel(1700), int? ms}) async {
    final b = level.usesBook ? bookMove(g, history) : null;
    if (b != null) return b;
    final time = ms ?? level.ms;
    if (engine != null && engine.ready && level.human) {
      final lines = await engine.analyseMulti(g.fen, ms: time, lines: 12);
      if (lines.isNotEmpty) {
        final legal = [
          for (final m in g.generate_moves())
            '${m.fromAlgebraic}${m.toAlgebraic}${m.promotion?.name ?? ''}'
        ];
        final m = moveFromUci(g, pickHuman(lines, legal, level, _rnd));
        if (m != null) return BotChoice(m, null);
      }
    } else if (engine != null && engine.ready) {
      final r = await engine.analyse(g.fen, ms: time);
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
