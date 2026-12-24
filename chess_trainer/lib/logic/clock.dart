import 'dart:async';

import 'package:flutter/foundation.dart';

/// Контроль времени: минуты на партию и добавка за ход.
class TimeControl {
  final int seconds; // 0 — без часов
  final int inc;
  const TimeControl(this.seconds, [this.inc = 0]);

  static const none = TimeControl(0);
  static const all = [
    none,
    TimeControl(60),
    TimeControl(180, 2),
    TimeControl(300),
    TimeControl(600),
    TimeControl(900, 10),
  ];

  bool get timed => seconds > 0;
  String get label => !timed ? '∞' : '${seconds ~/ 60}+$inc';

  @override
  bool operator ==(Object other) =>
      other is TimeControl && other.seconds == seconds && other.inc == inc;
  @override
  int get hashCode => Object.hash(seconds, inc);
}

/// Шахматные часы. Время идёт у стороны [running].
class ChessClock extends ChangeNotifier {
  ChessClock(this.tc, {DateTime Function()? now}) : _now = now ?? DateTime.now {
    reset();
  }

  final TimeControl tc;
  final DateTime Function() _now;
  late Duration _white, _black;
  bool? running; // true — белые, false — чёрные, null — стоят
  late DateTime _since;
  Timer? _timer;

  /// Вызывается один раз, когда у стороны кончилось время.
  void Function(bool white)? onFlag;

  Duration left(bool white) {
    var d = white ? _white : _black;
    if (running == white) d -= _now().difference(_since);
    return d.isNegative ? Duration.zero : d;
  }

  void _store() {
    final r = running;
    if (r == null) return;
    final d = left(r);
    r ? _white = d : _black = d;
    _since = _now();
  }

  /// Пустить часы стороны [white] (null — остановить).
  void run(bool? white) {
    if (!tc.timed || white == running) return;
    _store();
    running = white;
    _since = _now();
    _timer?.cancel();
    _timer = white == null
        ? null
        : Timer.periodic(const Duration(milliseconds: 100), (_) => tick());
    notifyListeners();
  }

  @visibleForTesting
  void tick() {
    final r = running;
    if (r != null && left(r) == Duration.zero) {
      run(null);
      onFlag?.call(r);
    }
    notifyListeners();
  }

  /// Ход сделан: добавка сходившему, время — сопернику.
  void moved(bool white) {
    if (!tc.timed) return;
    _store();
    final add = Duration(seconds: tc.inc);
    white ? _white += add : _black += add;
    run(!white);
    notifyListeners();
  }

  /// Точное время, присланное соперником по сети.
  void sync(bool white, Duration d) {
    _store();
    white ? _white = d : _black = d;
    notifyListeners();
  }

  void reset() {
    _timer?.cancel();
    _timer = null;
    running = null;
    _white = _black = Duration(seconds: tc.seconds);
    notifyListeners();
  }

  static String format(Duration d) {
    final s = d.inSeconds;
    if (d.inMilliseconds < 20000 && d > Duration.zero) {
      return '$s.${(d.inMilliseconds % 1000) ~/ 100}';
    }
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
