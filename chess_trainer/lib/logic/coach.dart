/// «Тренер»: словами объясняет ход по позиции и линиям движка.
library;

import 'package:chess/chess.dart' as ch;

import 'analysis.dart';

const _acc = {'p': 'пешку', 'n': 'коня', 'b': 'слона', 'r': 'ладью', 'q': 'ферзя', 'k': 'короля'};
const _ins = {'p': 'пешкой', 'n': 'конём', 'b': 'слоном', 'r': 'ладьёй', 'q': 'ферзём', 'k': 'королём'};
const _val = {'p': 1, 'n': 3, 'b': 3, 'r': 5, 'q': 9, 'k': 100};

String _gainWord(int d) => switch (d) {
      1 => 'пешку',
      2 => 'качество или две пешки',
      3 || 4 => 'фигуру',
      5 || 6 => 'ладью',
      _ => d >= 8 ? 'ферзя' : 'много материала',
    };

/// Мат в N ходов по оценке движка (null — мата нет). N < 0 — мат нам.
int? mateIn(int cp) {
  if (cp >= 9000) return 10000 - cp;
  if (cp <= -9000) return -(10000 + cp);
  return null;
}

/// Прогоняет начало линии движка и возвращает (запись SAN, итоговый баланс
/// материала стороны [white]). Считаем только до конца серии разменов.
({List<String> sans, int material}) playPv(String fen, String pv, bool white,
    {int plies = 6}) {
  final g = ch.Chess.fromFEN(fen);
  final sans = <String>[];
  final balance = <int>[materialDiff(g, white)];
  final noisy = <bool>[];
  for (final u in pv.split(' ').take(plies + 2)) {
    final m = moveFromUci(g, u);
    if (m == null) break;
    final san = g.move_to_san(m);
    sans.add(san);
    g.make_move(m);
    balance.add(materialDiff(g, white));
    noisy.add(san.contains('x') || san.contains('='));
  }
  var n = sans.length < plies ? sans.length : plies;
  // Не обрываем счёт посреди размена.
  while (n < sans.length && noisy[n]) {
    n++;
  }
  return (sans: sans.take(n).toList(), material: balance[n]);
}

/// Фигуры соперника, которым ход создал угрозу (дороже нападающего или без
/// защиты).
List<String> _threats(ch.Chess after, String from) {
  final parts = after.fen.split(' ');
  parts[1] = parts[1] == 'w' ? 'b' : 'w';
  parts[3] = '-';
  final res = <String>[];
  try {
    // Без проверки: после шаха «чужой король под боем», это нормально.
    final g = ch.Chess.fromFEN(parts.join(' '), check_validity: false);
    final me = g.get(from);
    if (me == null) return res;
    for (final m in g.generate_moves({'square': from})) {
      final t = g.get(m.toAlgebraic);
      if (t == null || t.type.name == 'k') continue;
      g.make_move(m);
      final defended =
          g.generate_moves().any((r) => r.toAlgebraic == m.toAlgebraic);
      g.undo_move();
      if (!defended || _val[t.type.name]! > _val[me.type.name]!) {
        final w = _acc[t.type.name]!;
        if (!res.contains(w)) res.add(w);
      }
    }
  } catch (_) {}
  return res;
}

/// Ходы стороны [white] в позиции [fen], как если бы сейчас была её очередь.
ch.Chess _asSide(String fen, bool white) {
  final parts = fen.split(' ');
  parts[1] = white ? 'w' : 'b';
  parts[3] = '-';
  return ch.Chess.fromFEN(parts.join(' '), check_validity: false);
}

/// Бьёт ли сторона [white] клетку [sq], занятую фигурой другой стороны.
int _attackers(String fen, String sq, bool white) =>
    _asSide(fen, white).generate_moves().where((m) => m.toAlgebraic == sq).length;

/// Сколько фигур стороны [white] защищает свою клетку [sq].
int _defenders(String fen, String sq, bool white) {
  final g = _asSide(fen, white);
  // Подменяем защищаемую фигуру чужой пешкой и смотрим, кто может её взять.
  g.remove(sq);
  g.put(ch.Piece(ch.PieceType.PAWN, white ? ch.Color.BLACK : ch.Color.WHITE), sq);
  return g.generate_moves().where((m) => m.toAlgebraic == sq).length;
}

