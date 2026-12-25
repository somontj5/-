import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'link.dart';

/// Устойчивая сессия двух устройств по локальной сети.
///
/// Сообщения нумеруются и хранятся, пока соперник не подтвердил получение.
/// Если сокет оборвался, гость переподключается сам (хозяин продолжает слушать
/// порт), а после рукопожатия недоставленные сообщения отправляются заново.
/// Каждые 2 с идёт «пинг»; если 7 с тишины — соединение считается мёртвым.
class NetSession implements GameLink {
  static const port = 4545;

  @override
  final bool isHost;
  final String? hostAddr;
  final int listenPort;
  final String sid =
      List.generate(10, (_) => math.Random().nextInt(36).toRadixString(36))
          .join();

  NetSession.host({this.listenPort = port})
      : isHost = true,
        hostAddr = null;
  NetSession.guest(String addr, {int p = port})
      : isHost = false,
        hostAddr = addr,
        listenPort = p;

  String? _peerSid;
  ServerSocket? _srv;
  Socket? _s;
  int _tx = 0, _rx = 0;
  final List<(int, Map<String, dynamic>)> _out = [];
  final List<Map<String, dynamic>> _backlog = [];
  void Function(Map<String, dynamic>)? _handler;

  /// Вызывается при смене состояния соединения.
  @override
  void Function()? onChange;
  @override
  bool connected = false;
  bool closed = false;
  DateTime _last = DateTime.now();
  Timer? _hb;
  final Completer<void> _first = Completer();
  bool _reconnecting = false;

  /// Завершается, когда соперник подключился впервые.
  @override
  Future<void> get firstConnected => _first.future;

  @override
  set onMessage(void Function(Map<String, dynamic>)? h) {
    _handler = h;
    if (h != null) {
      final pending = List.of(_backlog);
      _backlog.clear();
      for (final m in pending) {
        h(m);
      }
    }
  }

  void _deliver(Map<String, dynamic> m) {
    final h = _handler;
    if (h == null) {
      _backlog.add(m);
    } else {
      h(m);
    }
  }

  // ───── запуск ─────

  Future<void> startHost() async {
    _srv = await ServerSocket.bind(InternetAddress.anyIPv4, listenPort,
        shared: true);
    _srv!.listen(_begin, onError: (_) {});
    _startHb();
  }

  /// Первое подключение гостя: бросает исключение, если не вышло.
  Future<void> joinFirst() async {
    final s = await Socket.connect(hostAddr!, listenPort,
        timeout: const Duration(seconds: 6));
    _begin(s);
    _startHb();
    await _first.future.timeout(const Duration(seconds: 6));
  }

  void _startHb() {
    _hb?.cancel();
    _hb = Timer.periodic(const Duration(seconds: 2), (_) {
      final s = _s;
      if (closed || s == null || !connected) return;
      if (DateTime.now().difference(_last).inSeconds >= 7) {
        s.destroy();
        _lost(s);
        return;
      }
      _raw({'t': 'ping', 'rx': _rx}, s);
    });
  }

  // ───── сокеты ─────

  void _begin(Socket s) {
    try {
      s.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}
    s.done.catchError((_) {});
    utf8.decoder.bind(s).transform(const LineSplitter()).listen(
        (l) => _onLine(s, l),
        onDone: () => _lost(s),
        onError: (_) => _lost(s),
        cancelOnError: true);
    if (!isHost) _raw({'t': 'hi', 'sid': sid, 'rx': _rx}, s);
  }

  void _raw(Map<String, dynamic> m, Socket s) {
    try {
      s.write('${jsonEncode(m)}\n');
    } catch (_) {
      _lost(s);
    }
  }

  void _onLine(Socket s, String line) {
    Map<String, dynamic> m;
    try {
      final d = jsonDecode(line);
      if (d is! Map<String, dynamic>) return;
      m = d;
    } catch (_) {
      return;
    }
    if (m['t'] == 'hi') {
      if (isHost) {
        final id = m['sid'] as String?;
        if (_peerSid != null && id != _peerSid) {
          s.destroy();
          return;
        }
        _peerSid = id;
        _raw({'t': 'hi', 'sid': sid, 'rx': _rx}, s);
      }
      if (_s != s) {
        final old = _s;
        _s = s;
        old?.destroy();
      }
      _last = DateTime.now();
      _ack(m['rx'] as int? ?? 0);
      for (final (q, x) in List.of(_out)) {
        _raw({'q': q, 'm': x}, s);
      }
      final was = connected;
      connected = true;
      if (!_first.isCompleted) _first.complete();
      if (!was) onChange?.call();
      return;
    }
    if (_s != s) return; // сокет без рукопожатия
    _last = DateTime.now();
    switch (m['t']) {
      case 'ping':
        _ack(m['rx'] as int? ?? 0);
        _raw({'t': 'pong', 'rx': _rx}, s);
        return;
      case 'pong':
        _ack(m['rx'] as int? ?? 0);
        return;
      case 'bye':
        _deliver({'t': 'closed'});
        return;
    }
    final q = m['q'];
    final x = m['m'];
    if (q is int && x is Map<String, dynamic>) {
      if (q == _rx + 1) {
        _rx = q;
        _deliver(x);
      }
    }
  }

  void _ack(int rx) => _out.removeWhere((e) => e.$1 <= rx);

  void _lost(Socket s) {
    if (_s != s) return;
    _s = null;
    if (connected) {
      connected = false;
      onChange?.call();
    }
    if (!isHost && !closed) _reconnect();
  }

  Future<void> _reconnect() async {
    if (_reconnecting) return;
    _reconnecting = true;
    var wait = 500;
    while (!closed && !connected) {
      try {
        final s = await Socket.connect(hostAddr!, listenPort,
            timeout: const Duration(seconds: 4));
        _begin(s);
        for (var i = 0; i < 20 && !connected && !closed; i++) {
          await Future.delayed(const Duration(milliseconds: 200));
        }
        if (connected) break;
        s.destroy();
      } catch (_) {}
      await Future.delayed(Duration(milliseconds: wait));
      wait = math.min(3000, (wait * 1.5).round());
    }
    _reconnecting = false;
    if (!closed && !connected) _reconnect();
  }

  // ───── отправка ─────

  @override
  void send(Map<String, dynamic> m) {
    if (closed) return;
    final q = ++_tx;
    _out.add((q, m));
    if (_out.length > 400) _out.removeAt(0);
    final s = _s;
    if (s != null && connected) _raw({'q': q, 'm': m}, s);
  }

  /// Для тестов: рвёт текущий сокет, как обрыв сети.
  void debugKill() => _s?.destroy();

  @override
  Future<void> close() async {
    if (closed) return;
    final s = _s;
    if (s != null && connected) {
      _raw({'t': 'bye'}, s);
      try {
        await s.flush();
      } catch (_) {}
    }
    closed = true;
    _handler = null;
    _hb?.cancel();
    s?.destroy();
    try {
      await _srv?.close();
    } catch (_) {}
  }

  /// Адреса этого устройства в локальной сети.
  static Future<List<String>> localAddresses() async {
    try {
      final list = await NetworkInterface.list(
          type: InternetAddressType.IPv4, includeLoopback: false);
      return [for (final i in list) for (final a in i.addresses) a.address];
    } catch (_) {
      return [];
    }
  }
}
