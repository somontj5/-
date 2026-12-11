import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double kBoard = 1024;

/// Слово из списка HSK (с переводом).
class Word {
  Word({
    required this.id,
    required this.hanzi,
    required this.pinyin,
    required this.level,
    required this.ru,
    required this.en,
  }) {
    final buf = StringBuffer()
      ..write(hanzi)
      ..write(' ')
      ..write(pinyin.toLowerCase())
      ..write(' ')
      ..write(_stripTones(pinyin.toLowerCase()))
      ..write(' ')
      ..write(_stripTones(pinyin.toLowerCase()).replaceAll(' ', ''))
      ..write(' ')
      ..write(normalizeRu(ru.join(' ')))
      ..write(' ')
      ..write(en.join(' ').toLowerCase());
    search = buf.toString();
  }

  final int id;
  final String hanzi;
  final String pinyin;
  final int level;
  final List<String> ru;
  final List<String> en;
  late final String search;

  bool get hasRu => ru.isNotEmpty;
  String get gloss => ru.isNotEmpty ? ru.join('; ') : en.join('; ');

  static String normalizeRu(String s) => s.toLowerCase().replaceAll('ё', 'е');

  static const _tones = {
    'ā': 'a', 'á': 'a', 'ǎ': 'a', 'à': 'a',
    'ē': 'e', 'é': 'e', 'ě': 'e', 'è': 'e',
    'ī': 'i', 'í': 'i', 'ǐ': 'i', 'ì': 'i',
    'ō': 'o', 'ó': 'o', 'ǒ': 'o', 'ò': 'o',
    'ū': 'u', 'ú': 'u', 'ǔ': 'u', 'ù': 'u',
    'ǖ': 'u', 'ǘ': 'u', 'ǚ': 'u', 'ǜ': 'u', 'ü': 'u',
  };

  static String _stripTones(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      final c = String.fromCharCode(r);
      b.write(_tones[c] ?? c);
    }
    return b.toString();
  }
}

/// Иероглиф с данными о чертах.
class Hanzi {
  Hanzi({
    required this.ch,
    required this.level,
    required this.pinyin,
    required this.radical,
    required this.decomposition,
    required this.en,
    required this.ru,
    required this.strokeData,
    required this.medians,
  });

  final String ch;
  final int level;
  final List<String> pinyin;
  final String radical;
  final String decomposition;
  final String en;
  final List<String> ru;
  final List<String> strokeData;
  final List<List<Offset>> medians;

  List<Path>? _paths;

  int get strokeCount => strokeData.length;

  List<Path> get paths => _paths ??= strokeData.map(parseSvgPath).toList();

  String get pinyinText => pinyin.take(2).join(' / ');

  /// Компоненты иероглифа (из разложения), без самого иероглифа.
  List<String> get components {
    final out = <String>[];
    for (final r in decomposition.runes) {
      if (r >= 0x2FF0 && r <= 0x2FFB) continue;
      final c = String.fromCharCode(r);
      if (c == '？' || c == ch) continue;
      if (!out.contains(c)) out.add(c);
    }
    return out;
  }

  factory Hanzi.fromJson(String ch, Map<String, dynamic> j) {
    final med = (j['m'] as List).map<List<Offset>>((s) {
      return (s as List).map<Offset>((p) {
        final l = p as List;
        return Offset((l[0] as num).toDouble(), 900 - (l[1] as num).toDouble());
      }).toList();
    }).toList();
    return Hanzi(
      ch: ch,
      level: j['l'] as int,
      pinyin: (j['p'] as List).map((e) => e.toString()).toList(),
      radical: j['rad'] as String,
      decomposition: (j['dec'] ?? '') as String,
      en: (j['en'] ?? '') as String,
      ru: (j['ru'] as List).map((e) => e.toString()).toList(),
      strokeData: (j['s'] as List).map((e) => e.toString()).toList(),
      medians: med,
    );
  }
}

