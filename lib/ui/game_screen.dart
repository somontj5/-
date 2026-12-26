import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../games/arena.dart';
import '../games/games.dart';
import '../sfx.dart';
import '../theme.dart';

/// Запускает мини-игру. Возвращает номера участников по местам
/// или null, если вышли раньше.
Future<List<int>?> playGame(
        BuildContext context, GameInfo game, List<Fighter> fighters) =>
    Navigator.push<List<int>>(
        context,
        MaterialPageRoute(
            builder: (_) => GameScreen(game: game, fighters: fighters)));

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.game, required this.fighters});
  final GameInfo game;
  final List<Fighter> fighters;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Arena arena = widget.game.create(widget.fighters);
  late final Ticker _ticker;
  final _frame = ValueNotifier(0);
  Duration _last = Duration.zero;

  /// null — читаем правила; больше нуля — обратный отсчёт.
  double? _count;
  late final List<int> _rank = arena.ranking();
  bool _paused = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _ticker.isActive && !arena.done) {
      setState(() => _paused = true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    if (_paused) return;
    if (_count! > 0) {
      final before = _count!.ceil();
      _count = _count! - dt;
      if (_count! <= 0) {
        Sfx.play('go');
      } else if (_count!.ceil() != before) {
        Sfx.play('tick');
      }
      setState(() {});
      return;
    }
    arena.update(dt);
    arena.cues.toSet().forEach(Sfx.play);
    arena.cues.clear();
    _frame.value++;
    if (arena.done) {
      _ticker.stop();
      Sfx.play('win');
      setState(() {});
    }
  }

  void _start() {
    setState(() => _count = 3);
    Sfx.play('tick');
    _ticker.start();
  }

  bool get _live => _count != null && _count! <= 0 && !_paused && !arena.done;

  Widget _pad(int i) {
    if (i >= arena.n) return const Expanded(child: SizedBox());
    final f = arena.fighters[i];
    final color = Color(f.color);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: _Pad(
          key: ValueKey('pad-$i'),
          color: color,
          bot: f.bot,
          onDown: () {
            if (!_live) return;
            HapticFeedback.selectionClick();
            Sfx.play(switch (widget.game.id) {
              'rope' => 'jump',
              'duel' => 'shot',
              _ => 'tap',
            });
            arena.press(i);
          },
          onUp: () => arena.release(i),
          child: ValueListenableBuilder(
            valueListenable: _frame,
            builder: (_, __, ___) => FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                children: [
                  Icon(f.bot ? Icons.smart_toy : Icons.touch_app,
                      color: Colors.white, size: 34),
                  Text(arena.label(i),
                      style: const TextStyle(color: Colors.white, fontSize: 18)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlay() {
    if (arena.done) {
      final rank = _rank;
      return _card([
        const Text('Итоги', style: TextStyle(fontSize: 26)),
        for (var place = 0; place < rank.length; place++)
          Text('${place + 1}. ${arena.fighters[rank[place]].name}',
              style: TextStyle(
                  fontSize: 22,
                  color: Color(arena.fighters[rank[place]].color))),
        const SizedBox(height: 12),
        BigButton('Дальше', onTap: () => Navigator.pop(context, rank)),
      ]);
    }
    if (_paused) {
      return _card([
        const Text('Пауза', style: TextStyle(fontSize: 28)),
        const SizedBox(height: 12),
        BigButton('Продолжить', onTap: () => setState(() => _paused = false)),
        const SizedBox(height: 10),
        BigButton('Выйти', color: Pal.danger, onTap: () => Navigator.pop(context)),
      ]);
    }
    if (_count == null) {
      return _card([
        Icon(widget.game.icon, size: 40, color: Pal.orange),
        Text(widget.game.name, style: const TextStyle(fontSize: 28)),
        const SizedBox(height: 6),
        Text(widget.game.rules,
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 14),
        BigButton('Старт', icon: Icons.play_arrow, onTap: _start),
      ]);
    }
    if (_count! > 0) {
      return IgnorePointer(
        child: Center(
          child: Text('${_count!.ceil()}',
              style: const TextStyle(
                  fontSize: 130,
                  color: Colors.white,
                  shadows: [Shadow(color: Pal.ink, offset: Offset(5, 5))])),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _card(List<Widget> children) => Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Board2D(
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, children: children),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _count == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (arena.done) {
          Navigator.pop(context, _rank);
        } else {
          setState(() => _paused = true);
        }
      },
      child: Scaffold(
        backgroundColor: Pal.ink,
        body: SafeArea(
          child: Row(
            children: [
              SizedBox(width: 96, child: Column(children: [_pad(2), _pad(0)])),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FittedBox(
                        child: SizedBox.fromSize(
                          size: Arena.world,
                          child: ClipRect(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                  painter: _ArenaPainter(arena, _frame)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(child: _overlay()),
                    if (!arena.done && !_paused)
                      Positioned(
                        top: 2,
                        left: 2,
                        child: IconButton.filled(
                          style: IconButton.styleFrom(backgroundColor: Pal.ink),
                          icon: const Icon(Icons.pause, color: Colors.white),
                          onPressed: () => _count == null
                              ? Navigator.pop(context)
                              : setState(() => _paused = true),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(width: 96, child: Column(children: [_pad(3), _pad(1)])),
            ],
          ),
        ),
      ),
    );
  }
}

/// Кнопка игрока. Listener, а не GestureDetector: жмут все одновременно.
class _Pad extends StatefulWidget {
  const _Pad(
      {super.key,
      required this.color,
      required this.bot,
      required this.onDown,
      required this.onUp,
      required this.child});
  final Color color;
  final bool bot;
  final VoidCallback onDown;
  final VoidCallback onUp;
  final Widget child;

  @override
  State<_Pad> createState() => _PadState();
}

class _PadState extends State<_Pad> {
  int _fingers = 0;

  void _lift() {
    if (_fingers == 0) return;
    setState(() => _fingers--);
    if (_fingers == 0) widget.onUp();
  }

  @override
  Widget build(BuildContext context) {
    final down = _fingers > 0;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: widget.bot
          ? null
          : (_) {
              setState(() => _fingers++);
              widget.onDown();
            },
      onPointerUp: (_) => _lift(),
      onPointerCancel: (_) => _lift(),
      child: Container(
        width: double.infinity,
        alignment: Alignment.center,
        margin: EdgeInsets.only(top: down ? 5 : 0, bottom: down ? 0 : 5),
        decoration: BoxDecoration(
          color: widget.bot ? shade(widget.color, 0.45) : widget.color,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(color: shade(widget.color), offset: Offset(0, down ? 0 : 5))
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

class _ArenaPainter extends CustomPainter {
  _ArenaPainter(this.arena, Listenable repaint) : super(repaint: repaint);
  final Arena arena;

  @override
  void paint(Canvas canvas, Size size) => arena.paint(canvas);

  @override
  bool shouldRepaint(_ArenaPainter old) => old.arena != arena;
}
