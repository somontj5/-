import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import 'link.dart';

/// Канал «опубликовать / получить» между двумя телефонами.
abstract class Relay {
  /// Подключается и подписывается. Бросает исключение, если не вышло.
  /// После обрыва канал восстанавливается сам.
  Future<void> open(String inbox, void Function(String) onData);
  void publish(String topic, String data);
  Future<void> close();
}

/// Публичные MQTT-брокеры: бесплатно и без своего сервера. Первая цифра кода
/// комнаты — номер брокера, чтобы оба телефона попали на один и тот же.
const brokers = ['broker.emqx.io', 'broker.hivemq.com'];

class MqttRelay implements Relay {
  MqttRelay(this.host);
  final String host;
  MqttServerClient? _c;
  String _inbox = '';
  void Function(String)? _onData;
  bool _closed = false;
  Timer? _retry;
  bool _busy = false;

  @override
  Future<void> open(String inbox, void Function(String) onData) async {
    _inbox = inbox;
    _onData = onData;
    await _connect();
    _retry = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (_closed || _busy || _up) return;
      try {
        await _connect();
      } catch (_) {}
    });
  }

  bool get _up =>
      _c?.connectionStatus?.state == MqttConnectionState.connected;

  Future<void> _connect() async {
    _busy = true;
    try {
      final id =
          'ct${List.generate(16, (_) => math.Random().nextInt(36).toRadixString(36)).join()}';
      final c = MqttServerClient.withPort(host, id, 8883)
        ..secure = true
        ..keepAlivePeriod = 20
        ..disconnectOnNoResponsePeriod = 10
        ..connectTimeoutPeriod = 5000
        ..logging(on: false)
        ..setProtocolV311();
      c.connectionMessage =
          MqttConnectMessage().withClientIdentifier(id).startClean();
      try {
        await c.connect().timeout(const Duration(seconds: 8));
        if (c.connectionStatus?.state != MqttConnectionState.connected) {
          throw StateError('нет соединения');
        }
      } catch (_) {
        c.disconnect();
        rethrow;
      }
      if (_closed) {
        c.disconnect();
        return;
      }
      _c = c;
      c.subscribe(_inbox, MqttQos.atLeastOnce);
      c.updates?.listen((list) {
        for (final r in list) {
          final p = r.payload as MqttPublishMessage;
          _onData?.call(utf8.decode(p.payload.message, allowMalformed: true));
        }
      });
    } finally {
      _busy = false;
    }
  }

  @override
  void publish(String topic, String data) {
    if (!_up) return; // неподтверждённое отправит заново сама сессия
    final b = MqttClientPayloadBuilder()..addUTF8String(data);
    try {
      _c!.publishMessage(topic, MqttQos.atLeastOnce, b.payload!);
    } catch (_) {}
  }

  @override
  Future<void> close() async {
    _closed = true;
    _retry?.cancel();
    _c?.disconnect();
  }
}

/// Партия через интернет по шестизначному коду.
///
/// Ходы нумеруются и повторяются с каждым «пингом», пока соперник не
/// подтвердит получение, поэтому обрыв связи ничего не теряет.
class OnlineSession implements GameLink {
  OnlineSession._(this.isHost, this._factory, this.beat, this.dead);

  @override
  final bool isHost;
  final Relay Function(int broker) _factory;
  final Duration beat, dead;
  Relay? _relay;
  String code = '';

  final String _sid = List.generate(
      10, (_) => math.Random.secure().nextInt(36).toRadixString(36)).join();
  String? _peerSid;
  int _tx = 0, _rx = 0;
  final List<(int, Map<String, dynamic>)> _out = [];
  final List<Map<String, dynamic>> _backlog = [];
  void Function(Map<String, dynamic>)? _handler;
  @override
  void Function()? onChange;
  @override
  bool connected = false;
  bool closed = false;
  DateTime _last = DateTime.now();
  Timer? _hb;
  final Completer<void> _first = Completer();

  @override
  Future<void> get firstConnected => _first.future;

  static OnlineSession host(
          {Relay Function(int)? relay,
          Duration beat = const Duration(seconds: 2),
          Duration dead = const Duration(seconds: 9)}) =>
      OnlineSession._(true, relay ?? (i) => MqttRelay(brokers[i]), beat, dead);

  static OnlineSession guest(String code,
          {Relay Function(int)? relay,
          Duration beat = const Duration(seconds: 2),
          Duration dead = const Duration(seconds: 9)}) =>
      OnlineSession._(false, relay ?? (i) => MqttRelay(brokers[i]), beat, dead)
        ..code = code;