/// Разбор SVG-пути makemeahanzi (оси Y направлены вверх, сдвиг 900).
Path parseSvgPath(String d) {
  final path = Path();
  final tokens = d.trim().split(RegExp(r'\s+'));
  var i = 0;
  var cmd = '';
  double n() => double.parse(tokens[i++]);
  Offset pt() {
    final x = n();
    final y = n();
    return Offset(x, 900 - y);
  }

  final isCmd = RegExp(r'^[A-Za-z]$');
  while (i < tokens.length) {
    final t = tokens[i];
    if (isCmd.hasMatch(t)) {
      cmd = t;
      i++;
      if (cmd == 'Z' || cmd == 'z') path.close();
      continue;
    }
    switch (cmd) {
      case 'M':
        final p = pt();
        path.moveTo(p.dx, p.dy);
        cmd = 'L';
        break;
      case 'L':
        final p = pt();
        path.lineTo(p.dx, p.dy);
        break;
      case 'Q':
        final c = pt();
        final p = pt();
        path.quadraticBezierTo(c.dx, c.dy, p.dx, p.dy);
        break;
      case 'C':
        final c1 = pt();
        final c2 = pt();
        final p = pt();
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p.dx, p.dy);
        break;
      default:
        i++;
    }
  }
  return path;
}

/// Предложение из Tatoeba, разбитое на слова HSK.
class Sentence {
  Sentence(this.zh, this.tokens, this.ru);
  final String zh;
  final List<String> tokens;
  final String ru;
}

class PhraseTask {
  PhraseTask(this.sentence, this.bank, this.unknown);
  final Sentence sentence;

  /// Плитки для сборки (слова фразы + лишние), уже перемешаны.
  final List<String> bank;

  /// Слова фразы, которых нет среди выбранных/известных.
  final Set<String> unknown;
}

class AppState extends ChangeNotifier {
  AppState._(this._prefs);

