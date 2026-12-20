import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/analysis.dart';
import '../logic/net.dart';
import 'analysis_panel.dart';
import 'board.dart';
import 'theme.dart';

/// Игра с другом: на одном устройстве или по локальной сети (Wi-Fi / точка доступа).
class FriendHome extends StatefulWidget {
  const FriendHome({super.key});

  @override
  State<FriendHome> createState() => _FriendHomeState();
}

class _FriendHomeState extends State<FriendHome> {
  final ip = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    ip.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final host = ip.text.trim();
    if (host.isEmpty) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final link = await NetLink.connect(host);
      if (!mounted) {
        link.close();
        return;
      }
      setState(() => busy = false);
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => FriendGameScreen(link: link, mine: Side.black)));
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Не удалось подключиться. Проверьте адрес и что оба устройства в одной сети.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Игра с другом')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        children: [
          _card('На одном устройстве',
              'Передавайте телефон друг другу. Доску можно разворачивать.'),
          const SizedBox(height: 8),
          ChunkyButton(
            icon: Icons.phone_android,
            label: 'Играть на одном экране',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FriendGameScreen())),
          ),
          const SizedBox(height: 22),
          _card('По локальной сети',
              'Оба телефона должны быть в одной Wi-Fi сети или один раздаёт точку доступа. Интернет не нужен.'),
          const SizedBox(height: 8),
          ChunkyButton(
            primary: false,
            icon: Icons.wifi_tethering,
            label: 'Создать игру (вы — белые)',
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const _HostScreen())),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: ip,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Адрес друга, например 192.168.1.5',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          ChunkyButton(
            primary: false,
            icon: Icons.login,
            label: busy ? 'Подключаюсь…' : 'Подключиться (вы — чёрные)',
            onPressed: busy ? null : _join,
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(error!, style: const TextStyle(color: C.red, fontSize: 13)),
            ),
        ],
      ),
    );
  }

  Widget _card(String t, String s) => Container(
        padding: const EdgeInsets.all(14),
        decoration:
            BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 4),
          Text(s, style: const TextStyle(color: C.sub, height: 1.35, fontSize: 13.5)),
        ]),
      );
}

class _HostScreen extends StatefulWidget {
  const _HostScreen();

  @override
  State<_HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<_HostScreen> {
  final host = NetHost();
  List<String> addrs = [];
  String? error;
  bool handedOver = false;

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    try {
      await host.start();
      final a = await NetLink.localAddresses();
      if (mounted) setState(() => addrs = a);
      final link = await host.link;
      if (!mounted) {
        link.close();
        return;
      }
      handedOver = true;
      await host.close();
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) => FriendGameScreen(link: link, mine: Side.white)));
    } catch (e) {
      if (mounted) {
        setState(() => error = 'Не удалось открыть порт ${NetLink.port}. Закройте другие игры и повторите.');
      }
    }
  }

  @override
  void dispose() {
    if (!handedOver) host.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ожидание друга')),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Скажите другу ваш адрес — он введёт его в поле «Адрес друга».',
              style: TextStyle(fontSize: 15, height: 1.4)),
          const SizedBox(height: 16),
          if (addrs.isEmpty && error == null)
            const Text('Адрес не найден. Подключитесь к Wi-Fi или включите точку доступа.',
                style: TextStyle(color: C.sub)),
          for (final a in addrs)
            SelectableText(a,
                style: const TextStyle(
                    fontSize: 30, fontWeight: FontWeight.w900, color: C.gold)),
          const SizedBox(height: 20),
          if (error != null)
            Text(error!, style: const TextStyle(color: C.red))
          else
            const Row(children: [
              SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 12),
              Text('Жду подключения…', style: TextStyle(color: C.sub)),
            ]),
        ]),
      ),
    );
  }
}

/// Партия. [link] == null — на одном устройстве; иначе по сети, [mine] — ваш цвет.
class FriendGameScreen extends StatefulWidget {
  final NetLink? link;
  final Side? mine;
  const FriendGameScreen({super.key, this.link, this.mine});

  @override
  State<FriendGameScreen> createState() => _FriendGameScreenState();
}

class _FriendGameScreenState extends State<FriendGameScreen> with BoardTapper {
  @override
  ch.Chess game = ch.Chess();
  final LiveAnalysis analysis = LiveAnalysis();
  final List<String> sans = [];
  Set<String> last = {};
  List<String>? arrow;
  late Side side = widget.mine ?? Side.white;
  bool turnFlip = false;
  bool offered = false;
  String? result;
  String? note;

  bool get _net => widget.link != null;
  bool get _white => game.turn == ch.Color.WHITE;
  bool get _myTurn => !_net || (_white == (side == Side.white));

  @override
  bool get canMove => result == null && !game.game_over && _myTurn;

  @override
  void initState() {
    super.initState();
    widget.link?.onMessage = _onNet;
  }

  @override
  void dispose() {
    widget.link?.onMessage = null;
    widget.link?.close();
    analysis.shutdown();
    analysis.dispose();
    super.dispose();
  }

  void _push(ch.Move m) {
    sans.add(game.move_to_san(m));
    last = {m.fromAlgebraic, m.toAlgebraic};
    arrow = null;
    final uci = '${m.fromAlgebraic}${m.toAlgebraic}${m.promotion ?? ''}';
    game.make_move(m);
    analysis.update(sans);
    _end();
    _lastUci = uci;
  }

