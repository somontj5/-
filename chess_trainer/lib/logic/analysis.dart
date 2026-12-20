import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';

import 'engine.dart';
import 'uci.dart';

/// Оценка позиции с точки зрения стороны, которая ходит.
class PosEval {
  final int cp;
  final String best; // лучший ход, например e2e4 (пусто, если партия окончена)
  const PosEval(this.cp, this.best);
}

/// Метка хода по потере оценки.
enum Mark { good, inaccuracy, mistake, blunder }

Mark markOf(int loss) => loss >= 300
    ? Mark.blunder
    : loss >= 150
        ? Mark.mistake
        : loss >= 70
            ? Mark.inaccuracy
            : Mark.good;

String markSign(Mark m) => switch (m) {
      Mark.good => '',
      Mark.inaccuracy => '?!',
      Mark.mistake => '?',
      Mark.blunder => '??',
    };

String markWord(Mark m) => switch (m) {
      Mark.good => 'Хороший ход',
      Mark.inaccuracy => 'Неточность',
      Mark.mistake => 'Ошибка',
      Mark.blunder => 'Грубая ошибка',
    };

/// Оценка в пешках с точки зрения белых: `+0.8`, `-1.3`.
String evalText(int whiteCp) {
  if (whiteCp.abs() >= 900) {
    return whiteCp > 0 ? 'мат близко (белые)' : 'мат близко (чёрные)';
  }
  final v = whiteCp / 100;
  return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}';
}

/// Находит ход по записи UCI (`e2e4`, `e7e8q`).
ch.Move? moveFromUci(ch.Chess g, String uci) {
  if (uci.length < 4) return null;
  final from = uci.substring(0, 2), to = uci.substring(2, 4);
  final promo = uci.length > 4 ? uci[4] : null;
  for (final m in g.generate_moves({'square': from})) {
    if (m.toAlgebraic != to) continue;
    if (m.promotion == null) return m;
    if (promo == null ? m.promotion == ch.Chess.QUEEN : m.promotion!.name == promo) {
      return m;
    }
  }
  return null;
}

/// Позиции (FEN) до каждого хода и после последнего.
List<String> fensFromSans(List<String> sans) {
  final g = ch.Chess();
  final res = [g.fen];
  for (final s in sans) {
    final m = moveFromSan(g, s);
    if (m == null) break;
    g.make_move(m);
    res.add(g.fen);
  }
  return res;
}

/// Анализ партии: отдельный экземпляр Stockfish без ограничения силы.
class GameAnalyzer {
  final UciEngine _eng = UciEngine(2);
  bool available = false;
  final Map<String, PosEval> cache = {};

  Future<bool> start() async {
    available = await _eng.start(hash: 8);
    return available;
  }

  Future<PosEval?> eval(String fen, {int ms = 300}) async {
    final c = cache[fen];
    if (c != null) return c;
    final g = ch.Chess.fromFEN(fen);
    PosEval? r;
    if (g.in_checkmate) {
      r = const PosEval(-1000, '');
    } else if (g.game_over) {
      r = const PosEval(0, '');
    } else if (available) {
      final e = await _eng.analyse(fen, ms: ms);
      if (e != null) r = PosEval(e.cp, e.best);
    }
    if (r != null) cache[fen] = r;
    return r;
  }

  /// Оценка с точки зрения белых.
  static int whiteCp(String fen, PosEval e) =>
      fen.split(' ')[1] == 'w' ? e.cp : -e.cp;

  /// Потеря оценки ходом между позициями [before] и [after] (в сотых пешки).
  static int loss(PosEval before, PosEval after) {
    final l = before.cp + after.cp;
    return l < 0 ? 0 : l;
  }

  Future<void> stop() => _eng.stop();
}

/// Разбор одного хода в партии.
class MoveReview {
  final int ply; // номер полухода от 0
  final String san;
  final Mark mark;
  final int loss;
  final String? bestSan;
  const MoveReview(this.ply, this.san, this.mark, this.loss, this.bestSan);

  String get label =>
      '${ply ~/ 2 + 1}${ply.isEven ? '.' : '...'}$san${markSign(mark)}';
}

/// Анализ партии «на ходу»: оценка позиции, пометки ошибок, лучший ход.
class LiveAnalysis extends ChangeNotifier {
  final GameAnalyzer az = GameAnalyzer();
  bool on = false;
  bool starting = false;
  bool unavailable = false;
  int? whiteCp;
  String? bestUci; // лучший ход в текущей позиции
  final Map<int, MoveReview> reviews = {};
  int _gen = 0;
  bool _disposed = false;

  Future<void> setOn(bool v, List<String> sans) async {
    on = v;
    if (v && !az.available && !unavailable) {
      starting = true;
      notifyListeners();
      final ok = await az.start();
      starting = false;
      if (!ok) {
        unavailable = true;
        on = false;
      }
    }
    if (_disposed) return;
    notifyListeners();
    if (on) await update(sans);
  }

  Future<void> update(List<String> sans) async {
    if (!on || unavailable || _disposed) return;
    final gen = ++_gen;
    final fens = fensFromSans(sans);
    PosEval? prev;
    for (var i = 0; i < fens.length; i++) {
      final e = await az.eval(fens[i], ms: 280);
      if (gen != _gen || _disposed) return;
      if (e == null) return;
      if (prev != null) {
        var loss = GameAnalyzer.loss(prev, e);
        if (prev.cp >= 700 && -e.cp >= 300) loss = 0;
        if (prev.cp <= -700) loss = 0;
        final mk = markOf(loss);
        final ply = i - 1;
        final before = ch.Chess.fromFEN(fens[ply]);
        String? bs;
        final bm = moveFromUci(before, prev.best);
        if (bm != null) bs = before.move_to_san(bm);
        reviews[ply] = MoveReview(ply, sans[ply], mk, loss, bs);
      }
      if (i == fens.length - 1) {
        whiteCp = GameAnalyzer.whiteCp(fens[i], e);
        bestUci = e.best.isEmpty ? null : e.best;
      }
      prev = e;
      notifyListeners();
    }
  }

  /// Ходы с ошибками, от худших.
  List<MoveReview> get worst => reviews.values
      .where((r) => r.mark != Mark.good)
      .toList()
    ..sort((a, b) => b.loss.compareTo(a.loss));

  /// Доля белых на полосе оценки, от 0 до 1.
  double get whiteShare {
    final c = whiteCp;
    if (c == null) return 0.5;
    return 1 / (1 + math.exp(-c / 400));
  }

  Future<void> shutdown() async {
    _disposed = true;
    _gen++;
    await az.stop();
  }
}
