import 'dart:math' as math;

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../data/explain.dart';
import 'coach.dart';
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

/// Потеря шансов на выигрыш. Лучший ход движка потерь не имеет; если ход есть
/// среди вариантов того же поиска, сравниваем оценки одной глубины — так
/// разброс двух разных поисков не превращает хороший ход в «неточность».
double moveLoss(String uci, PosEval before, PosEval after) {
  if (uci == before.best) return 0;
  var played = -after.cp;
  for (final l in before.lines) {
    if (l.best == uci) played = l.cp;
  }
  return math.max(0.0, winPct(before.cp) - winPct(played));
}

/// Точность одного хода 0–100 (формула Lichess).
double moveAccuracy(double loss) =>
    (103.1668 * math.exp(-0.04354 * loss) - 3.1669).clamp(0.0, 100.0);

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

/// Разобранная партия. Запоминается: проигрывать все ходы заново на каждой
/// перерисовке слишком дорого, из-за этого длинные партии начинали лагать.
class Replay {
  static final List<String> _sans = [];
  static final List<String> _fens = [ch.Chess().fen];
  static final List<Set<String>> _squares = [];

  /// Досчитывает только новые ходы.
  static void _sync(List<String> sans) {
    var same = 0;
    while (same < _sans.length && same < sans.length && _sans[same] == sans[same]) {
      same++;
    }
    if (same == sans.length) return;
    _sans.length = same;
    _squares.length = same;
    _fens.length = same + 1;
    final g = ch.Chess.fromFEN(_fens.last);
    for (var i = same; i < sans.length; i++) {
      final m = moveFromSan(g, sans[i]);
      if (m == null) break;
      _squares.add({m.fromAlgebraic, m.toAlgebraic});
      g.make_move(m);
      _sans.add(sans[i]);
      _fens.add(g.fen);
    }
  }

  /// Позиция после [n] полуходов.
  static String fen(List<String> sans, int n) {
    _sync(sans);
    return _fens[n.clamp(0, math.min(sans.length, _sans.length))];
  }

  /// Клетки хода номер [n] (считая с 1).
  static Set<String> squares(List<String> sans, int n) {
    _sync(sans);
    if (n <= 0 || n > sans.length || n > _squares.length) return {};
    return {..._squares[n - 1]};
  }
}

/// Позиции (FEN) до каждого хода и после последнего.
List<String> fensFromSans(List<String> sans) {
  Replay._sync(sans);
  return Replay._fens.sublist(0, math.min(sans.length, Replay._sans.length) + 1);
}

/// Анализ партии: отдельный экземпляр Stockfish без ограничения силы.
class GameAnalyzer {
  /// У каждого открытого анализа свой процесс движка.
  GameAnalyzer([int engineId = 2]) : _eng = UciEngine(engineId);
  final UciEngine _eng;
  bool available = false;
  final Map<String, PosEval> cache = {};

  /// Подмена движка в тестах.
  @visibleForTesting
  static Future<List<EngLine>> Function(String fen)? debugSearch;

  /// Позиции, которые считаются прямо сейчас: не запускаем поиск дважды.
  final Map<String, Future<PosEval?>> _pending = {};

