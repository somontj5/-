import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Соединение двух устройств по локальной сети (Wi-Fi или точка доступа).
/// Сообщения — JSON, по одному на строку. Пока никто не слушает, сообщения
/// копятся и выдаются, как только появится [onMessage].
class NetLink {
  static const port = 4545;

  final Socket _s;
  final List<Map<String, dynamic>> _backlog = [];
  void Function(Map<String, dynamic>)? _handler;
  bool closed = false;

  NetLink(this._s) {
    _s.setOption(SocketOption.tcpNoDelay, true);
    utf8.decoder.bind(_s).transform(const LineSplitter()).listen((l) {
      try {
        final m = jsonDecode(l);
        if (m is Map<String, dynamic>) _deliver(m);
      } catch (_) {}
    }, onDone: _done, onError: (_) => _done());
  }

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

  void _done() {
    if (closed) return;
    closed = true;
    _deliver({'t': 'closed'});
  }

  void send(Map<String, dynamic> m) {
    if (closed) return;
    try {
      _s.write('${jsonEncode(m)}\n');
    } catch (_) {
      _done();
    }
  }

  Future<void> close() async {
    closed = true;
    _handler = null;
    try {
      await _s.flush();
    } catch (_) {}
    _s.destroy();
  }

  static Future<NetLink> connect(String host, {int p = port}) async {
    final s = await Socket.connect(host, p, timeout: const Duration(seconds: 6));
    return NetLink(s);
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

/// Хозяин игры: слушает порт и ждёт одного соперника.
class NetHost {
  ServerSocket? _srv;
  final _link = Completer<NetLink>();
  Future<NetLink> get link => _link.future;

  Future<void> start({int port = NetLink.port}) async {
    _srv = await ServerSocket.bind(InternetAddress.anyIPv4, port, shared: true);
    _srv!.listen((s) {
      if (_link.isCompleted) {
        s.destroy();
      } else {
        _link.complete(NetLink(s));
      }
    });
  }

  int get port => _srv?.port ?? NetLink.port;

  Future<void> close() async {
    await _srv?.close();
    _srv = null;
  }
}
