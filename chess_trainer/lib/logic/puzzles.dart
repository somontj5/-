import 'dart:convert';
import 'dart:math';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';


/// Задача из базы Lichess (CC0): первый ход — ответ соперника, дальше ваши.
class Puzzle {
  final String id;
  final String fen;
  final List<String> moves;
  final int rating;
  final String theme;
  Puzzle(this.id, this.fen, this.moves, this.rating, this.theme);
}

const puzzleThemes = {
  'mate': 'Мат',
  'fork': 'Вилка',
  'pin': 'Связка',
  'hang': 'Зевок фигуры',
  'disc': 'Вскрытый шах',
  'sac': 'Жертва',
  'att': 'Атака на короля',
  'other': 'Разное',
};

/// Ход вида `e2e4` или `e7e8q`.
ch.Move? moveFromUci(ch.Chess g, String uci) {
  final from = uci.substring(0, 2), to = uci.substring(2, 4);
  final promo = uci.length > 4 ? uci[4] : null;
  for (final m in g.generate_moves({'square': from})) {
    if (m.toAlgebraic != to) continue;
    if (promo == null || m.promotion == null || m.promotion!.name == promo) {
      return m;
    }
  }
  return null;
}

class FailInfo {
  int step;
  int due;
  FailInfo(this.step, this.due);
}

class PuzzleStore extends ChangeNotifier {
  /// Через сколько дней вернётся нерешённая задача: завтра, потом реже.
  static const retryDays = [1, 3, 7, 14];

  final DateTime Function() clock;
  final Random _rnd;
  PuzzleStore({DateTime Function()? clock, Random? rnd})
      : clock = clock ?? DateTime.now,
        _rnd = rnd ?? Random();

  List<Puzzle> all = [];
  double rating = 1000;
  int solvedTotal = 0;
  int failedTotal = 0;
  final Set<String> solved = {};
  final Map<String, FailInfo> failed = {};
  SharedPreferences? _prefs;

  int get _now => clock().millisecondsSinceEpoch;

  static List<Puzzle> parse(String text) {
    final out = <Puzzle>[];
    for (final line in const LineSplitter().convert(text)) {
      final f = line.split('|');
      if (f.length < 5) continue;
      out.add(Puzzle(f[0], f[1], f[2].split(' '), int.tryParse(f[3]) ?? 1200, f[4]));
    }
    return out;
  }

  Future<void> load({String? text}) async {
    all = parse(text ?? await rootBundle.loadString('assets/puzzles.txt'));
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString('puzzles_v1');
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        rating = (j['r'] ?? 1000).toDouble();
        solvedTotal = j['st'] ?? 0;
        failedTotal = j['ft'] ?? 0;
        solved.addAll(List<String>.from(j['s'] ?? []));
        (j['f'] as Map<String, dynamic>? ?? {}).forEach(
            (k, v) => failed[k] = FailInfo(v['t'] ?? 0, v['d'] ?? 0));
      } catch (_) {}
    }
    notifyListeners();
  }

  int get shownRating => rating.round();

  int get dueCount => failed.values.where((f) => f.due <= _now).length;

  /// Следующая задача: сначала вернувшиеся нерешённые, потом по вашему рейтингу.
  Puzzle? next({String? theme, String? exclude}) {
    final byId = {for (final p in all) p.id: p};
    final due = failed.entries
        .where((e) => e.value.due <= _now && e.key != exclude && byId[e.key] != null)
        .where((e) => theme == null || byId[e.key]!.theme == theme)
        .toList()
      ..sort((a, b) => a.value.due.compareTo(b.value.due));
    if (due.isNotEmpty) return byId[due.first.key];

    List<Puzzle> pool(bool withTheme) => all
        .where((p) =>
            !solved.contains(p.id) &&
            !failed.containsKey(p.id) &&
            p.id != exclude &&
            (!withTheme || theme == null || p.theme == theme))
        .toList();
    var c = pool(true);
    if (c.isEmpty) c = pool(false);
    if (c.isEmpty) return null;
    Puzzle? best;
    var bestScore = 1e9;
    for (var i = 0; i < min(60, c.length); i++) {
      final p = c[_rnd.nextInt(c.length)];
      final s = (p.rating - rating).abs() + _rnd.nextDouble() * 40;
      if (s < bestScore) {
        bestScore = s;
        best = p;
      }
    }
    return best;
  }

  /// Результат задачи. Рейтинг меняется только за первую попытку:
  /// решили — задачи сложнее, ошиблись — легче.
  void record(Puzzle p, {required bool ok}) {
    final retry = failed.containsKey(p.id);
    if (!retry) {
      final e = 1 / (1 + pow(10, (p.rating - rating) / 400));
      rating += 24 * ((ok ? 1 : 0) - e);
      rating = rating.clamp(500, 2400).toDouble();
    }
    if (ok) {
      solved.add(p.id);
      failed.remove(p.id);
      if (!retry) solvedTotal++;
    } else {
      final f = failed[p.id];
      final step = f == null ? 0 : min(f.step + 1, retryDays.length - 1);
      failed[p.id] = FailInfo(step, _now + retryDays[step] * 86400000);
      if (f == null) failedTotal++;
    }
    _save();
  }

  void reset() {
    rating = 1000;
    solvedTotal = failedTotal = 0;
    solved.clear();
    failed.clear();
    _save();
  }

  void _save() {
    _prefs?.setString(
        'puzzles_v1',
        jsonEncode({
          'r': rating,
          'st': solvedTotal,
          'ft': failedTotal,
          's': solved.toList(),
          'f': failed.map((k, v) => MapEntry(k, {'t': v.step, 'd': v.due})),
        }));
    notifyListeners();
  }
}
