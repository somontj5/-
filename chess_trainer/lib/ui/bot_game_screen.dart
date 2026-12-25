import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';

import '../data/lines.dart';
import '../logic/analysis.dart';
import '../logic/clock.dart';
import '../logic/engine.dart';
import '../logic/games.dart';
import '../logic/uci.dart';
import '../main.dart' show games, progress;
import 'board.dart';
import 'coach_panel.dart';
import 'game_layout.dart';
import 'review_screen.dart';

/// Партия с ботом. Анализ включается только до начала партии.
class BotGameScreen extends StatefulWidget {
  final Side side;
  final int elo;
  final TimeControl time;
  final bool analysisOn;
  final bool comments; // комментарии во время партии
  final bool randomSide; // цвет выбран случайно: новая партия бросает заново
  const BotGameScreen(
      {super.key,
      required this.side,
      this.elo = 1600,
      this.time = TimeControl.none,
      this.analysisOn = false,
      this.comments = false,
      this.randomSide = false});

  @override
  State<BotGameScreen> createState() => _BotGameScreenState();
}

class _BotGameScreenState extends State<BotGameScreen> with BoardTapper {
  @override
  ch.Chess game = ch.Chess();
  late final BotBrain bot = BotBrain(progress, widget.side);
  late final ChessClock clock = ChessClock(widget.time)..onFlag = _flag;
  final UciEngine engine = UciEngine(1);
  final LiveAnalysis analysis = LiveAnalysis();
  final List<String> history = [];
  final List<String> sans = [];
  bool thinking = false;
  bool _gone = false;
  bool showResult = true;
  String? result;
  String detail = '';
  int? viewPly;
  final String gameId = SavedGame.newId();

  bool get _userWhite => widget.side == Side.white;
  late final BotLevel level = BotLevel.of(widget.elo);
  String get _botName => 'Бот ${level.label}';
  bool get _userTurn => (game.turn == ch.Color.WHITE) == _userWhite;

  void _save() {
    if (sans.isEmpty) return;
    games.save(SavedGame(
        id: gameId,
        title: '$_botName · вы ${_userWhite ? 'белыми' : 'чёрными'}',
        result: result ?? '',
        white: _userWhite,
        sans: List.of(sans)));
  }

