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
    'ā': 'a',
    'á': 'a',
    'ǎ': 'a',
    'à': 'a',
    'ē': 'e',
    'é': 'e',
    'ě': 'e',
    'è': 'e',
    'ī': 'i',
    'í': 'i',
    'ǐ': 'i',
    'ì': 'i',
    'ō': 'o',
    'ó': 'o',
    'ǒ': 'o',
    'ò': 'o',
    'ū': 'u',
    'ú': 'u',
    'ǔ': 'u',
    'ù': 'u',
    'ǖ': 'u',
    'ǘ': 'u',
    'ǚ': 'u',
    'ǜ': 'u',
    'ü': 'u',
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

/// Предложение из Tatoeba: китайский текст, перевод и список иероглифов
/// (без знаков препинания) в порядке написания.
class Sentence {
  Sentence(this.zh, this.ru) : chars = _hanOnly(zh);
  final String zh;
  final String ru;
  final List<String> chars;

  static List<String> _hanOnly(String s) => [
    for (final r in s.runes)
      if (r >= 0x4E00 && r <= 0x9FFF) String.fromCharCode(r),
  ];
}

class PhraseTask {
  PhraseTask(this.sentence, this.bank);
  final Sentence sentence;

  /// Набор иероглифов для подсказки: иероглифы фразы и несколько лишних,
  /// перемешано. Порядок фразы по нему не угадать.
  final List<String> bank;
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
    final w =
        jsonDecode(await rootBundle.loadString('assets/data/words.json'))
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
    final c =
        jsonDecode(await rootBundle.loadString('assets/data/chars.json'))
            as Map<String, dynamic>;
    s.chars = {
      for (final e in c.entries)
        e.key: Hanzi.fromJson(e.key, e.value as Map<String, dynamic>),
    };
    final r =
        jsonDecode(await rootBundle.loadString('assets/data/radicals.json'))
            as Map<String, dynamic>;
    s.radicals = r.map((k, v) => MapEntry(k, v.toString()));
    final sj =
        jsonDecode(await rootBundle.loadString('assets/data/sent.json'))
            as List;
    s.sentences = sj.map((e) {
      final m = e as Map<String, dynamic>;
      return Sentence(m['z'] as String, m['r'] as String);
    }).toList();
    s.selected.addAll((prefs.getStringList('selected') ?? []).map(int.parse));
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

  /// Выбранные слова для письма: каждое слово — одна единица (電影 пишется
  /// целиком, а не как два разрозненных иероглифа). Повторы убраны.
  List<Word> practiceWords() {
    final seen = <String>{};
    return [
      for (final w in selectedWords)
        if (w.hanzi.runes.every(
              (r) => chars.containsKey(String.fromCharCode(r)),
            ) &&
            seen.add(w.hanzi))
          w,
    ];
  }

  /// Примеры употребления: фразы корпуса, где встречается слово. Сначала
  /// короткие и простые.
  List<Sentence> examplesFor(String hanzi) {
    final out = [
      for (final s in sentences)
        if (s.zh.contains(hanzi)) s,
    ];
    out.sort((a, b) => a.zh.length.compareTo(b.zh.length));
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

  /// Все иероглифы, которые пользователь учит или уже знает.
  Set<String> get poolChars {
    final out = <String>{};
    for (final w in words) {
      if (selected.contains(w.id) || known.contains(w.id)) {
        for (final r in w.hanzi.runes) {
          final c = String.fromCharCode(r);
          if (chars.containsKey(c)) out.add(c);
        }
      }
    }
    return out;
  }

  static const int maxPhraseChars = 10;

  /// Подбор фраз. Строгое правило: в фразе могут быть только иероглифы из слов
  /// «учу» и «знаю». Сначала берутся фразы, которые покрывают новые иероглифы,
  /// затем остальные с новыми, и только потом повторение из известных.
  List<PhraseTask> pickPhrases({int count = 5, math.Random? random}) {
    final rnd = random ?? math.Random();
    final pool = poolChars;
    if (pool.isEmpty) return [];
    final fresh = practiceChars().map((h) => h.ch).toSet();

    final ok = <Sentence>[];
    for (final st in sentences) {
      final n = st.chars.length;
      if (n < 2 || n > maxPhraseChars) continue;
      if (st.chars.every(pool.contains)) ok.add(st);
    }
    if (ok.isEmpty) return [];

    final picked = <Sentence>[];
    final covered = <String>{};
    final left = [...ok]..shuffle(rnd);

    // 1. Жадно покрываем новые иероглифы.
    while (picked.length < count && fresh.isNotEmpty) {
      Sentence? best;
      var bestScore = 0.0;
      for (final st in left) {
        final gain = st.chars
            .toSet()
            .where((c) => fresh.contains(c) && !covered.contains(c))
            .length;
        if (gain == 0) continue;
        final score =
            gain * 10.0 - st.chars.length * 0.8 + rnd.nextDouble() * 3;
        if (score > bestScore) {
          bestScore = score;
          best = st;
        }
      }
      if (best == null) break;
      picked.add(best);
      left.remove(best);
      covered.addAll(best.chars.where(fresh.contains));
    }

    // 2. Ещё фразы с новыми иероглифами, затем повторение известных.
    if (picked.length < count) {
      final withFresh = left.where((s) => s.chars.any(fresh.contains)).toList()
        ..sort((a, b) => a.chars.length.compareTo(b.chars.length));
      for (final st in withFresh.take(count - picked.length)) {
        picked.add(st);
        left.remove(st);
      }
    }
    if (picked.length < count) {
      final rest = left.where((s) => !s.chars.any(fresh.contains)).toList();
      // для повторения берём короткие и разнообразные
      rest.sort(
        (a, b) => (a.chars.length + rnd.nextInt(4)).compareTo(
          b.chars.length + rnd.nextInt(4),
        ),
      );
      picked.addAll(rest.take(count - picked.length));
    }

    picked.shuffle(rnd);
    return [for (final st in picked) _task(st, pool, rnd)];
  }

  PhraseTask _task(Sentence st, Set<String> pool, math.Random rnd) {
    final own = st.chars.toSet().toList();
    final extra = pool.where((c) => !own.contains(c)).toList()..shuffle(rnd);
    final bank = [...own, ...extra.take(own.length <= 3 ? 3 : 4)]..shuffle(rnd);
    return PhraseTask(st, bank);
  }

  /// Перевод иероглифа: собственный, иначе из слова «учу»/«знаю», иначе английский.
  String charGloss(Hanzi h) {
    if (h.ru.isNotEmpty) return h.ru.join('; ');
    Word? whole;
    Word? part;
    for (final w in words) {
      if (!selected.contains(w.id) && !known.contains(w.id)) continue;
      if (w.hanzi == h.ch) {
        whole = w;
        break;
      }
      if (part == null && w.hanzi.contains(h.ch)) part = w;
    }
    if (whole != null) return whole.gloss;
    if (part != null) return 'в слове ${part.hanzi}: ${part.gloss}';
    return h.en;
  }
}
