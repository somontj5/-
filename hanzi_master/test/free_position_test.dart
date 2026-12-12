import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_master/board.dart';
import 'package:hanzi_master/data.dart';

List<Hanzi> _load() {
  final j = jsonDecode(File('assets/data/chars.json').readAsStringSync())
      as Map<String, dynamic>;
  return [
    for (final e in j.entries)
      Hanzi.fromJson(e.key, e.value as Map<String, dynamic>)
  ];
}

/// «Рука»: масштаб вокруг центра поля, сдвиг и небольшой шум.
List<Offset> _hand(List<Offset> m, double s, Offset shift, int seed) {
  final r = math.Random(seed);
  const c = Offset(kBoard / 2, kBoard / 2);
  return [
    for (final p in m)
      c + (p - c) * s + shift + Offset(r.nextDouble() * 30 - 15, r.nextDouble() * 30 - 15)
  ];
}

void main() {
  final all = _load();

  test('письмо с другим размером и сдвигом принимается', () {
    final cases = <(double, Offset)>[
      (1.0, Offset.zero),
      (0.75, const Offset(60, -40)),
      (0.85, const Offset(-90, 70)),
      (1.2, const Offset(40, 50)),
      (0.7, const Offset(0, 90)),
      (1.0, const Offset(110, 0)),
    ];
    var ok = 0, total = 0;
    final failedChars = <String>{};
    var seed = 0;
    for (final h in all) {
      final cs = cases[seed++ % cases.length];
      final t = StrokeTracker();
      for (var i = 0; i < h.medians.length; i++) {
        total++;
        final u = _hand(h.medians[i], cs.$1, cs.$2, seed * 31 + i);
        if (t.check(h, i, u) == null) {
          ok++;
          t.accept(h, i, u);
        } else {
          failedChars.add(h.ch);
          t.accept(h, i, u); // как будто пользователь повторил, чтобы идти дальше
        }
      }
    }
    // ignore: avoid_print
    print('со сдвигом/масштабом: $ok/$total, иероглифов с отказом ${failedChars.length}/${all.length}');
    expect(ok / total, greaterThan(0.95));
  });

  test('чужие черты по-прежнему отклоняются', () {
    var crossOk = 0, crossTotal = 0;
    var wrongPlace = 0, wrongPlaceTotal = 0;
    for (final h in all) {
      for (var i = 0; i + 1 < h.medians.length; i++) {
        crossTotal++;
        final t = StrokeTracker();
        for (var k = 0; k < i; k++) {
          t.accept(h, k, h.medians[k]);
        }
        if (t.check(h, i, h.medians[i + 1]) == null) crossOk++;
      }
      // правильная черта, но сильно в стороне и крупно/мелко
      final t = StrokeTracker();
      wrongPlaceTotal++;
      final bad = _hand(h.medians[0], 0.3, const Offset(300, 300), 5);
      if (t.check(h, 0, bad) == null) wrongPlace++;
    }
    // ignore: avoid_print
    print('ложные принятия: $crossOk/$crossTotal; слишком мелко и далеко: $wrongPlace/$wrongPlaceTotal');
    expect(crossOk / crossTotal, lessThan(0.15));
    expect(wrongPlace / wrongPlaceTotal, lessThan(0.15));
  });

  test('кисть строит замкнутый мазок', () {
    final b = makeBrush([
      for (var i = 0; i < 40; i++) Offset(100.0 + i * 10, 300 + math.sin(i / 5) * 20)
    ]);
    final r = b.body.getBounds();
    expect(r.width, greaterThan(350));
    expect(r.height, greaterThan(30));
  });
}