  void _review() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReviewScreen(sans: List.of(sans), white: _userWhite)));

  @override
  bool get canMove => !thinking && result == null && _userTurn;

  @override
  bool get canPremove => thinking && result == null;

  @override
  ch.Color get myColor => _userWhite ? ch.Color.WHITE : ch.Color.BLACK;

  @override
  bool get viewingHistory => viewPly != null;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    if (widget.analysisOn || widget.comments) _startAnalysis();
    await engine.start(
        elo: level.uciElo,
        hash: level.max ? 128 : 16,
        threads: level.max ? UciEngine.maxThreads : 1);
    if (!mounted || _gone) return;
    if (!_userTurn) {
      _botMove();
    }
    setState(() {});
  }

  Future<void> _startAnalysis() async {
    await analysis.setOn(true, sans);
    if (mounted && analysis.unavailable) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Анализ недоступен на этом устройстве')));
    }
  }

  @override
  void dispose() {
    _gone = true;
    engine.stop();
    analysis.shutdown();
    analysis.dispose();
    clock.dispose();
    super.dispose();
  }

  void _finish(String title, String why) {
    result = title;
    detail = why;
    showResult = true;
    pre = null;
    selected = null;
    targets = {};
    clock.run(null);
    _save();
  }

  void _flag(bool white) {
    if (!mounted || result != null) return;
    setState(() => _finish(
        white == _userWhite ? 'Поражение' : 'Победа!', 'время вышло'));
  }

  void _push(ch.Move m) {
    final white = game.turn == ch.Color.WHITE;
    final san = game.move_to_san(m);
    sans.add(san);
    history.add(normSan(san));
    game.make_move(m);
    moveFeedback(m);
    clock.moved(white);
    analysis.update(sans);
    if (game.in_checkmate) {
      _finish(white == _userWhite ? 'Победа!' : 'Поражение', 'мат');
    } else if (game.game_over) {
      _finish('Ничья', game.in_stalemate ? 'пат' : '');
    } else {
      _checkLine();
      _save();
    }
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
    setState(() => _push(m));
    if (result == null) _botMove();
  }

  Future<void> _botMove() async {
    setState(() => thinking = true);
    // Сначала разбор вашего хода, потом поиск бота: вместе они делят ядра и
    // комментарий выходит менее точным. На часах не ждём.
    if (level.max && analysis.on && !widget.time.timed) {
      await analysis.az.eval(game.fen, ms: analysis.ms);
      if (!mounted || _gone || result != null) return;
    }
    final started = DateTime.now();
    // В цейтноте бот думает быстрее.
    var ms = level.ms;
    if (widget.time.timed) {
      final left = clock.left(!_userWhite).inMilliseconds;
      ms = (left ~/ 30).clamp(50, level.ms);
    }
    final c = await bot.chooseSmart(
        game, history, engine.ready ? engine : null,
        level: level, ms: ms);
    final spent = DateTime.now().difference(started).inMilliseconds;
    if (spent < 500) await Future.delayed(Duration(milliseconds: 500 - spent));
    if (!mounted || _gone || result != null) return;
    setState(() {
      _push(c.move);
      thinking = false;
      selected = null;
      targets = {};
    });
    if (result == null) runPremove();
    if (mounted) setState(() {});
  }

  /// Сообщает, что выученная линия разыграна до конца.
  void _checkLine() {
    for (final l in allLines) {
      if (l.side != widget.side || !progress.isUnlocked(l)) continue;
      for (final path in l.paths) {
        if (path.length == history.length &&
            List.generate(path.length, (i) => normSan(path[i])).join(' ') ==
                history.join(' ')) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
              content: Text(
                  '${l.isTrap ? 'Ловушка' : 'Дебют'} «${l.title}» разыгран${l.isTrap ? 'а' : ''}!')));
          return;
        }
      }
    }
  }

  Future<void> _resign() async {
    if (!await confirm(context, 'Сдаться?') || !mounted || result != null) {
      return;
    }
    setState(() => _finish('Поражение', 'вы сдались'));
  }

  Future<void> _exit() async {
    if (result == null && sans.isNotEmpty) {
      if (!await confirm(context, 'Выйти из партии?') || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  void _again() => Navigator.of(context).pushReplacement(MaterialPageRoute(
      builder: (_) => BotGameScreen(
          side: widget.randomSide ? randomSide() : widget.side,
          randomSide: widget.randomSide,
          elo: widget.elo,
          time: widget.time,
          analysisOn: widget.analysisOn,
          comments: widget.comments)));

  void _view(int? v) => setState(() {
        viewPly = v;
        selected = null;
        targets = {};
        showResult = false;
      });

  int get shownPly => viewPly ?? sans.length;

  Widget _bar(bool white) {
    final isBot = white != _userWhite;
    return PlayerBar(
      name: isBot ? _botName : 'Вы',
      white: white,
      game: game,
      clock: clock,
      active: result == null && (game.turn == ch.Color.WHITE) == white,
      thinking: isBot && thinking && result == null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = viewPly == null ? game : gameAt(sans, viewPly!);
    final cur = viewPly ?? sans.length;
    final over = result != null;
    return Scaffold(
      body: ListenableBuilder(
        listenable: analysis,
        builder: (context, _) {
          final eval = analysis.evals[shownPly] ?? analysis.whiteCp;
          return GameLayout(
            sans: sans,
            viewing: cur,
            coach: widget.comments
                ? CoachPanel(
                    analysis: analysis,
                    sans: sans,
                    ply: shownPly,
                    who: (white) => white == _userWhite ? 'Ваш ход' : 'Мой ход',
                    human: (white) => white == _userWhite,
                  )
                : null,
            onView: (p) => _view(p >= sans.length ? null : p),
            top: _bar(!_userWhite),
            bottom: _bar(_userWhite),
            evalShare: analysis.on
                ? (eval == null ? 0.5 : winPct(eval) / 100)
                : null,
            board: BoardView(
              game: shown,
              draggable: true,
              flipped: !_userWhite,
              selected: viewPly == null ? selected : null,
              targets: viewPly == null ? targets : const {},
              lastMove: lastMoveAt(sans, shownPly),
              premove: viewPly == null && pre != null ? {...pre!} : const {},
              // Свой значок не пропадает после ответа бота.
              badges: analysis.badgesAt(shownPly, lastMoveAt(sans, shownPly)),
              onTap: handleTap,
            ),
            overlay: over && showResult
                ? ResultCard(
                    title: result!,
                    subtitle: detail,
                    onClose: () => setState(() => showResult = false),
                    onReview: sans.length >= 2 ? _review : null,
                    onAgain: _again,
                  )
                : null,
            actions: [
              GameAction(Icons.arrow_back, 'Выйти', _exit),
              over
                  ? GameAction(Icons.emoji_events_outlined, 'Итог',
                      () => setState(() => showResult = true))
                  : GameAction(Icons.flag_outlined, 'Сдаться',
                      sans.isEmpty ? null : _resign),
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
