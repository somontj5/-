/// Факты о ходе для комментария. Всё считают движок и правила шахмат;
/// языковая модель только пересказывает это словами.
library;

import 'package:chess/chess.dart' as ch;

import 'analysis.dart';
import 'coach.dart';
import 'engine.dart';

class MoveFacts {
  final String text;
  final Set<String> moves; // все ходы, которые можно называть
  final bool mate; // в фактах есть мат
  const MoveFacts(this.text, this.moves, this.mate);
}

/// Та же позиция, но ход передан другой стороне («а если пропустить ход?»).
/// null — нельзя: королю объявлен шах или партия окончена.
String? passFen(String fen) {
  final g = ch.Chess.fromFEN(fen);
  if (g.in_check || g.game_over) return null;
  final p = fen.split(' ');
  p[1] = p[1] == 'w' ? 'b' : 'w';
  p[3] = '-';
  return p.join(' ');
}

String sanKey(String san) =>
    san.replaceAll(RegExp(r'[+#!?]'), '').replaceAll('0', 'O');

const _names = {
  'k': 'король',
  'q': 'ферзь',
  'r': 'ладьи',
  'b': 'слоны',
  'n': 'кони',
  'p': 'пешки',
};

String _placement(ch.Chess g, bool white) {
  final by = <String, List<String>>{};
  for (var f = 0; f < 8; f++) {
    for (var r = 1; r <= 8; r++) {
      final sq = '${'abcdefgh'[f]}$r';
      final p = g.get(sq);
      if (p == null || (p.color == ch.Color.WHITE) != white) continue;
      (by[p.type.name] ??= []).add(sq);
    }
  }
  return [
    for (final e in _names.entries)
      if (by[e.key] != null) '${e.value}: ${by[e.key]!.join(', ')}',
  ].join('; ');
}

String _side(ch.Chess g) => g.turn == ch.Color.WHITE ? 'белые' : 'чёрные';

/// Линия движка по ходам с пояснением, что делает каждый.
String _line(
  String fen,
  String pv,
  bool mover,
  Set<String> moves, {
  int plies = 10,
}) {
  final g = ch.Chess.fromFEN(fen);
  final start = materialDiff(g, mover);
  final out = <String>[];
  var n = 0;
  for (final u in pv.split(' ')) {
    final m = moveFromUci(g, u);
    if (m == null || n >= plies) break;
    final san = g.move_to_san(m);
    moves.add(sanKey(san));
    n++;
    out.add('  $n) ${_side(g)} $san — ${purpose(g, m)}');
    g.make_move(m);
  }
  if (out.isEmpty) return '';
  // В матовой линии материал ничего не объясняет.
  if (g.in_checkmate) return out.join('\n');
  final d = playPv(fen, pv, mover, plies: plies).material - start;
  final who = mover ? 'белых' : 'чёрных';
  out.add(
    '  Изменение материала у $who в этой линии (пешка = 1): '
    '${d == 0
        ? 'нет'
        : d > 0
        ? '+$d'
        : '$d'}',
  );
  return out.join('\n');
}

String _chance(double white) => '${white.round()}%';