/// Смысл тихого хода: уход из-под удара, защита, открытая дорога.
String _quiet(ch.Chess pos, ch.Move move, String piece) {
  final white = pos.turn == ch.Color.WHITE;
  final from = move.fromAlgebraic, to = move.toAlgebraic;
  final after = ch.Chess.fromFEN(pos.fen)..make_move(move);
  final home = from.endsWith(white ? '1' : '8');

  if (piece != 'p' &&
      _attackers(pos.fen, from, !white) > 0 &&
      _attackers(after.fen, to, !white) == 0) {
    return 'уводит ${_acc[piece]} из-под удара';
  }
  // Защищает свою фигуру, которую бьют.
  for (var f = 0; f < 8; f++) {
    for (var r = 1; r <= 8; r++) {
      final sq = '${'abcdefgh'[f]}$r';
      if (sq == to || sq == from) continue;
      final p = after.get(sq);
      if (p == null || (p.color == ch.Color.WHITE) != white) continue;
      if (p.type.name == 'k' || _attackers(after.fen, sq, !white) == 0) continue;
      if (_defenders(after.fen, sq, white) > _defenders(pos.fen, sq, white)) {
        return 'защищает ${_acc[p.type.name]} на $sq';
      }
    }
  }
  if ((piece == 'n' || piece == 'b') && home) return 'развивает ${_acc[piece]}';
  if (piece == 'p') {
    if (const ['d4', 'e4', 'd5', 'e5'].contains(to)) {
      return 'занимает центр пешкой';
    }
    // Пешка освободила диагональ своему слону.
    final was = _asSide(pos.fen, white).generate_moves();
    final now = _asSide(after.fen, white).generate_moves();
    for (final m in now) {
      if (m.piece.name != 'b') continue;
      final sq = m.fromAlgebraic;
      if (!sq.endsWith(white ? '1' : '8')) continue;
      int count(List<ch.Move> l) => l.where((x) => x.fromAlgebraic == sq).length;
      if (count(now) > count(was)) return 'открывает дорогу слону $sq';
    }
    if (const ['c4', 'c5', 'f4', 'f5'].contains(to)) {
      return 'бьёт по центру с фланга';
    }
    return 'продвигает пешку на $to';
  }
  if (piece == 'r' && home) return 'переводит ладью на линию ${to[0]}';
  return 'переводит ${_acc[piece]} на $to';
}

/// Что даёт ход сам по себе: взятие, шах, развитие, угроза.
String purpose(ch.Chess pos, ch.Move move) {
  final g = ch.Chess.fromFEN(pos.fen);
  final piece = g.get(move.fromAlgebraic)!.type.name;
  final taken = g.get(move.toAlgebraic)?.type.name;
  final san = g.move_to_san(move);
  g.make_move(move);
  if (g.in_checkmate) return 'Мат.';
  final parts = <String>[];
  if (san.startsWith('O-O')) {
    parts.add('уводит короля в безопасность и вводит ладью в игру');
  } else if (taken != null) {
    parts.add('берёт ${_acc[taken]}');
  }
  if (san.contains('=')) parts.add('проводит пешку в новую фигуру');
  if (g.in_check) parts.add('даёт шах');
  final to = move.toAlgebraic;
  final threats = _threats(g, to);
  if (threats.isNotEmpty) parts.add('нападает на ${threats.join(' и ')}');
  if (parts.isEmpty) parts.add(_quiet(pos, move, piece));
  final t = parts.join(', ');
  return '${t[0].toUpperCase()}${t.substring(1)}.';
}

