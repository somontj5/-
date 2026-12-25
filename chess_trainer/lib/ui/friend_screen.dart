import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/analysis.dart';
import '../logic/clock.dart';
import '../logic/games.dart';
import '../logic/link.dart';
import '../main.dart' show games;
import 'board.dart';
import 'coach_panel.dart';
import 'game_layout.dart';
import 'review_screen.dart';
import 'theme.dart';

/// Партия с другом. [link] == null — на одном устройстве; иначе по сети,
/// [mine] — ваш цвет. Гость получает настройки партии от хозяина.
class FriendGameScreen extends StatefulWidget {
  final GameLink? link;
  final Side? mine;
  final bool started;
  final bool analysisOn;
  final bool comments; // комментарии во время партии
  final TimeControl time;
  final bool autoFlip; // на одном устройстве: поворачивать доску к ходящему
  const FriendGameScreen(
      {super.key,
      this.link,
      this.mine,
      this.started = true,
      this.analysisOn = false,
      this.comments = false,
      this.time = TimeControl.none,
      this.autoFlip = false});

  @override
  State<FriendGameScreen> createState() => _FriendGameScreenState();
}

class _FriendGameScreenState extends State<FriendGameScreen> with BoardTapper {
  @override
  ch.Chess game = ch.Chess();
  final LiveAnalysis analysis = LiveAnalysis();
  late ChessClock clock = _newClock(widget.time);
  final List<String> sans = [];
  late Side side = widget.mine ?? Side.white;
  bool offered = false;
  bool showResult = true;
  String? result;
  String detail = '';
  int? viewPly;
  late bool comments = widget.comments;
  bool flip = false; // доска повёрнута к чёрным (на одном устройстве)
  Timer? _flipTimer;
  late bool started = widget.started;
  String gameId = SavedGame.newId();
  late final bool isHost = widget.link?.isHost ?? true;

  bool get _net => widget.link != null;
  bool get _white => game.turn == ch.Color.WHITE;
  bool get _iAmWhite => side == Side.white;
  bool get _myTurn => !_net || (_white == _iAmWhite);
  bool get _connected => !_net || widget.link!.connected;

  ChessClock _newClock(TimeControl tc) => ChessClock(tc)..onFlag = _flag;

  SavedGame _record() => SavedGame(
      id: gameId,
      title: _net
          ? 'По сети · вы ${_iAmWhite ? 'белыми' : 'чёрными'}'
          : 'С другом на одном экране',
      result: result == null ? '' : '$result $detail'.trim(),
      white: !_net || _iAmWhite,
      sans: List.of(sans));

  void _save() {
    if (sans.isNotEmpty) games.save(_record());
  }

