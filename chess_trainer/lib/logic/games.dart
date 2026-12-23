/// История партий и чтение PGN.
library;

import 'dart:convert';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'engine.dart' show moveFromSan;

/// Сыгранная или вставленная партия.
class SavedGame {
  final String id;
  final String title;
  final String result;
  final bool white; // за кого играл пользователь
  final List<String> sans;
  const SavedGame(
      {required this.id,
      required this.title,
      required this.sans,
      this.result = '',
      this.white = true});

  SavedGame.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        title = j['t'] as String? ?? 'Партия',
        result = j['r'] as String? ?? '',
        white = j['w'] as bool? ?? true,
        sans = (j['m'] as List).cast<String>().toList();

  Map<String, dynamic> toJson() =>
      {'id': id, 't': title, 'r': result, 'w': white, 'm': sans};

  static String newId() => '${DateTime.now().microsecondsSinceEpoch}';
}

/// Последние партии, новые сверху.
class GameStore extends ChangeNotifier {
  static const limit = 30;
  static const _key = 'games_v1';

  final List<SavedGame> games = [];
  SharedPreferences? _prefs;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    games.clear();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        for (final j in jsonDecode(raw) as List) {
          games.add(SavedGame.fromJson(j as Map<String, dynamic>));
        }
      } catch (_) {
        games.clear();
      }
    }
    notifyListeners();
  }

  /// Добавляет партию или обновляет партию с тем же id.
  void save(SavedGame g) {
    if (g.sans.isEmpty) return;
    games.removeWhere((x) => x.id == g.id);
    games.insert(
        0,
        SavedGame(
            id: g.id,
            title: g.title,
            result: g.result,
            white: g.white,
            sans: List.of(g.sans)));
    if (games.length > limit) games.removeRange(limit, games.length);
    _write();
  }

  void remove(String id) {
    games.removeWhere((x) => x.id == id);
    _write();
  }

  void _write() {
    _prefs?.setString(_key, jsonEncode([for (final g in games) g.toJson()]));
    notifyListeners();
  }
}

/// Читает PGN или просто список ходов. Метки, комментарии и варианты
/// пропускаются. Бросает [FormatException] с понятным текстом.
List<String> parseGameText(String text) {
  if (RegExp(r'\[\s*FEN\s', caseSensitive: false).hasMatch(text)) {
    throw const FormatException(
        'Партии с расставленной позиции пока не поддерживаются.');
  }
  var t = text
      .replaceAll(RegExp(r'\{[^}]*\}'), ' ')
      .replaceAll(RegExp(r'\[[^\]\n]*\]'), ' ')
      .replaceAll(RegExp(r';[^\n]*'), ' ');
  // Варианты в скобках бывают вложенными: убираем изнутри наружу.
  String prev;
  do {
    prev = t;
    t = t.replaceAll(RegExp(r'\([^()]*\)'), ' ');
  } while (t != prev);

  final g = ch.Chess();
  final sans = <String>[];
  for (var tok in t.split(RegExp(r'\s+'))) {
    tok = tok.replaceFirst(RegExp(r'^\d+\.+'), '');
    if (tok.isEmpty ||
        tok.startsWith(r'$') ||
        const ['1-0', '0-1', '1/2-1/2', '*', '...', 'e.p.'].contains(tok)) {
      continue;
    }
    final m = moveFromSan(
        g, tok.replaceAll('0-0-0', 'O-O-O').replaceAll('0-0', 'O-O'));
    if (m == null) {
      throw FormatException(
          'Не получается прочитать ход «$tok» (после ${sans.length} полуходов).');
    }
    sans.add(g.move_to_san(m));
    g.make_move(m);
  }
  if (sans.isEmpty) throw const FormatException('В тексте нет ходов.');
  return sans;
}