/// Почему ход получил такой класс. [before] — оценка до хода, [after] — после
/// (с точки зрения соперника).
String explainMove({
  required ch.Chess pos,
  required ch.Move move,
  required Mark mark,
  required PosEval before,
  required PosEval after,
}) {
  final white = pos.turn == ch.Color.WHITE;
  final played = pos.move_to_san(move);
  final bm = moveFromUci(pos, before.best);
  final best = bm == null ? null : pos.move_to_san(bm);

  if (!isBad(mark)) {
    final base = purpose(pos, move);
    return switch (mark) {
      Mark.brilliant => 'Жертва материала, которая окупается. $base',
      Mark.great => 'Единственный по-настоящему хороший ход здесь. $base',
      Mark.book => 'Известный дебютный ход. $base',
      _ => best != null && best != played && mark == Mark.good
          ? '$base Чуть точнее было $best.'
          : base,
    };
  }

  final out = <String>[];
  final opp = white ? 'чёрные' : 'белые';
  final me = white ? 'белые' : 'чёрные';
  final oppCap = white ? 'Чёрные' : 'Белые';
  final mb = mateIn(before.cp), ma = mateIn(after.cp);
  if (ma != null && ma > 0) {
    final line = after.lines.isEmpty ? '' : after.lines.first.pv;
    final f = ch.Chess.fromFEN(pos.fen)..make_move(move);
    final sans = playPv(f.fen, line, !white, plies: 1).sans;
    out.add('Теперь $opp ставят мат в $ma'
        '${sans.isEmpty ? '' : ', начиная с ${sans.first}'}.');
  } else {
    if (mb != null && mb > 0 && best != null) {
      out.add('Был мат в $mb: $best.');
    }
    final now = materialDiff(pos, white);
    if (after.lines.isNotEmpty) {
      final f = ch.Chess.fromFEN(pos.fen)..make_move(move);
      final r = playPv(f.fen, after.lines.first.pv, white);
      final lost = now - r.material;
      if (lost >= 1 && r.sans.isNotEmpty) {
        out.add('$oppCap отвечают ${r.sans.first}, и $me теряют в материале '
            '${lost > 1 ? 'примерно ' : ''}${_gainWord(lost)}'
            '${r.sans.length > 1 ? ' (${r.sans.join(' ')})' : ''}.');
      }
    }
    if (best != null && before.lines.isNotEmpty) {
      final r = playPv(pos.fen, before.lines.first.pv, white);
      final gain = r.material - now;
      if (gain >= 1 && mb == null) {
        out.add('Можно было выиграть ${_gainWord(gain)}: ${r.sans.join(' ')}.');
      }
    }
  }
  if (best != null && best != played) {
    final piece = pos.get(bm!.fromAlgebraic)!.type.name;
    final why = purpose(pos, bm);
    final how = best.startsWith('O-O') ? '' : ' (${_ins[piece]})';
    out.add('Лучше $best$how: ${why[0].toLowerCase()}${why.substring(1)}');
  }
  if (out.isEmpty) out.add('Ход заметно ухудшает позицию.');
  return out.join(' ');
}

/// Комментарий во время партии: что ход меняет и чего ждать дальше, без похвал.
String liveText({
  required ch.Chess pos, // позиция до хода
  required ch.Move move,
  required MoveReview review,
  required PosEval after,
  bool showReply = true, // false — не подсказывать тому, кто сейчас ходит
}) {
  // Для ошибок объяснение уже есть: чем накажут и что было лучше.
  if (isBad(review.mark)) return review.why;
  final next = ch.Chess.fromFEN(pos.fen)..make_move(move);
  if (next.in_checkmate) return 'Мат.';
  final out = <String>[];
  if (review.mark == Mark.book) {
    out.add(review.why);
  } else {
    out.add(purpose(pos, move));
    if (review.mark == Mark.brilliant) {
      out.add('Это жертва: материал вернётся позицией.');
    } else if (review.mark == Mark.great) {
      out.add('Остальные ходы здесь заметно хуже.');
    }
  }
  final mate = mateIn(after.cp);
  if (mate != null && mate < 0) out.add('Впереди мат в ${-mate}.');
  final reply = !showReply || after.lines.isEmpty
      ? null : moveFromUci(next, after.lines.first.pv.split(' ').first);
  if (reply != null) {
    final why = purpose(next, reply);
    out.add('Сильнейший ответ — ${next.move_to_san(reply)}: '
        '${why[0].toLowerCase()}${why.substring(1)}');
  }
  if (review.mark == Mark.good && review.bestSan != null && review.bestSan != review.san) {
    out.add('Точнее было ${review.bestSan}.');
  }
  return out.join(' ');
}
