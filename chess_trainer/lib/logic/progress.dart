import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/lines.dart';

class LineProgress {
  /// Чистых проходов подряд (без ошибок и подсказок).
  int streak = 0;
  int cleanTotal = 0;
  int fails = 0;
  int hints = 0;

  /// Становится true, когда набрано нужное число проходов подряд.
  bool learned = false;

  LineProgress();

  LineProgress.fromJson(Map<String, dynamic> j)
      : streak = j['s'] ?? 0,
        cleanTotal = j['c'] ?? 0,
        fails = j['f'] ?? 0,
        hints = j['h'] ?? 0,
        learned = j['l'] ?? false;

  Map<String, dynamic> toJson() =>
      {'s': streak, 'c': cleanTotal, 'f': fails, 'h': hints, 'l': learned};
}

class Progress extends ChangeNotifier {
  /// Сколько чистых проходов подряд нужно, чтобы линия считалась выученной.
  static const goal = 3;

  final Map<String, LineProgress> _data = {};
  SharedPreferences? _prefs;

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

  int get learnedCount => allLines.where((l) => isLearned(l.id)).length;
  int learnedOf(LineKind k) =>
      allLines.where((l) => l.kind == k && isLearned(l.id)).length;
  int totalOf(LineKind k) => allLines.where((l) => l.kind == k).length;

  void recordClean(String id) {
    final p = of(id);
    p.streak++;
    p.cleanTotal++;
    if (p.streak >= goal) p.learned = true;
    _save();
  }

  /// Ошибка: серия обнуляется, линия начинается с нуля.
  void recordFail(String id) {
    final p = of(id);
    p.streak = 0;
    p.fails++;
    _save();
  }

  /// Подсказка тоже сбрасывает серию.
  void recordHint(String id) {
    final p = of(id);
    p.streak = 0;
    p.hints++;
    _save();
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