  Future<bool> start() async {
    available = debugSearch != null ||
        await _eng.start(hash: 48, threads: UciEngine.analysisThreads);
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
  final String why; // объяснение словами
  final String? bestUci;
  const MoveReview(this.ply, this.san, this.mark, this.loss, this.bestSan, this.to,
      [this.why = '', this.bestUci]);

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
  final isBest = uci == before.best ||
      (before.best.length >= 4 && uci.startsWith(before.best) && uci.length == 4);
  final loss = moveLoss(uci, before, after);
  final afterWp = bestWp - loss;
  // Ход из книги, но явно плохой (ловушка), «теорией» не называем.
  if (inBook && loss <= 10) return Mark.book;

  // Был форсированный мат, а после хода его нет.
  if (!isBest && before.cp >= 9000 && after.cp > -9000) {
    return Mark.miss;
  }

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
  LiveAnalysis({int engineId = 2, this.ms = 900}) : az = GameAnalyzer(engineId);
  final GameAnalyzer az;

  /// Время на позицию.
  final int ms;

  /// Оценки с точки зрения белых по номеру позиции (для графика).
  final Map<int, int> evals = {};
  bool on = false;
  bool starting = false;
  bool unavailable = false;
  int? whiteCp;
  String? bestUci; // лучший ход в текущей позиции
  final Map<int, MoveReview> reviews = {};
  int _gen = 0;
  List<String> _seen = const [];
  bool _disposed = false;

  Future<void> setOn(bool v, List<String> sans) async {
    on = v;
    if (v && !az.available && !unavailable) {
      starting = true;
      notifyListeners();
      final ok = await az.start();
      // Экран закрыли, пока движок запускался: не оставляем процесс висеть.
      if (_disposed) {
        await az.stop();
        return;
      }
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
    final moves = List.of(sans);
    final fens = fensFromSans(moves);
    final n = fens.length - 1;
    // Партия началась заново или пошла иначе: прежние оценки дальше не годятся.
    var same = 0;
    while (same < _seen.length && same < moves.length && _seen[same] == moves[same]) {
      same++;
    }
    _seen = moves;
    reviews.removeWhere((k, _) => k >= same);
    evals.removeWhere((k, _) => k > same);
    // Сначала два последних хода (их значки нужны сразу), потом остальные.
    final order = [
      if (n >= 1) n - 1,
      if (n >= 2) n - 2,
      for (var p = 0; p < n - 2; p++) p,
    ];
    if (n == 0) {
      final e = await az.eval(fens[0], ms: ms);
      if (e == null || gen != _gen || _disposed) return;
      _setEval(0, fens[0], e, true);
    }
    final fresh = <int>{};
    for (final ply in order) {
      // Разобранные ходы не пересчитываем: иначе каждый ход дороже прошлого.
      if (reviews.containsKey(ply)) continue;
      final before = await az.eval(fens[ply], ms: ms);
      if (gen != _gen || _disposed || before == null) return;
      final after = await az.eval(fens[ply + 1], ms: ms);
      if (gen != _gen || _disposed || after == null) return;
      _setEval(ply, fens[ply], before, false);
      _setEval(ply + 1, fens[ply + 1], after, ply + 1 == n);
      _review(ply, moves, fens, before, after);
      fresh.add(ply);
      notifyListeners();
    }
    // Часть ходов разбиралась раньше предыдущих: пересчитываем их и следующие
    // по порядку, чтобы учесть ошибку соперника ходом раньше («упущено»).
    final again = {...fresh, for (final p in fresh) p + 1}.toList()..sort();
    for (final ply in again) {
      if (!reviews.containsKey(ply)) continue;
      final before = az.cache[fens[ply]], after = az.cache[fens[ply + 1]];
      if (before != null && after != null) {
        _review(ply, moves, fens, before, after);
      }
    }
    if (fresh.isNotEmpty) notifyListeners();
  }

  void _setEval(int i, String fen, PosEval e, bool current) {
    evals[i] = GameAnalyzer.whiteCp(fen, e);
    if (current) {
      whiteCp = evals[i];
      bestUci = e.best.isEmpty ? null : e.best;
      notifyListeners();
    }
  }

  void _review(int ply, List<String> sans, List<String> fens, PosEval before,
      PosEval after) {
    final pos = ch.Chess.fromFEN(fens[ply]);
    final mv = moveFromSan(pos, sans[ply]);
    if (mv == null) return;
    String? prevTo;
    if (ply > 0) {
      final pp = ch.Chess.fromFEN(fens[ply - 1]);
      prevTo = moveFromSan(pp, sans[ply - 1])?.toAlgebraic;
    }
    final mark = classifyMove(
      pos: pos,
      move: mv,
      before: before,
      after: after,
      inBook: ply < 24 && OpeningBook.has(fens[ply + 1]),
      prevOppMark: reviews[ply - 1]?.mark,
      prevTo: prevTo,
    );
    final uci =
        '${mv.fromAlgebraic}${mv.toAlgebraic}${mv.promotion?.name ?? ''}';
    final bm = moveFromUci(pos, before.best);
    final bs = bm == null ? null : pos.move_to_san(bm);
    // Для ходов известных линий есть объяснение, написанное вручную.
    final known = Explain.of(sans, ply);
    final auto = explainMove(
        pos: pos, move: mv, mark: mark, before: before, after: after);
    final why = known == null
        ? auto
        : (isBad(mark) ? '$known $auto' : known);
    reviews[ply] = MoveReview(ply, sans[ply], mark, moveLoss(uci, before, after),
        bs, mv.toAlgebraic, why, before.best.isEmpty ? null : before.best);
  }

  /// Средняя точность стороны по разобранным ходам, 0–100.
  double? accuracy(bool white) {
    final xs = [
      for (final r in reviews.values)
        if (r.ply.isEven == white) moveAccuracy(r.loss)
    ];
    if (xs.isEmpty) return null;
    // Как у крупных сайтов: среднее и среднее гармоническое, чтобы один зевок
    // не растворялся в десятках простых ходов.
    final mean = xs.reduce((a, b) => a + b) / xs.length;
    final harm = xs.length / xs.fold(0.0, (s, x) => s + 1 / math.max(x, 1.0));
    return (mean + harm) / 2;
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
