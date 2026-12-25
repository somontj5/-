import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/clock.dart';
import '../logic/engine.dart';
import '../logic/link.dart';
import '../logic/net.dart';
import '../logic/online.dart';
import 'bot_game_screen.dart';
import 'friend_screen.dart';
import 'theme.dart';

enum PlayMode { bot, local, network }

/// Вкладка «Играть»: режим, время и анализ выбираются до начала партии.
class PlayTab extends StatefulWidget {
  const PlayTab({super.key});

  @override
  State<PlayTab> createState() => _PlayTabState();
}

class _PlayTabState extends State<PlayTab> {
  // Выбор сохраняется при переключении вкладок.
  static PlayMode mode = PlayMode.bot;
  static TimeControl time = TimeControl.all[4];
  static bool analysis = false;
  static bool comments = true;
  static int elo = 1600;
  static Side? side = Side.white; // null — случайный цвет
  static bool autoFlip = false;
  static bool online = true; // «по сети»: интернет или общий Wi-Fi

  final ip = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    ip.dispose();
    super.dispose();
  }

  void _push(Widget w) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  Future<void> _join() async {
    final host = ip.text.trim();
    if (online && !OnlineSession.validCode(host)) {
      setState(() => error = 'Введите 6 цифр кода');
      return;
    }
    if (host.isEmpty) {
      setState(() => error = 'Введите адрес друга');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final net = online;
    try {
      final GameLink link;
      if (net) {
        final s = OnlineSession.guest(host);
        link = s;
        await _try(s, s.join);
      } else {
        final s = NetSession.guest(host);
        link = s;
        await _try(s, s.joinFirst);
      }
      if (!mounted) {
        link.close();
        return;
      }
      setState(() => busy = false);
      _push(FriendGameScreen(link: link, mine: Side.black, started: false));
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = net
              ? 'Игра не найдена. Проверьте код и интернет.'
              : 'Не удалось подключиться. Нужна одна Wi-Fi сеть.';
        });
      }
    }
  }

  Future<void> _try(GameLink link, Future<void> Function() connect) async {
    try {
      await connect();
    } catch (e) {
      await link.close();
      rethrow;
    }
  }

  Widget _head(String t) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 12,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w800,
        color: C.sub,
      ),
    ),
  );

  Widget _choice({
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
    double height = 48,
  }) => Semantics(
    selected: selected,
    button: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? C.green.withValues(alpha: 0.2) : C.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? C.green : Colors.transparent,
            width: 2,
          ),
        ),
        child: child,
      ),
    ),
  );

  Widget _row(List<Widget> items) => Row(
    children: [
      for (final (i, w) in items.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: w),
      ],
    ],
  );

  Widget _modeCard(PlayMode m, IconData icon, String label) => _choice(
    selected: mode == m,
    height: 76,
    onTap: () => setState(() {
      mode = m;
      error = null;
    }),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 28, color: mode == m ? C.green : C.sub),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _text(String s) => Text(
    s,
    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
  );

  Widget _switch(
    IconData icon,
    String label,
    bool v,
    ValueChanged<bool> f,
  ) => Material(
    color: C.surface,
    borderRadius: BorderRadius.circular(12),
    child: SwitchListTile(
      secondary: Icon(icon, color: v ? C.green : C.sub),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      value: v,
      onChanged: f,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        _row([
          _modeCard(PlayMode.bot, Icons.smart_toy_outlined, 'С ботом'),
          _modeCard(PlayMode.local, Icons.people_alt_outlined, 'Вдвоём'),
          _modeCard(PlayMode.network, Icons.wifi_tethering, 'По сети'),
        ]),
        if (mode == PlayMode.network) ...[
          const SizedBox(height: 8),
          _row([
            for (final (v, label) in const [
              (true, 'Интернет'),
              (false, 'Один Wi-Fi'),
            ])
              _choice(
                selected: online == v,
                onTap: () => setState(() {
                  online = v;
                  error = null;
                  ip.clear();
                }),
                child: _text(label),
              ),
          ]),
        ],
        _head('ВРЕМЯ'),
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          _row([
            for (final t in TimeControl.all.skip(r * 3).take(3))
              _choice(
                selected: time == t,
                onTap: () => setState(() => time = t),
                child: _text(t.label),
              ),
          ]),
        ],
        if (mode == PlayMode.bot) ...[
          _head('СИЛА БОТА'),
          for (var r = 0; r < 2; r++) ...[
            if (r > 0) const SizedBox(height: 8),
            _row([
              for (final l in BotLevel.all.skip(r * 5).take(5))
                _choice(
                  selected: elo == l.elo,
                  onTap: () => setState(() => elo = l.elo),
                  child: _text(l.label),
                ),
            ]),
          ],
        ],
        if (mode != PlayMode.local) ...[
          _head('ЦВЕТ'),
          _row([
            for (final (s, label) in const [
              (Side.white, 'Белые'),
              (null, 'Случайный'),
              (Side.black, 'Чёрные'),
            ])
              _choice(
                selected: side == s,
                onTap: () => setState(() => side = s),
                child: _text(label),
              ),
          ]),
        ],
        const SizedBox(height: 20),
        _switch(
          Icons.chat_bubble_outline,
          'Комментарии',
          comments,
          (v) => setState(() => comments = v),
        ),
        const SizedBox(height: 8),
        _switch(
          Icons.analytics_outlined,
          'Анализ ходов',
          analysis,
          (v) => setState(() => analysis = v),
        ),
        if (mode == PlayMode.local) ...[
          const SizedBox(height: 8),
          _switch(
            Icons.screen_rotation_alt,
            'Поворачивать доску',
            autoFlip,
            (v) => setState(() => autoFlip = v),
          ),
        ],
        const SizedBox(height: 20),
        if (mode != PlayMode.network)
          ChunkyButton(
            icon: Icons.play_arrow_rounded,
            label: 'Играть',
            onPressed: () => _push(
              mode == PlayMode.bot
                  ? BotGameScreen(
                      side: side ?? randomSide(),
                      randomSide: side == null,
                      elo: elo,
                      time: time,
                      analysisOn: analysis,
                      comments: comments,
                    )
                  : FriendGameScreen(
                      time: time,
                      analysisOn: analysis,
                      comments: comments,
                      autoFlip: autoFlip,
                    ),
            ),
          )
        else ...[
          ChunkyButton(
            icon: Icons.add,
            label: 'Создать игру',
            onPressed: () => _push(_HostScreen(
                time: time,
                analysis: analysis,
                comments: comments,
                online: online,
                side: side ?? randomSide())),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: ip,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: online ? 'Код игры' : 'Адрес друга',
              hintText: online ? '6 цифр' : '192.168.1.5',
              errorText: error,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          // Время и анализ в этом случае задаёт хозяин игры.
          ChunkyButton(
            primary: false,
            icon: Icons.login,
            label: busy ? 'Подключаюсь…' : 'Подключиться',
            onPressed: busy ? null : _join,
          ),
        ],
      ],
    );
  }
}

