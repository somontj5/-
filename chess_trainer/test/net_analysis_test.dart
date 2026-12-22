import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/logic/net.dart';
import 'package:chess_trainer/data/lines.dart';

void main() {
  test('NetSession: ходы идут, после обрыва гость переподключается и ничего не теряется', () async {
    final host = NetSession.host(listenPort: 45452);
    await host.startHost();
    final guest = NetSession.guest('127.0.0.1', p: 45452);
    await guest.joinFirst();
    await host.firstConnected;
    final hostGot = <String>[];
    final guestGot = <String>[];
    host.onMessage = (m) => hostGot.add(m['uci'] as String);
    guest.onMessage = (m) => guestGot.add(m['uci'] as String);
    guest.send({'t': 'move', 'uci': 'e2e4'});
    await Future.delayed(const Duration(milliseconds: 300));
    expect(hostGot, ['e2e4']);
    // обрыв
    guest.debugKill();
    host.send({'t': 'move', 'uci': 'e7e5'});
    guest.send({'t': 'move', 'uci': 'g1f3'});
    for (var i = 0; i < 40 && (guestGot.isEmpty || hostGot.length < 2); i++) {
      await Future.delayed(const Duration(milliseconds: 200));
    }
    expect(guestGot, ['e7e5']);
    expect(hostGot, ['e2e4', 'g1f3']);
    expect(guest.connected && host.connected, isTrue);
    await guest.close();
    await host.close();
  });

  test('moveFromUci и markOf', () {
    final g = ch.Chess();
    final m = moveFromUci(g, 'e2e4');
    expect(m, isNotNull);
    expect(moveFromUci(g, 'e2e5'), isNull);
    expect(winPct(0), closeTo(50, 0.01));
    expect(winPct(300) > 70, isTrue);
  });

}
