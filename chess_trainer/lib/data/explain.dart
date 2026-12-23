/// Объяснение к каждому ходу линий (assets/explain.txt, собирается
/// tools/explain.py). Ключ — все ходы от начала партии, поэтому объяснения
/// работают и в обычной партии, пока она идёт по известной линии.
library;

import 'package:flutter/services.dart' show rootBundle;

import 'lines.dart';

class Explain {
  static Map<String, String> _map = {};

  static void parse(String text) {
    _map = {
      for (final l in text.split('\n'))
        if (l.contains('\t'))
          l.substring(0, l.indexOf('\t')): l.substring(l.indexOf('\t') + 1),
    };
  }

  static Future<void> load() async =>
      parse(await rootBundle.loadString('assets/explain.txt'));

  /// Объяснение хода номер [ply] (с нуля) в партии [sans].
  static String? of(List<String> sans, int ply) {
    if (ply < 0 || ply >= sans.length) return null;
    return _map[sans.take(ply + 1).map(normSan).join(' ')];
  }
}