  void _review() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          ReviewScreen(sans: List.of(sans), white: !_net || _iAmWhite)));

  @override
  bool get canMove => started && result == null && _myTurn;

  @override
  bool get canPremove => _net && started && result == null && !_myTurn;

  @override
  ch.Color get myColor => _iAmWhite ? ch.Color.WHITE : ch.Color.BLACK;

  @override
  bool get viewingHistory => viewPly != null;

  @override
  void initState() {
    super.initState();
    widget.link?.onChange = _onLink;
    widget.link?.onMessage = _onNet;
    if (widget.analysisOn || widget.comments) analysis.setOn(true, sans);
  }

  @override
  void dispose() {
    _flipTimer?.cancel();
    widget.link?.onMessage = null;
    widget.link?.onChange = null;
    widget.link?.close();
    analysis.shutdown();
    analysis.dispose();
    clock.dispose();
    super.dispose();
  }

  /// Пока связи нет, часы стоят.
  void _onLink() {
    if (!mounted) return;
    setState(() {
      if (!_connected) {
        clock.run(null);
      } else if (result == null && sans.isNotEmpty) {
        clock.run(_white);
      }
    });
  }

  void _finish(String title, String why) {
    result = title;
    detail = why;
    showResult = true;
    offered = false;
    pre = null;
    selected = null;
    targets = {};
    clock.run(null);
    _save();
  }

  /// Победа стороны [white] — с вашей точки зрения по сети.
  void _win(bool white, String why) => _finish(
      _net
          ? (white == _iAmWhite ? 'Победа!' : 'Поражение')
          : 'Победили ${white ? 'белые' : 'чёрные'}',
      why);

  void _flag(bool white) {
    // По сети своё время считает только тот, у кого оно идёт.
    if (!mounted || result != null || (_net && white != _iAmWhite)) return;
    widget.link?.send({'t': 'flag'});
    setState(() => _win(!white, 'время вышло'));
  }

  void _push(ch.Move m, [int? moverMs]) {
    final white = _white;
    sans.add(game.move_to_san(m));
    game.make_move(m);
    moveFeedback(m);
    clock.moved(white);
    if (moverMs != null) clock.sync(white, Duration(milliseconds: moverMs));
    analysis.update(sans);
    if (game.in_checkmate) {
      _win(white, 'мат');
    } else if (game.game_over) {
      _finish('Ничья', game.in_stalemate ? 'пат' : '');
    } else {
      _save();
      _turnBoard();
    }
  }

  /// Поворот — после того, как фигура доехала, а не одновременно с ходом.
  void _turnBoard() {
    if (_net || !widget.autoFlip) return;
    _flipTimer?.cancel();
    _flipTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted) setState(() => flip = !_white);
    });
  }

  @override
  void onUserMove(ch.Move move) async {
    var m = move;
    if (m.promotion != null) {
      final ply = sans.length;
      final chosen = await pickPromotion(context, game, m);
      if (!mounted) return;
      if (chosen == null || result != null || sans.length != ply) {
        setState(() {});
        return;
      }
      m = chosen;
    }
    viewPly = null;
    final white = _white;
    setState(() => _push(m));
    widget.link?.send({
      't': 'move',
      'uci': '${m.fromAlgebraic}${m.toAlgebraic}${m.promotion?.name ?? ''}',
      if (clock.tc.timed) 'ms': clock.left(white).inMilliseconds,
    });
  }

  void _onNet(Map<String, dynamic> m) {
    if (!mounted) return;
    switch (m['t']) {
      case 'move':
        final u = m['uci'] as String? ?? '';
        final mv = u.length >= 4 ? moveFromUci(game, u) : null;
        if (mv != null && result == null) {
          setState(() {
            viewPly = null;
            offered = false;
            _push(mv, m['ms'] as int?);
            selected = null;
            targets = {};
          });
          if (result == null) runPremove();
          if (mounted) setState(() {});
        }
      case 'start':
        setState(() {
          // Цвет хозяина выбран им (в том числе случайно).
          if (!isHost) side = m['host'] == 'b' ? Side.white : Side.black;
          started = true;
          clock.dispose();
          clock = _newClock(TimeControl(
              m['sec'] as int? ?? 0, m['inc'] as int? ?? 0));
        });
        if (!isHost) setState(() => comments = m['com'] == true);
        if ((m['an'] == true || comments) && !analysis.on) {
          analysis.setOn(true, sans);
        }
      case 'resign':
        setState(() => _finish('Победа!', 'соперник сдался'));
      case 'flag':
        setState(() => _finish('Победа!', 'у соперника вышло время'));
      case 'draw':
        if (result != null) break;
        if (offered) {
          widget.link?.send({'t': 'drawok'});
          setState(() => _finish('Ничья', 'по соглашению'));
        } else {
          _askDraw();
        }
      case 'drawok':
        setState(() => _finish('Ничья', 'по соглашению'));
      case 'drawno':
        setState(() => offered = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Ничья отклонена')));
      case 'new':
        _restart();
      case 'closed':
        if (result == null) {
          setState(() => _finish('Друг вышел', ''));
        }
    }
  }

  Future<void> _askDraw() async {
    final ok = await confirm(context, 'Соперник предлагает ничью. Принять?');
    if (!mounted || result != null) return;
    widget.link?.send({'t': ok ? 'drawok' : 'drawno'});
    if (ok) setState(() => _finish('Ничья', 'по соглашению'));
  }

  /// Новая партия с теми же настройками; по сети цвета меняются.
  void _restart() {
    _flipTimer?.cancel();
    gameId = SavedGame.newId();
    setState(() {
      game = ch.Chess();
      sans.clear();
      result = null;
      offered = false;
      selected = null;
      targets = {};
      pre = null;
      viewPly = null;
      flip = false;
      clock.reset();
      if (_net) side = _iAmWhite ? Side.black : Side.white;
    });
    analysis.update(sans);
  }

  void _again() {
    widget.link?.send({'t': 'new'});
    _restart();
  }

  Future<void> _resign() async {
    if (!await confirm(context, 'Сдаться?') || !mounted || result != null) {
      return;
    }
    widget.link?.send({'t': 'resign'});
    // На одном экране сдаётся тот, чей ход.
    setState(() => _win(_net ? !_iAmWhite : !_white, 'соперник сдался'));
  }

  Future<void> _exit() async {
    if (result == null && sans.isNotEmpty) {
      if (!await confirm(context, 'Выйти из партии?') || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  void _view(int? v) => setState(() {
        viewPly = v;
        selected = null;
        targets = {};
        showResult = false;
      });

  int get shownPly => viewPly ?? sans.length;

  Widget _bar(bool white) => PlayerBar(
        name: _net
            ? (white == _iAmWhite ? 'Вы' : 'Друг')
            : (white ? 'Белые' : 'Чёрные'),
        white: white,
        game: game,
        clock: clock,
        active: result == null && started && _white == white,
      );

  @override
  Widget build(BuildContext context) {
    final shown = viewPly == null ? game : gameAt(sans, viewPly!);
    final flipped = _net ? !_iAmWhite : flip;
    final cur = viewPly ?? sans.length;
    final over = result != null;
    final waiting = !started
        ? 'Ждём начала партии…'
        : (!_connected && !over)
            ? 'Переподключаюсь…'
            : null;
    return Scaffold(
      body: ListenableBuilder(
        listenable: analysis,
        builder: (context, _) {
          final eval = analysis.evals[shownPly] ?? analysis.whiteCp;
          final last = lastMoveAt(sans, shownPly);
          return GameLayout(
            sans: sans,
            viewing: cur,
            coach: comments
                ? CoachPanel(
                    analysis: analysis,
                    sans: sans,
                    ply: shownPly,
                    who: (white) => _net
                        ? (white == _iAmWhite ? 'Ваш ход' : 'Ход друга')
                        : (white ? 'Белые' : 'Чёрные'),
                    human: (_) => true,
                  )
                : null,
            onView: (p) => _view(p >= sans.length ? null : p),
            banner: waiting == null
                ? null
                : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 10),
                    Text(waiting,
                        style: const TextStyle(
                            color: C.gold, fontWeight: FontWeight.w700)),
                  ]),
            top: _bar(flipped),
            bottom: _bar(!flipped),
            evalShare: analysis.on
                ? (eval == null ? 0.5 : winPct(eval) / 100)
                : null,
            board: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: BoardView(
                key: ValueKey(flipped),
                game: shown,
                draggable: true,
                flipped: flipped,
                selected: viewPly == null ? selected : null,
                targets: viewPly == null ? targets : const {},
                lastMove: last,
                premove: viewPly == null && pre != null ? {...pre!} : const {},
                badges: analysis.badgesAt(shownPly, last),
                onTap: handleTap,
              ),
            ),
            overlay: over && showResult
                ? ResultCard(
                    title: result!,
                    subtitle: detail,
                    onClose: () => setState(() => showResult = false),
                    onReview: sans.length >= 2 ? _review : null,
                    onAgain: _connected ? _again : null,
                  )
                : null,
            actions: [
              GameAction(Icons.arrow_back, 'Выйти', _exit),
              if (over)
                GameAction(Icons.emoji_events_outlined, 'Итог',
                    () => setState(() => showResult = true))
              else
                GameAction(Icons.flag_outlined, 'Сдаться',
                    sans.isEmpty ? null : _resign),
              if (_net && !over)
                GameAction(
                    Icons.handshake_outlined,
                    'Ничья',
                    offered || !started
                        ? null
                        : () {
                            widget.link?.send({'t': 'draw'});
                            setState(() => offered = true);
                          }),
              GameAction(Icons.chevron_left, 'Назад',
                  cur > 0 ? () => _view(cur - 1) : null),
              GameAction(
                  Icons.chevron_right,
                  'Вперёд',
                  cur < sans.length
                      ? () => _view(cur + 1 >= sans.length ? null : cur + 1)
                      : null),
            ],
          );
        },
      ),
    );
  }
}
