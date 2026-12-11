import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hanzi_master/board.dart';
import 'package:hanzi_master/data.dart';

void main() {
  test('медианы собственных черт распознаются, чужие нет', () {
    final j = jsonDecode(File('assets/data/chars.json').readAsStringSync())
        as Map<String, dynamic>;
    var ok = 0, total = 0, crossOk = 0, crossTotal = 0, badParse = 0;
    for (final e in j.entries) {
      final h = Hanzi.fromJson(e.key, e.value as Map<String, dynamic>);
      try {
        for (final p in h.paths) {
          p.getBounds();
        }
      } catch (_) {
        badParse++;
      }
      for (var i = 0; i < h.medians.length; i++) {
        total++;
        // имитация руки: небольшой сдвиг + шум
        final user = [
          for (var k = 0; k < h.medians[i].length; k++)
            h.medians[i][k] + Offset(((k * 37) % 41 - 20).toDouble(), ((k * 53) % 43 - 21).toDouble())
        ];
        if (checkStroke(h, i, user) == null) ok++;
        if (i + 1 < h.medians.length) {
          crossTotal++;
          if (checkStroke(h, i, h.medians[i + 1]) == null) crossOk++;
        }
      }
    }
    // ignore: avoid_print
    print('верные $ok/$total; ложные принятия $crossOk/$crossTotal; ошибок разбора $badParse');
    expect(ok / total, greaterThan(0.97));
    expect(crossOk / crossTotal, lessThan(0.10));
  });

  test('предложения: только иероглифы с данными о чертах, есть перевод', () {
    final chars = (jsonDecode(File('assets/data/chars.json').readAsStringSync())
            as Map<String, dynamic>)
        .keys
        .toSet();
    final sent =
        jsonDecode(File('assets/data/sent.json').readAsStringSync()) as List;
    expect(sent.length, greaterThan(10000));
    final cyr = RegExp(r'[А-Яа-яЁё]');
    for (final e in sent) {
      final m = e as Map;
      final s = Sentence(m['z'] as String, m['r'] as String);
      expect(s.chars.length, inInclusiveRange(2, 12));
      expect(s.chars.every(chars.contains), isTrue, reason: s.zh);
      expect(cyr.hasMatch(s.ru), isTrue);
    }
  });

  test('фразы: все иероглифы только из «учу» и «знаю»', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final st = await AppState.load();
    final rnd = math.Random(7);
    for (var round = 0; round < 25; round++) {
      st.selected.clear();
      st.known.clear();
      final hsk1 = st.words.where((w) => w.level <= 2).toList()..shuffle(rnd);
      for (final w in hsk1.take(150)) {
        st.known.add(w.id);
      }
      for (final w in hsk1.skip(150).take(6)) {
        st.selected.add(w.id);
      }
      final pool = st.poolChars;
      final fresh = st.practiceChars().map((h) => h.ch).toSet();
      final list = st.pickPhrases(count: 5, random: rnd);
      for (final t in list) {
        expect(t.sentence.chars.every(pool.contains), isTrue,
            reason: 'чужой иероглиф во фразе ${t.sentence.zh}');
        // набор подсказки содержит все иероглифы фразы и лишние из пула
        expect(t.bank.toSet().containsAll(t.sentence.chars), isTrue);
        expect(t.bank.every(pool.contains), isTrue);
        expect(t.bank.length, greaterThan(t.sentence.chars.toSet().length));
      }
      if (list.isNotEmpty && fresh.isNotEmpty) {
        expect(list.any((t) => t.sentence.chars.any(fresh.contains)), isTrue);
      }
    }
  });

  test('фразы: пустой пул даёт пустой список', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final st = await AppState.load();
    expect(st.pickPhrases(), isEmpty);
    // два слова — фраз из них, скорее всего, нет, но чужих знаков тоже нет
    st.selected.addAll(st.words.take(2).map((w) => w.id));
    for (final t in st.pickPhrases()) {
      expect(t.sentence.chars.every(st.poolChars.contains), isTrue);
    }
  });
}
