import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/lines.dart';

class LineProgress {
  int streak = 0; // чистых проходов подряд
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
        cleanTotal = j['c'] ?? 0,
        fails = j['f'] ?? 0,
        hints = j['h'] ?? 0,
        learned = j['l'] ?? false,
        runs = j['r'] ?? 0,
        step = j['t'] ?? 0,
        due = j['d'] ?? 0;

  Map<String, dynamic> toJson() => {
        's': streak,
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
    }
    notifyListeners();
  }

  LineProgress of(String id) => _data.putIfAbsent(id, LineProgress.new);

  bool isLearned(String id) => _data[id]?.learned ?? false;
  int streakOf(String id) => _data[id]?.streak ?? 0;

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
  PassResult recordPass(String id, {required int mistakes, required int hints}) {
    final p = of(id);
    p.runs++;
    p.fails += mistakes;
    p.hints += hints;
    final due = p.learned && p.due <= _now;
    late PassResult res;
    if (hints > 0) {
      res = PassResult.hinted;
      p.streak = 0;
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
        p.streak++;
        if (p.streak >= goal) {
          p.learned = true;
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
