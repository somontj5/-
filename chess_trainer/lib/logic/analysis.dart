import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'engine.dart';
import 'uci.dart';

/// Оценка позиции с точки зрения стороны, которая ходит.
class PosEval {
  final int cp;
  final String best; // лучший ход, например e2e4 (пусто, если партия окончена)
  final List<EngLine> lines; // лучшие линии (MultiPV)
  const PosEval(this.cp, this.best, [this.lines = const []]);
}

/// Класс хода, как на chess.com.
enum Mark {
  book,
  brilliant,
  great,
  best,
  excellent,
  good,
  inaccuracy,
  mistake,
  miss,
  blunder,
}

/// Вероятность выигрыша (0–100) по оценке в сотых пешки (формула Lichess).
double winPct(int cp) {
  final c = cp.clamp(-1500, 1500);
  return 50 + 50 * (2 / (1 + math.exp(-0.00368208 * c)) - 1);
}

/// Классы, которые считаются ошибками.
bool isBad(Mark m) =>
    m == Mark.inaccuracy ||
    m == Mark.mistake ||
    m == Mark.miss ||
    m == Mark.blunder;

String markSign(Mark m) => switch (m) {
      Mark.brilliant => '!!',
      Mark.great => '!',
      Mark.inaccuracy => '?!',
      Mark.mistake => '?',
      Mark.miss => '?',
      Mark.blunder => '??',
      _ => '',
    };

String markWord(Mark m) => switch (m) {
      Mark.book => 'Теоретический ход',
      Mark.brilliant => 'Блестящий ход',
      Mark.great => 'Отличный ход',
      Mark.best => 'Лучший ход',
      Mark.excellent => 'Очень хороший ход',
      Mark.good => 'Хороший ход',
      Mark.inaccuracy => 'Неточность',
      Mark.mistake => 'Ошибка',
      Mark.miss => 'Упущено',
      Mark.blunder => 'Зевок',
    };

/// Дебютная книга: позиции (без счётчиков ходов) из открытой базы Lichess.
class OpeningBook {
  static Set<String>? _set;
  static Future<void> load([String? text]) async {
    if (_set != null) return;
    try {
      final t = text ?? await rootBundle.loadString('assets/book.txt');
      _set = t.split('\n').toSet();
    } catch (_) {
      _set = {};
    }
  }

  static bool has(String fen) =>
      _set?.contains(fen.split(' ').take(3).join(' ')) ?? false;
}

const _pieceVal = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9};

/// Материал стороны [white] минус материал соперника.
int materialDiff(ch.Chess g, bool white) {
  var d = 0;
  for (var f = 0; f < 8; f++) {
    for (var r = 1; r <= 8; r++) {
      final p = g.get('${'abcdefgh'[f]}$r');
      if (p == null) continue;
      final v = _pieceVal[p.type.name] ?? 0;
      d += (p.color == ch.Color.WHITE) == white ? v : -v;
    }
  }
  return d;
}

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

  /// Подмена движка в тестах.
  @visibleForTesting
  static Future<List<EngLine>> Function(String fen)? debugSearch;

  /// Позиции, которые считаются прямо сейчас: не запускаем поиск дважды.
  final Map<String, Future<PosEval?>> _pending = {};

  Future<bool> start() async {
    available = debugSearch != null || await _eng.start(hash: 8);
    return available;
  }

  Future<PosEval?> eval(String fen, {int ms = 400}) {
    final c = cache[fen];
    if (c != null) return Future.value(c);
    // Блок без возврата значения: иначе whenComplete стал бы ждать сам себя.
    return _pending[fen] ??= _search(fen, ms).whenComplete(() {
      _pending.remove(fen);
    });
  }

  Future<PosEval?> _search(String fen, int ms) async {
    final g = ch.Chess.fromFEN(fen);
    PosEval? r;
    if (g.in_checkmate) {
      r = const PosEval(-10000, '');
    } else if (g.game_over) {
      r = const PosEval(0, '');
    } else if (available) {
      final ls = debugSearch != null
          ? await debugSearch!(fen)
          : await _eng.analyseMulti(fen, ms: ms, lines: 3);
      if (ls.isNotEmpty) r = PosEval(ls.first.cp, ls.first.best, ls);
    }
    if (r != null) cache[fen] = r;
    return r;
  }

  /// Оценка с точки зрения белых.
  static int whiteCp(String fen, PosEval e) =>
      fen.split(' ')[1] == 'w' ? e.cp : -e.cp;

  Future<void> stop() => _eng.stop();
}

/// Разбор одного хода в партии.
class MoveReview {
  final int ply; // номер полухода от 0
  final String san;
  final Mark mark;
  final double loss; // потеря шансов на выигрыш, в процентных пунктах
  final String? bestSan;
  final String to; // клетка, куда пошла фигура
  const MoveReview(this.ply, this.san, this.mark, this.loss, this.bestSan, this.to);

  String get label =>
      '${ply ~/ 2 + 1}${ply.isEven ? '.' : '...'}$san${markSign(mark)}';
}