  String _lastUci = '';

  void _end() {
    if (game.in_checkmate) {
      final whiteWon = !_white;
      result = 'Мат. Победили ${whiteWon ? 'белые' : 'чёрные'}.';
    } else if (game.game_over) {
      result = 'Ничья.';
    }
  }

  @override
  void onUserMove(ch.Move move) {
    _push(move);
    widget.link?.send({'t': 'move', 'uci': _lastUci});
    setState(() {});
  }

  void _onNet(Map<String, dynamic> m) {
    if (!mounted) return;
    switch (m['t']) {
      case 'move':
        final u = m['uci'] as String? ?? '';
        final mv = u.length >= 4 ? moveFromUci(game, u) : null;
        if (mv != null && result == null) {
          setState(() => _push(mv));
        }
      case 'resign':
        setState(() => result = 'Соперник сдался. Вы победили!');
      case 'draw':
        if (offered) {
          widget.link?.send({'t': 'drawok'});
          setState(() => result = 'Ничья по соглашению.');
        } else {
          _askDraw();
        }
      case 'drawok':
        setState(() => result = 'Ничья по соглашению.');
      case 'new':
        _restart(swap: true);
      case 'closed':
        if (result == null) {
          setState(() {
            result = 'Соединение потеряно.';
            note = 'Друг вышел или пропала сеть.';
          });
        }
    }
  }

  Future<void> _askDraw() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Соперник предлагает ничью'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отказать')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Принять')),
        ],
      ),
    );
    if (!mounted) return;
    if (ok == true) {
      widget.link?.send({'t': 'drawok'});
      setState(() => result = 'Ничья по соглашению.');
    }
  }

  void _restart({required bool swap}) {
    setState(() {
      game = ch.Chess();
      sans.clear();
      last = {};
      arrow = null;
      result = null;
      note = null;
      offered = false;
      selected = null;
      targets = {};
      if (_net && swap) side = side == Side.white ? Side.black : Side.white;
    });
    analysis.update(sans);
  }

  Future<void> _resign() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(_net ? 'Сдаться?' : 'Завершить партию?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Нет')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Да')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (_net) {
      widget.link?.send({'t': 'resign'});
      setState(() => result = 'Вы сдались.');
    } else {
      Navigator.of(context).pop();
    }
  }

  void _showBest() {
    final u = analysis.bestUci;
    if (u == null || u.length < 4) return;
    setState(() => arrow = [u.substring(0, 2), u.substring(2, 4)]);
  }

  bool get _flipped {
    if (_net) return side == Side.black;
    return turnFlip && !_white;
  }

  @override
  Widget build(BuildContext context) {
    final String status = result ??
        (_net
            ? (_myTurn ? 'Ваш ход.' : 'Ход соперника…')
            : 'Ход ${_white ? 'белых' : 'чёрных'}.');
    return Scaffold(
      appBar: AppBar(
        title: Text(_net
            ? 'Сеть · вы ${side == Side.white ? 'белыми' : 'чёрными'}'
            : 'Игра на одном экране'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 20),
        children: [
          BoardView(
            game: game,
            flipped: _flipped,
            selected: selected,
            targets: targets,
            lastMove: last,
            arrow: arrow,
            onTap: handleTap,
          ),
          const SizedBox(height: 10),
          MessagePanel(
              text: status,
              color: result != null ? C.blue : (_myTurn ? C.green : C.sub)),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(note!, style: const TextStyle(color: C.sub, fontSize: 12)),
            ),
          if (!_net)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Поворачивать доску к чёрным', style: TextStyle(fontSize: 14)),
              value: turnFlip,
              onChanged: (v) => setState(() => turnFlip = v),
            ),
          if (sans.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
                sans.asMap().entries.map((e) =>
                    e.key.isEven ? '${e.key ~/ 2 + 1}.${e.value}' : e.value).join(' '),
                style: const TextStyle(color: C.sub, fontSize: 13, height: 1.4)),
          ],
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: analysis,
            builder: (context, _) => AnalysisPanel(
              a: analysis,
              game: game,
              sans: sans,
              showBest: _myTurn && result == null,
              onBest: _showBest,
              onToggle: (v) async {
                await analysis.setOn(v, sans);
                if (mounted) setState(() {});
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: ChunkyButton(
                primary: false,
                icon: Icons.flag_outlined,
                label: _net ? 'Сдаться' : 'Выйти',
                onPressed: result != null && !_net
                    ? () => Navigator.of(context).pop()
                    : (result == null ? _resign : () => Navigator.of(context).pop()),
              ),
            ),
            if (_net && result == null) ...[
              const SizedBox(width: 10),
              Expanded(
                child: ChunkyButton(
                  primary: false,
                  icon: Icons.handshake_outlined,
                  label: offered ? 'Предложено' : 'Ничья',
                  onPressed: offered
                      ? null
                      : () {
                          widget.link?.send({'t': 'draw'});
                          setState(() => offered = true);
                        },
                ),
              ),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: ChunkyButton(
                icon: Icons.refresh,
                label: 'Новая',
                onPressed: () {
                  widget.link?.send({'t': 'new'});
                  _restart(swap: true);
                },
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