class _HostScreen extends StatefulWidget {
  final TimeControl time;
  final bool analysis;
  final bool comments;
  final Side side;
  final bool online;
  const _HostScreen(
      {required this.time,
      required this.analysis,
      required this.comments,
      required this.side,
      required this.online});

  @override
  State<_HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<_HostScreen> {
  late final GameLink host =
      widget.online ? OnlineSession.host() : NetSession.host();
  List<String> addrs = []; // код игры или адреса в Wi-Fi
  String? error;
  bool handedOver = false;
  bool ready = false;

  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    try {
      final h = host;
      List<String> a;
      if (h is OnlineSession) {
        await h.startHost();
        a = [h.code];
      } else {
        await (h as NetSession).startHost();
        a = await NetSession.localAddresses();
      }
      if (mounted) {
        setState(() {
          addrs = a;
          ready = true;
        });
      }
      await host.firstConnected;
      if (mounted) _start();
    } catch (_) {
      if (mounted) {
        setState(() => error = widget.online
            ? 'Нет связи с сервером. Проверьте интернет.'
            : 'Порт ${NetSession.port} занят');
      }
    }
  }

  /// Друг подключился — партия начинается сразу с выбранными настройками.
  void _start() {
    handedOver = true;
    host.send({
      't': 'start',
      'host': widget.side == Side.white ? 'w' : 'b',
      'an': widget.analysis,
      'com': widget.comments,
      'sec': widget.time.seconds,
      'inc': widget.time.inc,
    });
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => FriendGameScreen(
          link: host,
          mine: widget.side,
          time: widget.time,
          analysisOn: widget.analysis,
          comments: widget.comments,
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (!handedOver) host.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.time.label}${widget.analysis ? ' · анализ' : ''}',
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(widget.online ? 'Код игры' : 'Ваш адрес',
                  style: const TextStyle(color: C.sub)),
              const SizedBox(height: 8),
              if (addrs.isEmpty)
                Text(
                  widget.online
                      ? (error == null ? 'Создаю…' : '')
                      : (ready ? 'Нет Wi-Fi сети' : ''),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              for (final a in addrs)
                SelectableText(
                  a,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: C.gold,
                  ),
                ),
              const SizedBox(height: 28),
              if (error != null)
                Text(error!, style: const TextStyle(color: C.red))
              else ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 10),
                const Text('Жду друга…', style: TextStyle(color: C.sub)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
