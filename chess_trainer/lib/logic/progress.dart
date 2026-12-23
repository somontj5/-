import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/lines.dart';

class LineProgress {
  /// Чистых проходов подряд для каждого пути отдельно (главный, боковые).
  List<int> streaks = [];
  int streak = 0; // серия самого продвинутого недоученного пути
  int cleanTotal = 0;
  int fails = 0; // всего неверных ходов
  int hints = 0;
  bool learned = false;
  int runs = 0; // сколько проходов завершено (выбирает ветку соперника)
  int step = 0; // ступень интервального повторения
  int due = 0; // когда повторять (мс с 1970)

  LineProgress();

  LineProgress.fromJson(Map<String, dynamic> j)
      : streak = j['s'] ?? 0,
        streaks = ((j['ps'] as List?) ?? const []).map((e) => e as int).toList(),
        cleanTotal = j['c'] ?? 0,
        fails = j['f'] ?? 0,
        hints = j['h'] ?? 0,
        learned = j['l'] ?? false,
        runs = j['r'] ?? 0,
        step = j['t'] ?? 0,
        due = j['d'] ?? 0;

  Map<String, dynamic> toJson() => {
        's': streak,
        'ps': streaks,
        'c': cleanTotal,
        'f': fails,
        'h': hints,
        'l': learned,
        'r': runs,
        't': step,
        'd': due,
      };
}

enum PassResult { clean, withMistakes, hinted }

class Progress extends ChangeNotifier {
  /// Чистых проходов подряд, чтобы линия считалась выученной.
  static const goal = 3;

  /// Интервалы повторения в днях.
  static const intervals = [1, 3, 7, 16, 35, 90];

  final DateTime Function() clock;
  Progress({DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  final Map<String, LineProgress> _data = {};
  SharedPreferences? _prefs;

  int get _now => clock().millisecondsSinceEpoch;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs!.getString('progress_v1');
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        m.forEach((k, v) => _data[k] = LineProgress.fromJson(v));
      } catch (_) {
        _data.clear();
      }
      // 1.7: из королевского гамбита убран путь 3...Be7 (его нет в архиве).
      final kg = _data['o_w_kg'];
      if (kg != null && kg.streaks.length == 3) kg.streaks.removeAt(1);
    }
    notifyListeners();
  }

  LineProgress of(String id) => _data.putIfAbsent(id, LineProgress.new);

  bool isLearned(String id) => _data[id]?.learned ?? false;

  /// Число путей линии, которые нужно выучить (главный + боковые).
  int pathCount(String id) {
    for (final l in allLines) {
      if (l.id == id) return l.paths.length;
    }
    return 1;
  }

  /// Чистых проходов подряд по пути [path] (не больше [goal]).
  int streakOfPath(String id, int path) {
    final p = _data[id];
    if (p == null) return 0;
    if (p.learned) return goal;
    return path < p.streaks.length ? p.streaks[path].clamp(0, goal) : 0;
  }

  /// Серия самого продвинутого из недоученных путей.
  int streakOf(String id) {
    var best = 0;
    for (var i = 0; i < pathCount(id); i++) {
      final v = streakOfPath(id, i);
      if (v < goal && v > best) best = v;
    }
    return best;
  }

  bool pathDone(String id, int path) => streakOfPath(id, path) >= goal;

  /// Звёзды линии: по [goal] на каждый путь.
  int starsOf(String id) {
    var t = 0;
    for (var i = 0; i < pathCount(id); i++) {
      t += streakOfPath(id, i);
    }
    return t;
  }

  int totalStars(String id) => pathCount(id) * goal;

  /// Путь для следующего прохода: недоученный с лучшей серией; если всё
  /// выучено — по кругу (повторение).
  int nextPath(String id) {
    final n = pathCount(id);
    var best = -1, bestS = -1;
    for (var i = 0; i < n; i++) {
      final v = streakOfPath(id, i);
      if (v < goal && v > bestS) {
        best = i;
        bestS = v;
      }
    }
    if (best >= 0) return best;
    return (_data[id]?.runs ?? 0) % n;
  }

  /// Ловушка открыта, если у неё нет дебюта-родителя или хоть один выучен.
  bool isUnlocked(OpeningLine l) =>
      l.parents.isEmpty || l.parents.any(isLearned);

  List<OpeningLine> unlockedBy(String openingId) =>
      allLines.where((l) => l.parents.contains(openingId)).toList();

  bool isDue(String id) {
    final p = _data[id];
    return p != null && p.learned && p.due <= _now;
  }

  /// Дней до повторения (0 — пора).
  int daysLeft(String id) {
    final p = _data[id];
    if (p == null || !p.learned) return 0;
    final ms = p.due - _now;
    return ms <= 0 ? 0 : (ms / 86400000).ceil();
  }

  List<OpeningLine> get dueLines =>
      allLines.where((l) => isUnlocked(l) && isDue(l.id)).toList();

  int get learnedCount => allLines.where((l) => isLearned(l.id)).length;
  int learnedOf(LineKind k) =>
      allLines.where((l) => l.kind == k && isLearned(l.id)).length;

  /// Проход линии до конца. Подсказки — проход не засчитан.
  /// Неверные ходы линию не сбрасывают, но чистой серии не дают.
  PassResult recordPass(String id,
      {int path = 0, required int mistakes, required int hints}) {
    final p = of(id);
    final n = pathCount(id);
    if (p.streaks.length < n) {
      p.streaks = [...p.streaks, ...List.filled(n - p.streaks.length, 0)];
    }
    p.runs++;
    p.fails += mistakes;
    p.hints += hints;
    final due = p.learned && p.due <= _now;
    late PassResult res;
    if (hints > 0) {
      res = PassResult.hinted;
      if (!p.learned && path < n) p.streaks[path] = 0;
      p.streak = streakOf(id);
      if (due) {
        p.step = p.step > 1 ? p.step - 2 : 0;
        p.due = _now + 86400000;
      }
    } else if (mistakes > 0) {
      res = PassResult.withMistakes;
      if (due) {
        p.step = p.step > 0 ? p.step - 1 : 0;
        p.due = _now + 86400000;
      }
    } else {
      res = PassResult.clean;
      p.cleanTotal++;
      if (!p.learned) {
        if (path < n && p.streaks[path] < goal) p.streaks[path]++;
        p.streak = streakOf(id);
        if (List.generate(n, (i) => p.streaks[i]).every((e) => e >= goal)) {
          p.learned = true;
          p.streaks = List.filled(n, goal);
          p.step = 0;
          p.due = _now + intervals[0] * 86400000;
        }
      } else if (due) {
        p.step = (p.step + 1).clamp(0, intervals.length - 1);
        p.due = _now + intervals[p.step] * 86400000;
      }
    }
    _save();
    return res;
  }

  void reset() {
    _data.clear();
    _save();
  }

  void _save() {
    _prefs?.setString('progress_v1',
        jsonEncode(_data.map((k, v) => MapEntry(k, v.toJson()))));
    notifyListeners();
  }
}
