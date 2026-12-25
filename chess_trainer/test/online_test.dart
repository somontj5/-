import 'package:chess_trainer/logic/online.dart';
import 'package:flutter_test/flutter_test.dart';

/// «Брокер» в памяти: [down] — кто сейчас без связи.
class Bus {
  final subs = <String, Set<void Function(String)>>{};
  bool down = false;
}

class FakeRelay implements Relay {
  FakeRelay(this.bus);
  final Bus bus;
  String? inbox;
  void Function(String)? sink;
  @override
  Future<void> open(String t, void Function(String) f) async {
    inbox = t;
    sink = f;
    (bus.subs[t] ??= {}).add(f);
  }

  @override
  void publish(String t, String d) {
    if (bus.down) return;
    for (final f in List.of(bus.subs[t] ?? const <void Function(String)>{})) {
      Future.microtask(() => f(d));
    }
  }

  @override
  Future<void> close() async => bus.subs[inbox]?.remove(sink);
}

Future<void> wait(int ms) => Future.delayed(Duration(milliseconds: ms));

void main() {
  const beat = Duration(milliseconds: 30), dead = Duration(milliseconds: 120);

  test('по коду: ходы идут, после обрыва ничего не теряется', () async {
    final bus = Bus();
    final host = OnlineSession.host(
        relay: (_) => FakeRelay(bus), beat: beat, dead: dead);
    await host.startHost();
    expect(OnlineSession.validCode(host.code), isTrue);
    final guest = OnlineSession.guest(host.code,
        relay: (_) => FakeRelay(bus), beat: beat, dead: dead);
    final h = <String>[], g = <String>[];
    host.onMessage = (m) => h.add(m['t'] == 'move' ? m['uci'] : m['t']);
    guest.onMessage = (m) => g.add(m['t'] == 'move' ? m['uci'] : m['t']);
    host.send({'t': 'move', 'uci': 'start'}); // до подключения гостя
    await guest.join();
    await wait(50);
    expect(g, ['start']);

    bus.down = true;
    guest.send({'t': 'move', 'uci': 'e2e4'});
    host.send({'t': 'move', 'uci': 'e7e5'});
    await wait(250);
    expect(host.connected || guest.connected, isFalse);
    bus.down = false;
    await wait(200);
    expect(host.connected && guest.connected, isTrue);
    expect(h, ['e2e4']);
    expect(g, ['start', 'e7e5']);

    await guest.close();
    await wait(30);
    expect(h.last, 'closed');
    await host.close();
  });

  test('третий не подключается, неверный код не проходит', () async {
    final bus = Bus();
    final host = OnlineSession.host(
        relay: (_) => FakeRelay(bus), beat: beat, dead: dead);
    await host.startHost();
    final a = OnlineSession.guest(host.code,
        relay: (_) => FakeRelay(bus), beat: beat, dead: dead);
    await a.join();
    final b = OnlineSession.guest(host.code,
        relay: (_) => FakeRelay(bus), beat: beat, dead: dead);
    await expectLater(
        b.join(wait: const Duration(milliseconds: 200)), throwsException);
    for (final c in ['', '12345', '000000', '912345', 'abcdef']) {
      expect(OnlineSession.validCode(c), isFalse);
    }
    await a.close();
    await b.close();
    await host.close();
  });
}