  final SharedPreferences _prefs;
  late final List<Word> words;
  late final Map<String, Word> byHanzi;
  late final Map<String, Hanzi> chars;
  late final Map<String, String> radicals;
  late final List<Sentence> sentences;
  final Set<int> selected = {};
  final Set<int> known = {};

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = AppState._(prefs);
    final w = jsonDecode(await rootBundle.loadString('assets/data/words.json'))
        as List;
    s.words = w.map((e) {
      final m = e as Map<String, dynamic>;
      return Word(
        id: m['i'] as int,
        hanzi: m['h'] as String,
        pinyin: m['p'] as String,
        level: m['l'] as int,
        ru: (m['r'] as List).map((x) => x.toString()).toList(),
        en: (m['e'] as List).map((x) => x.toString()).toList(),
      );
    }).toList();
    s.byHanzi = {};
    for (final x in s.words) {
      s.byHanzi.putIfAbsent(x.hanzi, () => x);
    }
    final c = jsonDecode(await rootBundle.loadString('assets/data/chars.json'))
        as Map<String, dynamic>;
    s.chars = {
      for (final e in c.entries)
        e.key: Hanzi.fromJson(e.key, e.value as Map<String, dynamic>)
    };
    final r = jsonDecode(await rootBundle.loadString('assets/data/radicals.json'))
        as Map<String, dynamic>;
    s.radicals = r.map((k, v) => MapEntry(k, v.toString()));
    final sj = jsonDecode(await rootBundle.loadString('assets/data/sent.json'))
        as List;
    s.sentences = sj.map((e) {
      final m = e as Map<String, dynamic>;
      return Sentence(m['z'] as String,
          (m['t'] as List).map((x) => x.toString()).toList(), m['r'] as String);
    }).toList();
    s.selected
        .addAll((prefs.getStringList('selected') ?? []).map(int.parse));
    s.known.addAll((prefs.getStringList('known') ?? []).map(int.parse));
    s.selected.removeAll(s.known);
    return s;
  }

  void _save() {
    _prefs.setStringList('selected', selected.map((e) => '$e').toList());
    _prefs.setStringList('known', known.map((e) => '$e').toList());
  }

  void toggle(Word w) {
    if (!selected.add(w.id)) {
      selected.remove(w.id);
    } else {
      known.remove(w.id);
    }
    _save();
    notifyListeners();
  }

  void toggleKnown(Word w) {
    if (!known.add(w.id)) {
      known.remove(w.id);
    } else {
      selected.remove(w.id);
    }
    _save();
    notifyListeners();
  }

  void selectAll(Iterable<Word> ws) {
    for (final w in ws) {
      if (!known.contains(w.id)) selected.add(w.id);
    }
    _save();
    notifyListeners();
  }

  void markKnown(Iterable<Word> ws) {
    for (final w in ws) {
      known.add(w.id);
      selected.remove(w.id);
    }
    _save();
    notifyListeners();
  }

  void clearSelection() {
    selected.clear();
    _save();
    notifyListeners();
  }

  void resetKnown() {
    known.clear();
    _save();
    notifyListeners();
  }

  /// Сессия пройдена: выбранные слова переходят в «знаю».
  int finishSession() {
    final n = selected.length;
    known.addAll(selected);
    selected.clear();
    _save();
    notifyListeners();
    return n;
  }

  List<Word> get selectedWords =>
      words.where((w) => selected.contains(w.id)).toList();

  List<Word> get knownWords =>
      words.where((w) => known.contains(w.id)).toList();

  /// Уникальные иероглифы выбранных слов в порядке появления.
  List<Hanzi> practiceChars() {
    final seen = <String>{};
    final out = <Hanzi>[];
    for (final w in selectedWords) {
      for (final r in w.hanzi.runes) {
        final c = String.fromCharCode(r);
        final h = chars[c];
        if (h != null && seen.add(c)) out.add(h);
      }
    }
    return out;
  }

  /// Перевод для иероглифа: свой, либо из выбранного слова.
  Map<String, String> glossFor(List<Hanzi> list) {
    final sel = selectedWords;
    final out = <String, String>{};
    for (final h in list) {
      if (h.ru.isNotEmpty) {
        out[h.ch] = h.ru.join('; ');
        continue;
      }
      Word? src;
      for (final w in sel) {
        if (w.hanzi.contains(h.ch)) {
          src = w;
          break;
        }
      }
      if (src == null) {
        out[h.ch] = h.en;
      } else if (src.hanzi == h.ch) {
        out[h.ch] = src.gloss;
      } else {
        out[h.ch] = 'в слове ${src.hanzi}: ${src.gloss}';
      }
    }
    return out;
  }

  /// Подбор фраз: сначала те, где все слова выбраны или уже известны,
  /// и есть хотя бы одно новое слово; затем более мягкие варианты.
  List<PhraseTask> pickPhrases({int count = 5}) {
    final sel = selectedWords.map((w) => w.hanzi).toSet();
    final kn = knownWords.map((w) => w.hanzi).toSet();
    final pool = {...sel, ...kn};
    final rnd = math.Random();
    final scored = <(int, Sentence, Set<String>)>[];
    for (final st in sentences) {
      final unknown = st.tokens.where((t) => !pool.contains(t)).toSet();
      final nNew = st.tokens.where(sel.contains).length;
      final nOld = st.tokens.where((t) => kn.contains(t) && !sel.contains(t)).length;
      if (nNew == 0 && nOld == 0) continue;
      int tier;
      if (unknown.isEmpty && nNew > 0) {
        tier = 0;
      } else if (unknown.isEmpty) {
        tier = 2;
      } else if (unknown.length <= 1 && nNew > 0) {
        tier = 1;
      } else if (unknown.length <= 1) {
        tier = 3;
      } else {
        continue;
      }
      // чем больше известных/новых слов, тем лучше; чуть случайности
      final score = tier * 1000 - (nNew * 20 + nOld * 8) * 1 + rnd.nextInt(60);
      scored.add((score, st, unknown));
    }
    scored.sort((a, b) => a.$1.compareTo(b.$1));
    final out = <PhraseTask>[];
    final usedNew = <String>{};
    // сначала разные новые слова, потом остальное
    final rest = <(int, Sentence, Set<String>)>[];
    for (final e in scored) {
      final fresh = e.$2.tokens.where(sel.contains).where((t) => !usedNew.contains(t));
      if (out.length < count && (fresh.isNotEmpty || sel.isEmpty)) {
        usedNew.addAll(e.$2.tokens.where(sel.contains));
        out.add(_task(e.$2, e.$3, pool, rnd));
      } else {
        rest.add(e);
      }
    }
    for (final e in rest) {
      if (out.length >= count) break;
      out.add(_task(e.$2, e.$3, pool, rnd));
    }
    out.shuffle(rnd);
    return out;
  }

  PhraseTask _task(Sentence st, Set<String> unknown, Set<String> pool,
      math.Random rnd) {
    final bank = [...st.tokens];
    final cand = pool.where((w) => !st.tokens.contains(w)).toList()..shuffle(rnd);
    final extra = bank.length <= 3 ? 2 : 3;
    bank.addAll(cand.take(extra));
    bank.shuffle(rnd);
    return PhraseTask(st, bank, unknown);
  }
}