/// Определяет класс хода. [before] — оценка позиции до хода, [after] — после.
/// Чистая функция: проверяется тестами без движка.
Mark classifyMove({
  required ch.Chess pos, // позиция до хода
  required ch.Move move,
  required PosEval before,
  required PosEval after,
  required bool inBook,
  Mark? prevOppMark,
  String? prevTo,
}) {
  final mover = pos.turn == ch.Color.WHITE;
  final uci =
      '${move.fromAlgebraic}${move.toAlgebraic}${move.promotion?.name ?? ''}';
  final bestWp = winPct(before.cp);
  final afterWp = winPct(-after.cp);
  final loss = math.max(0.0, bestWp - afterWp);
  final isBest = uci == before.best ||
      (before.best.length >= 4 && uci.startsWith(before.best) && uci.length == 4);
  if (inBook) return Mark.book;

  if (loss >= 10 &&
      (prevOppMark == Mark.mistake ||
          prevOppMark == Mark.blunder ||
          prevOppMark == Mark.inaccuracy) &&
      bestWp >= 65 &&
      afterWp < bestWp - 10) {
    return Mark.miss;
  }
  if (loss > 20) return Mark.blunder;
  if (loss > 10) return Mark.mistake;
  if (loss > 5) return Mark.inaccuracy;

  // Жертва: после ответа соперника и нашего хода по основной линии
  // мы потеряли минимум фигуру, но позиция не хуже.
  if (loss <= 2 && bestWp < 90 && afterWp >= 45) {
    final g = ch.Chess.fromFEN(pos.fen);
    final m0 = materialDiff(g, mover);
    g.make_move(move);
    final pv = after.lines.isEmpty ? <String>[] : after.lines.first.pv.split(' ');
    var ok = true;
    for (var i = 0; i < 2 && i < pv.length && ok; i++) {
      final mv = moveFromUci(g, pv[i]);
      if (mv == null) {
        ok = false;
      } else {
        g.make_move(mv);
      }
    }
    if (ok && pv.length >= 2 && m0 - materialDiff(g, mover) >= 3) {
      return Mark.brilliant;
    }
  }

  if (isBest) {
    // «Отличный»: единственный хороший ход (второй вариант заметно хуже).
    final isRecapture = prevTo != null && move.toAlgebraic == prevTo;
    if (!isRecapture &&
        before.lines.length >= 2 &&
        bestWp < 92 &&
        bestWp - winPct(before.lines[1].cp) >= 15) {
      return Mark.great;
    }
    return Mark.best;
  }
  if (loss <= 2) return Mark.excellent;
  return Mark.good;
}

/// Анализ партии «на ходу»: оценка позиции, классы ходов, лучший ход.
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
    if (v) await OpeningBook.load();
    if (_disposed) return;
    notifyListeners();
    if (on) await update(sans);
  }

  Future<void> update(List<String> sans) async {
    if (!on || unavailable || _disposed) return;
    final gen = ++_gen;
    final fens = fensFromSans(sans);
    // Партия началась заново.
    reviews.removeWhere((k, _) => k >= sans.length);
    final evals = <PosEval?>[];
    for (var i = 0; i < fens.length; i++) {
      final e = await az.eval(fens[i], ms: 400);
      if (gen != _gen || _disposed) return;
      if (e == null) return;
      evals.add(e);
      if (i > 0) {
        final ply = i - 1;
        final pos = ch.Chess.fromFEN(fens[ply]);
        final mv = moveFromSan(pos, sans[ply]);
        if (mv != null) {
          final prevMark = ply > 0 ? reviews[ply - 1]?.mark : null;
          String? prevTo;
          if (ply > 0) {
            final pp = ch.Chess.fromFEN(fens[ply - 1]);
            prevTo = moveFromSan(pp, sans[ply - 1])?.toAlgebraic;
          }
          final before = evals[ply]!;
          final mark = classifyMove(
            pos: pos,
            move: mv,
            before: before,
            after: e,
            inBook: ply < 24 && OpeningBook.has(fens[i]),
            prevOppMark: prevMark,
            prevTo: prevTo,
          );
          final loss = math.max(0.0, winPct(before.cp) - winPct(-e.cp));
          String? bs;
          final bm = moveFromUci(pos, before.best);
          if (bm != null) bs = pos.move_to_san(bm);
          reviews[ply] =
              MoveReview(ply, sans[ply], mark, loss, bs, mv.toAlgebraic);
        }
      }
      if (i == fens.length - 1) {
        whiteCp = GameAnalyzer.whiteCp(fens[i], e);
        bestUci = e.best.isEmpty ? null : e.best;
      }
      notifyListeners();
    }
  }

  /// Ходы с ошибками, от худших.
  List<MoveReview> get worst => reviews.values.where((r) => isBad(r.mark)).toList()
    ..sort((a, b) => b.loss.compareTo(a.loss));

  /// Значки для двух последних ходов (вашего и соперника), чтобы свой значок
  /// не пропадал после ответа. [lastMove] — клетки последнего хода.
  Map<String, Mark> badgesAt(int shownPly, Set<String> lastMove) {
    if (!on) return const {};
    final res = <String, Mark>{};
    final prev = reviews[shownPly - 2];
    // Фигуру могли только что взять — тогда старый значок не показываем.
    if (prev != null && !lastMove.contains(prev.to)) res[prev.to] = prev.mark;
    final cur = reviews[shownPly - 1];
    if (cur != null) res[cur.to] = cur.mark;
    return res;
  }

  /// Доля белых на полосе оценки, от 0 до 1.
  double get whiteShare {
    final c = whiteCp;
    if (c == null) return 0.5;
    return winPct(c) / 100;
  }

  Future<void> shutdown() async {
    _disposed = true;
    _gen++;
    await az.stop();
  }
}
