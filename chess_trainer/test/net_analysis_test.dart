import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/logic/net.dart';
import 'package:chess_trainer/data/trapmeta.dart';
import 'package:chess_trainer/data/lines.dart';

void main() {
  test('NetLink: хост и гость обмениваются ходами по loopback', () async {
    final host = NetHost();
    await host.start(port: 45451);
    final guest = await NetLink.connect('127.0.0.1', p: 45451);
    final hostLink = await host.link;
    final got = Completer<Map<String, dynamic>>();
    hostLink.onMessage = (m) {
      if (!got.isCompleted) got.complete(m);
    };
    guest.send({'t': 'move', 'uci': 'e2e4'});
    final m = await got.future.timeout(const Duration(seconds: 5));
    expect(m['uci'], 'e2e4');
    await guest.close();
    await hostLink.close();
    await host.close();
  });

  test('moveFromUci и markOf', () {
    final g = ch.Chess();
    final m = moveFromUci(g, 'e2e4');
    expect(m, isNotNull);
    expect(moveFromUci(g, 'e2e5'), isNull);
    expect(markOf(0), Mark.good);
    expect(markOf(400), Mark.blunder);
  });

  test('у каждой ловушки есть оценка', () {
    for (final l in allLines.where((l) => l.isTrap)) {
      expect(kTrapMeta[l.id], isNotNull, reason: l.id);
    }
  });
}
