import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// Результат анализа позиции движком.
class EngineResult {
  /// Оценка в сотых пешки с точки зрения стороны, которая ходит.
  final int cp;
  final String best; // ход вида e2e4
  final String pv;
  const EngineResult(this.cp, this.best, this.pv);
}

/// Одна линия анализа (MultiPV).
class EngLine {
  final int cp;
  final String best;
  final String pv;
  const EngLine(this.cp, this.best, this.pv);
}

/// Stockfish 19 (NNUE), запущенный отдельным процессом (см. MainActivity.kt).
/// Если движка нет (тесты, веб), [start] возвращает false, а приложение
/// переходит на встроенный простой бот.
class UciEngine {
  static const _m = MethodChannel('chesstrainer/engine');
  static const _e = EventChannel('chesstrainer/engine_out');
  static Stream<String>? _shared;
  static Stream<String> get _lines =>
      _shared ??= _e.receiveBroadcastStream().map((e) => e as String);

  final int id;
  UciEngine(this.id);

  final _ctrl = StreamController<String>.broadcast();
  StreamSubscription<String>? _sub;
  bool ready = false;
  Future<void> _lock = Future.value();

  static const netName = 'nn-1a298aa575a0.nnue';
  static const netSize = 98511183;

  /// Потоки для анализа: половина ядер, не больше четырёх.
  static int get analysisThreads =>
      (Platform.numberOfProcessors ~/ 2).clamp(1, 4);

  /// Потоки бота «Макс»: все ядра, кроме двух, но не больше шести.
  static int get maxThreads =>
      (Platform.numberOfProcessors - 2).clamp(1, 6);

  Future<bool> start({int? elo, int hash = 16, int threads = 1}) async {
    _mpv = 1;
    try {
      await _m.invokeMethod('start', {'id': id});
    } catch (_) {
      return false;
    }
    final p = '$id|';
    _sub = _lines
        .where((l) => l.startsWith(p))
        .map((l) => l.substring(p.length))
        .listen(_ctrl.add);
    await Future.delayed(const Duration(milliseconds: 150));
    try {
      await _ask('uci', 'uciok');
      _send('setoption name Threads value $threads');
      _send('setoption name Hash value $hash');
      if (elo != null) {
        _send('setoption name UCI_LimitStrength value true');
        _send('setoption name UCI_Elo value $elo');
      }
      // Без сети Stockfish 19 играть не умеет: если файл не скопировался,
      // сработает catch ниже и приложение перейдёт на простой бот.
      final net = await _m.invokeMethod<String>(
          'net', {'name': netName, 'size': netSize});
      _send('setoption name EvalFile value $net');
      await _ask('isready', 'readyok');
      ready = true;
    } catch (_) {
      await stop();
      return false;
    }
    return true;
  }

  void _send(String line) => _m.invokeMethod('send', {'id': id, 'line': line});

  Future<void> _ask(String cmd, String until) {
    final f = _ctrl.stream
        .firstWhere((l) => l.startsWith(until))
        .timeout(const Duration(seconds: 30));
    _send(cmd);
    return f;
  }

  /// Меняет силу игры на ходу.
  void setElo(int elo) {
    if (!ready) return;
    _send('setoption name UCI_LimitStrength value true');
    _send('setoption name UCI_Elo value $elo');
  }

  /// Анализирует позицию [fen] [ms] миллисекунд. Вызовы идут по очереди.
  Future<EngineResult?> analyse(String fen, {int ms = 400}) {
    final done = Completer<EngineResult?>();
    _lock = _lock.then((_) async {
      if (!ready) {
        done.complete(null);
        return;
      }
      int cp = 0;
      var pv = '';
      final end = Completer<String?>();
      final sub = _ctrl.stream.listen((l) {
        if (l.startsWith('info ') &&
            l.contains(' score ') &&
            !l.contains('bound')) {
          final c = RegExp(r'score cp (-?\d+)').firstMatch(l);
          final mt = RegExp(r'score mate (-?\d+)').firstMatch(l);
          if (c != null) {
            cp = int.parse(c.group(1)!);
          } else if (mt != null) {
            final n = int.parse(mt.group(1)!);
            cp = n > 0 ? 1000 : -1000;
          }
          final p = RegExp(r' pv (.+)$').firstMatch(l);
          if (p != null) pv = p.group(1)!;
        } else if (l.startsWith('bestmove')) {
          if (!end.isCompleted) end.complete(l.split(' ')[1]);
        }
      });
      _send('position fen $fen');
      _send('go movetime $ms');
      final best = await end.future
          .timeout(Duration(milliseconds: ms + 4000), onTimeout: () => null);
      await sub.cancel();
      if (best == null || best == '(none)') {
        done.complete(null);
      } else {
        done.complete(EngineResult(cp.clamp(-1000, 1000), best, pv));
      }
    });
    return done.future;
  }

  int _mpv = 1;

  /// Анализ с несколькими лучшими линиями. Оценка — для стороны, которая ходит;
  /// мат кодируется как ±(10000 − число ходов).
  Future<List<EngLine>> analyseMulti(String fen,
      {int ms = 500, int lines = 3}) {
    final done = Completer<List<EngLine>>();
    _lock = _lock.then((_) async {
      if (!ready) {
        done.complete(const []);
        return;
      }
      if (_mpv != lines) {
        _send('setoption name MultiPV value $lines');
        _mpv = lines;
      }
      final got = <int, EngLine>{};
      final end = Completer<String?>();
      final sub = _ctrl.stream.listen((l) {
        if (l.startsWith('info ') &&
            l.contains(' score ') &&
            !l.contains('bound')) {
          final k = int.tryParse(
                  RegExp(r' multipv (\d+)').firstMatch(l)?.group(1) ?? '1') ??
              1;
          final c = RegExp(r'score cp (-?\d+)').firstMatch(l);
          final mt = RegExp(r'score mate (-?\d+)').firstMatch(l);
          int? cp;
          if (c != null) {
            cp = int.parse(c.group(1)!);
          } else if (mt != null) {
            final n = int.parse(mt.group(1)!);
            cp = n > 0 ? 10000 - n : -10000 - n;
          }
          final p = RegExp(r' pv (.+)$').firstMatch(l);
          if (cp != null && p != null) {
            final pv = p.group(1)!;
            got[k] = EngLine(cp, pv.split(' ').first, pv);
          }
        } else if (l.startsWith('bestmove')) {
          if (!end.isCompleted) end.complete(l.split(' ')[1]);
        }
      });
      _send('position fen $fen');
      _send('go movetime $ms');
      final best = await end.future
          .timeout(Duration(milliseconds: ms + 4000), onTimeout: () => null);
      await sub.cancel();
      if (best == null || best == '(none)') {
        done.complete(const []);
      } else {
        final keys = got.keys.toList()..sort();
        done.complete([for (final k in keys) got[k]!]);
      }
    });
    return done.future;
  }

  Future<void> stop() async {
    ready = false;
    await _sub?.cancel();
    try {
      await _m.invokeMethod('stop', {'id': id});
    } catch (_) {}
  }
}