MoveFacts buildFacts({
  required List<String> sans,
  required MoveReview review,
  required PosEval before,
  required PosEval after,
  PosEval? passBefore, // что сделал бы соперник, если пропустить ход
  PosEval? passAfter, // чем ходивший грозит следующим ходом
}) {
  final ply = review.ply;
  final fens = fensFromSans(sans);
  final pos = ch.Chess.fromFEN(fens[ply]);
  final move = moveFromSan(pos, sans[ply])!;
  final white = pos.turn == ch.Color.WHITE;
  final me = white ? 'белые' : 'чёрные';
  final opp = white ? 'чёрные' : 'белые';
  final played = pos.move_to_san(move);
  final moves = <String>{sanKey(played)};
  final history = <String>[
    for (var i = 0; i < ply; i++)
      i.isEven ? '${i ~/ 2 + 1}. ${sans[i]}' : sans[i],
  ];
  moves.addAll(sans.take(ply + 1).map(sanKey));

  final uci =
      '${move.fromAlgebraic}${move.toAlgebraic}${move.promotion?.name ?? ''}';
  final wpBefore = winPct(before.cp);
  final wpAfter = wpBefore - moveLoss(uci, before, after);
  final piece = pos.get(move.fromAlgebraic)!.type.name;
  const one = {
    'k': 'король',
    'q': 'ферзь',
    'r': 'ладья',
    'b': 'слон',
    'n': 'конь',
    'p': 'пешка',
  };

  final b = StringBuffer()
    ..writeln('Ходы до этого: ${history.isEmpty ? 'нет' : history.join(' ')}')
    ..writeln('Позиция до хода. Белые — ${_placement(pos, true)}.')
    ..writeln('Чёрные — ${_placement(pos, false)}.')
    ..writeln()
    ..writeln(
      'РАЗБИРАЕМЫЙ ХОД: $me играют $played '
      '(${one[piece]} ${move.fromAlgebraic} → ${move.toAlgebraic}).',
    )
    ..writeln('Оценка хода движком: «${markWord(review.mark)}».')
    ..writeln(
      'Шансы ($me): до хода ${_chance(wpBefore)}, '
      'после хода ${_chance(wpAfter)}.',
    )
    ..writeln('Что делает ход: ${purpose(pos, move)}');

  final ma = mateIn(after.cp), mb = mateIn(before.cp);
  if (ma != null && ma > 0) b.writeln('После хода $opp ставят мат в $ma.');
  if (mb != null && mb > 0) b.writeln('До хода у стороны $me был мат в $mb.');

  final next = ch.Chess.fromFEN(pos.fen)..make_move(move);
  if (next.in_checkmate) b.writeln('Этот ход ставит мат.');
  if (after.lines.isNotEmpty) {
    b
      ..writeln()
      ..writeln('ЧТО БУДЕТ ПОСЛЕ ХОДА (лучшая игра обеих сторон):')
      ..writeln(_line(next.fen, after.lines.first.pv, white, moves));
  }

  final bm = moveFromUci(pos, before.best);
  var positional = false;
  if (bm != null &&
      before.best != uci &&
      wpBefore - wpAfter >= 10 &&
      after.lines.isNotEmpty &&
      before.lines.isNotEmpty) {
    int gain(String fen, String pv) =>
        playPv(fen, pv, white, plies: 10).material -
        materialDiff(ch.Chess.fromFEN(fen), white);
    final next = ch.Chess.fromFEN(pos.fen)..make_move(move);
    // Сделанный ход добавляет и то, что сам взял.
    final playedGain =
        materialDiff(next, white) -
        materialDiff(pos, white) +
        gain(next.fen, after.lines.first.pv);
    positional = playedGain >= gain(pos.fen, before.lines.first.pv);
  }
  if (bm != null && before.best != uci) {
    final best = pos.move_to_san(bm);
    b
      ..writeln()
      ..writeln('ЛУЧШИЙ ХОД БЫЛ $best: ${purpose(pos, bm)}')
      ..writeln('Линия после него:')
      ..writeln(
        _line(
          pos.fen,
          before.lines.isEmpty ? before.best : before.lines.first.pv,
          white,
          moves,
        ),
      );
  } else if (before.lines.length > 1) {
    final l = before.lines[1];
    final m2 = moveFromUci(pos, l.best);
    if (m2 != null) {
      b
        ..writeln()
        ..writeln(
          'Это лучший ход. Следующий по силе — ${pos.move_to_san(m2)} '
          '(шансы ${_chance(winPct(l.cp))}), его линия:',
        )
        ..writeln(_line(pos.fen, l.pv, white, moves, plies: 6));
    }
  }

  if (positional) {
    b
      ..writeln()
      ..writeln(
        'ВАЖНО: в этих линиях разница между ходами НЕ в материале. '
        'Она в позиции: активность фигур и безопасность королей. '
        'Не объясняй оценку подсчётом материала.',
      );
  }

  final pass = passFen(fens[ply]);
  if (pass != null && passBefore != null && passBefore.lines.isNotEmpty) {
    // Шансы соперника, если бы ему подарили ход, против обычных.
    final gain = winPct(passBefore.cp) - (100 - wpBefore);
    final g = ch.Chess.fromFEN(pass);
    final t = moveFromUci(g, passBefore.best);
    if (t != null && gain >= 10) {
      final still = after.lines.take(2).any((l) => l.best == passBefore.best);
      b
        ..writeln()
        ..writeln(
          'ЧТО ГРОЗИЛО: если бы $me не отвечали на это (пропустили ход), '
          '$opp могли бы так:',
        )
        ..writeln(
          _line(pass, passBefore.lines.first.pv, white, moves, plies: 6),
        )
        ..writeln(
          still
              ? 'Сделанный ход эту угрозу НЕ убрал.'
              : 'После сделанного хода эта идея соперника уже не лучшая.',
        );
    }
  }

  // Если ходившему ставят мат, его собственные угрозы уже не важны.
  final passN = ma != null && ma > 0 ? null : passFen(next.fen);
  if (passN != null && passAfter != null && passAfter.lines.isNotEmpty) {
    final gain = winPct(passAfter.cp) - wpAfter;
    final g = ch.Chess.fromFEN(passN);
    // Угроза без мата и выигрыша материала только путает комментарий.
    final pv = passAfter.lines.first.pv;
    final wins =
        (mateIn(passAfter.cp) ?? 0) > 0 ||
        playPv(passN, pv, white, plies: 5).material > materialDiff(g, white);
    if (moveFromUci(g, passAfter.best) != null && gain >= 10 && wins) {
      b
        ..writeln()
        ..writeln(
          'ЧЕМ ГРОЗИТ ХОД: если $opp не отреагируют, $me дальше играют:',
        )
        ..writeln(_line(passN, pv, white, moves, plies: 5));
    }
  }

  final text = b.toString();
  return MoveFacts(
    text,
    moves,
    RegExp(r'мат в \d|— Мат\.|ставит мат').hasMatch(text),
  );
}
