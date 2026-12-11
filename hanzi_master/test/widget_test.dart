import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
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

  test('предложения: токены есть в списке слов', () {
    final words = (jsonDecode(File('assets/data/words.json').readAsStringSync()) as List)
        .map((e) => (e as Map)['h'] as String)
        .toSet();
    final sent = jsonDecode(File('assets/data/sent.json').readAsStringSync()) as List;
    expect(sent.length, greaterThan(1000));
    for (final e in sent) {
      final m = e as Map;
      final toks = (m['t'] as List).cast<String>();
      expect(toks.every(words.contains), isTrue);
      expect(toks.join(), m['z'].toString().replaceAll(RegExp(r'[^\u4e00-\u9fff]'), ''));
    }
  });
}
