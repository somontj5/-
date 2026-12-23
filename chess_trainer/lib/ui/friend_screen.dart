import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/analysis.dart';
import '../logic/games.dart';
import '../logic/net.dart';
import '../main.dart' show games;
import 'analysis_panel.dart';
import 'board.dart';
import 'review_screen.dart';
import 'theme.dart';

/// Игра с другом: на одном устройстве или по локальной сети (Wi-Fi / точка доступа).
class FriendHome extends StatefulWidget {
  /// Внутри вкладки «Играть» — без своей шапки.
  final bool embedded;
  const FriendHome({super.key, this.embedded = false});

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
      final link = NetSession.guest(host);
      try {
        await link.joinFirst();
      } catch (e) {
        await link.close();
        rethrow;
      }
      if (!mounted) {
        link.close();
        return;
      }
      setState(() => busy = false);
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => FriendGameScreen(
              link: link, mine: Side.black, started: false)));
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
      appBar: widget.embedded
          ? null
          : AppBar(title: const Text('Игра с другом')),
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
  final host = NetSession.host();
  List<String> addrs = [];
  String? error;
  bool handedOver = false;
  bool guestIn = false;
  bool analysisOn = false;

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    try {
      await host.startHost();
      host.onChange = () {
        if (mounted) setState(() {});
      };
      final a = await NetSession.localAddresses();
      if (mounted) setState(() => addrs = a);
      await host.firstConnected;
      if (mounted) setState(() => guestIn = true);
    } catch (e) {
      if (mounted) {
        setState(() => error =
            'Не удалось открыть порт ${NetSession.port}. Закройте другие игры и повторите.');
      }
    }
  }

  void _start() {
    handedOver = true;
    host.send({'t': 'start', 'an': analysisOn});
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => FriendGameScreen(
            link: host, mine: Side.white, started: true, analysisOn: analysisOn)));
  }

  @override
  void dispose() {
    if (!handedOver) host.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(guestIn ? 'Друг подключился' : 'Ожидание друга')),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!guestIn) ...[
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
          ] else ...[
            Text(host.connected ? 'Связь есть.' : 'Связь пропала, жду возвращения друга…',
                style: TextStyle(
                    fontSize: 15, color: host.connected ? C.green : C.gold)),
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Анализ партии для обоих',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text(
                  'Значки ходов (блестящий, ошибка, зевок…) и оценка. Включить можно только сейчас, до начала партии.',
                  style: TextStyle(fontSize: 12.5)),
              value: analysisOn,
              onChanged: (v) => setState(() => analysisOn = v),
            ),
            const SizedBox(height: 16),
            ChunkyButton(
              icon: Icons.play_arrow,
              label: 'Начать партию (вы — белые)',
              onPressed: host.connected ? _start : null,
            ),
          ],
        ]),
      ),
    );
  }
}

/// Партия. [link] == null — на одном устройстве; иначе по сети, [mine] — ваш цвет.
class FriendGameScreen extends StatefulWidget {
  final NetSession? link;
  final Side? mine;
  final bool started;
  final bool analysisOn;
  const FriendGameScreen(
      {super.key,
      this.link,
      this.mine,
      this.started = true,
      this.analysisOn = false});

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
  int? viewPly;
  late bool started = widget.started;
  String gameId = SavedGame.newId();

  void _save() => games.save(_record());

  SavedGame _record() => SavedGame(
      id: gameId,
      title: _net
          ? 'По сети · вы ${side == Side.white ? 'белыми' : 'чёрными'}'
          : 'С другом на одном экране',
      result: result ?? '',
      white: !_net || side == Side.white,
      sans: List.of(sans));