  static bool validCode(String c) =>
      RegExp(r'^\d{6}$').hasMatch(c) &&
      int.parse(c[0]) >= 1 &&
      int.parse(c[0]) <= brokers.length;

  String get _inbox => 'chesstrap/v1/$code/${isHost ? 'g' : 'h'}';
  String get _outbox => 'chesstrap/v1/$code/${isHost ? 'h' : 'g'}';

  /// Хозяин: берёт первый доступный брокер и получает [code].
  Future<void> startHost() async {
    Object? last;
    for (var i = 0; i < brokers.length; i++) {
      final r = _factory(i);
      final rnd = math.Random.secure();
      code = '${i + 1}${List.generate(5, (_) => rnd.nextInt(10)).join()}';
      try {
        await r.open(_inbox, _onData);
        if (closed) {
          await r.close();
          return;
        }
        _relay = r;
        _startHb();
        return;
      } catch (e) {
        last = e;
        await r.close();
      }
    }
    throw StateError('Нет связи с сервером: $last');
  }

  /// Гость: бросает [TimeoutException], если по коду никто не отвечает.
  Future<void> join({Duration wait = const Duration(seconds: 10)}) async {
    final r = _factory(int.parse(code[0]) - 1);
    _relay = r;
    await r.open(_inbox, _onData);
    _startHb();
    _hello();
    await _first.future.timeout(wait);
  }

  void _startHb() {
    _hb?.cancel();
    _hb = Timer.periodic(beat, (_) {
      if (closed) return;
      if (connected && DateTime.now().difference(_last) > dead) {
        connected = false;
        onChange?.call();
      }
      if (!connected) {
        if (!isHost) _hello();
        return;
      }
      _raw({'t': 'ping', 'rx': _rx});
      _resend();
    });
  }

  void _hello() => _raw({'t': 'hi', 'rx': _rx});

  /// Хозяин подписывает каждое сообщение адресатом: иначе третий телефон,
  /// набравший тот же код, принял бы их за свои.
  void _raw(Map<String, dynamic> m) => _relay?.publish(
      _outbox,
      jsonEncode(
          {...m, 'sid': _sid, if (isHost && _peerSid != null) 'to': _peerSid}));

  void _resend() {
    for (final (q, x) in List.of(_out)) {
      _raw({'q': q, 'm': x});
    }
  }

  void _onData(String data) {
    if (closed) return;
    Object? d;
    try {
      d = jsonDecode(data);
    } catch (_) {
      return;
    }
    if (d is! Map<String, dynamic>) return;
    final id = d['sid'];
    if (id is! String) return;
    if (!isHost && d['to'] != _sid) return;
    // Соперник — тот, кто поздоровался первым; третьего не пускаем.
    if (_peerSid == null) {
      if (d['t'] != 'hi') return;
      _peerSid = id;
    }
    if (id != _peerSid) return;
    _last = DateTime.now();
    final rx = d['rx'];
    if (rx is int) _out.removeWhere((e) => e.$1 <= rx);
    if (d['t'] == 'bye') {
      _deliver({'t': 'closed'});
      return;
    }
    if (d['t'] == 'hi' && isHost) _hello();
    if (!connected) {
      connected = true;
      if (!_first.isCompleted) _first.complete();
      _resend();
      onChange?.call();
    }
    final q = d['q'];
    final x = d['m'];
    if (q is int && x is Map<String, dynamic>) {
      if (q == _rx + 1) {
        _rx = q;
        _deliver(x);
      }
      _raw({'t': 'ack', 'rx': _rx});
    }
  }

  @override
  set onMessage(void Function(Map<String, dynamic>)? h) {
    _handler = h;
    if (h != null) {
      final pending = List.of(_backlog);
      _backlog.clear();
      pending.forEach(h);
    }
  }

  void _deliver(Map<String, dynamic> m) {
    final h = _handler;
    h == null ? _backlog.add(m) : h(m);
  }

  @override
  void send(Map<String, dynamic> m) {
    if (closed) return;
    final q = ++_tx;
    _out.add((q, m));
    if (connected) _raw({'q': q, 'm': m});
  }

  @override
  Future<void> close() async {
    if (closed) return;
    if (connected) _raw({'t': 'bye'});
    closed = true;
    _handler = null;
    _hb?.cancel();
    // Даём «пока» уйти до разрыва.
    if (connected) await Future.delayed(const Duration(milliseconds: 300));
    await _relay?.close();
  }
}