  void _review() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReviewScreen(
          sans: List.of(sans), white: !_net || side == Side.white)));
  late final bool isHost = widget.link?.isHost ?? true;

  bool get _net => widget.link != null;
  bool get _white => game.turn == ch.Color.WHITE;
  bool get _myTurn => !_net || (_white == (side == Side.white));

  @override
  bool get canMove => started && result == null && !game.game_over && _myTurn;

  @override
  bool get canPremove => _net && started && result == null && !game.game_over && !_myTurn;

  @override
  ch.Color get myColor => side == Side.white ? ch.Color.WHITE : ch.Color.BLACK;

  @override
  bool get viewingHistory => viewPly != null;

  @override
  void initState() {
    super.initState();
    widget.link?.onMessage = _onNet;
    widget.link?.onChange = () {
      if (mounted) setState(() {});
    };
    if (widget.analysisOn) analysis.setOn(true, sans);
  }

  @override
  void dispose() {
    // Итог без хода (сдача, ничья) тоже попадает в историю.
    if (result != null && sans.isNotEmpty) {
      final g = _record();
      WidgetsBinding.instance.addPostFrameCallback((_) => games.save(g));
    }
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
    _save();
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
    viewPly = null;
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
          setState(() {
            _push(mv);
            selected = null;
            targets = {};
          });
          if (result == null) runPremove();
          if (mounted) setState(() {});
        }
      case 'start':
        setState(() => started = true);
        if (m['an'] == true && !analysis.on) analysis.setOn(true, sans);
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
            result = 'Друг вышел из партии.';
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
    _save();
    gameId = SavedGame.newId();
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
      pre = null;
      viewPly = null;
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

  int get shownPly => viewPly ?? sans.length;
  ch.Chess get shown => viewPly == null ? game : gameAt(sans, viewPly!);

  @override
  Widget build(BuildContext context) {
    final String status = result ??
        (!started
            ? 'Ждём, когда хозяин начнёт партию…'
            : _net
            ? (_myTurn ? 'Ваш ход.' : 'Ход соперника… (можно выбрать ход заранее)')
            : 'Ход ${_white ? 'белых' : 'чёрных'}.');
    return Scaffold(
      appBar: AppBar(
        title: Text(_net
            ? 'Сеть · вы ${side == Side.white ? 'белыми' : 'чёрными'}'
            : 'Игра на одном экране'),
      ),
      body: GameBody(
        children: [
          if (_net && !widget.link!.connected && result == null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: C.gold.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10)),
              child: const Row(children: [
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 10),
                Expanded(
                    child: Text('Связь потеряна. Переподключаюсь, партия сохранена…',
                        style: TextStyle(fontSize: 13))),
              ]),
            ),
          // Доска слушает анализ: значок появляется сразу, без нажатий.
          ListenableBuilder(
            listenable: analysis,
            builder: (context, _) => BoardView(
            game: shown,
            flipped: _flipped,
            selected: viewPly == null ? selected : null,
            targets: viewPly == null ? targets : const {},
            lastMove: lastMoveAt(sans, shownPly),
            arrow: viewPly == null ? arrow : null,
            premove: viewPly == null && pre != null ? {...pre!} : const {},
            badges: analysis.badgesAt(shownPly, lastMoveAt(sans, shownPly)),
            onTap: handleTap,
          ),
          ),
          const SizedBox(height: 8),
          HistoryBar(
              total: sans.length,
              viewPly: viewPly,
              onView: (v) => setState(() {
                    viewPly = v;
                    selected = null;
                    targets = {};
                  })),
          const SizedBox(height: 8),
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
              viewPly: viewPly,
              canToggle: !_net || (isHost && sans.isEmpty && !started),
              lockedNote: _net
                  ? (analysis.on
                      ? 'Анализ включил хозяин перед партией.'
                      : 'Анализ в сетевой партии включает хозяин до её начала.')
                  : null,
              onBest: _showBest,
              onToggle: (v) async {
                await analysis.setOn(v, sans);
                if (mounted) setState(() {});
              },
            ),
          ),
          if (sans.length >= 2 &&
              (!_net || result != null || game.game_over)) ...[
            const SizedBox(height: 12),
            ChunkyButton(
              primary: false,
              icon: Icons.analytics_outlined,
              label: 'Разбор партии',
              onPressed: _review,
            ),
          ],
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
