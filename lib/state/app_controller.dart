import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../games/games.dart';
import '../models/board.dart';
import '../models/models.dart';
import '../sfx.dart';

class Notice {
  Notice(this.text, {this.severe = false});
  final String text;

  /// Важные события (смерть игрока, победа) показываем окном, а не плашкой.
  final bool severe;
}

/// Вся логика партии. UI только вызывает методы и перерисовывается.
class AppController extends ChangeNotifier {
  AppController(this._prefs) {
    _load();
  }

  final SharedPreferences _prefs;

  @visibleForTesting
  SharedPreferences get prefsForTest => _prefs;
  final Random _rng = Random();

  Settings settings = Settings();
  Match? match;

  /// true — пользователь вышел в меню, не завершая партию.
  bool showHome = false;
  List<String> savedNames = [];

  final List<String> _undo = [];
  final List<Notice> notices = [];

  static const _kMatch = 'match_v3';
  static const _kSettings = 'settings_v3';
  static const _kNames = 'names_v3';

  // ---------------------------------------------------------------- хранение

  void _load() {
    try {
      final s = _prefs.getString(_kSettings);
      if (s != null) {
        settings = Settings.fromJson(jsonDecode(s) as Map<String, dynamic>);
      }
      final m = _prefs.getString(_kMatch);
      if (m != null) {
        match = Match.fromJson(jsonDecode(m) as Map<String, dynamic>);
      }
      savedNames = _prefs.getStringList(_kNames) ?? [];
    } catch (e) {
      // Повреждённые данные не должны ронять приложение.
      if (kDebugMode) debugPrint('load failed: $e');
      match = null;
    }
  }

  void _save() {
    _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
    final m = match;
    if (m == null) {
      _prefs.remove(_kMatch);
    } else {
      _prefs.setString(_kMatch, jsonEncode(m.toJson()));
    }
    _prefs.setStringList(_kNames, savedNames);
  }

  void _commit() {
    _save();
    notifyListeners();
  }

  void _snapshot() {
    final m = match;
    if (m == null) return;
    _undo.add(jsonEncode(m.toJson()));
    if (_undo.length > 60) _undo.removeAt(0);
  }

  bool get canUndo => _undo.isNotEmpty && match != null;

  void undo() {
    if (!canUndo) return;
    match = Match.fromJson(jsonDecode(_undo.removeLast()) as Map<String, dynamic>);
    notices
      ..clear()
      ..add(Notice('Последнее действие отменено.'));
    _commit();
  }

  List<Notice> takeNotices() {
    final out = List<Notice>.of(notices);
    notices.clear();
    return out;
  }

  void _note(String text, {bool severe = false}) =>
      notices.add(Notice(text, severe: severe));

  void _log(String text) {
    final m = match!;
    m.log.add('Раунд ${m.round}: $text');
    if (m.log.length > 300) m.log.removeAt(0);
  }

  void updateSettings(void Function(Settings s) change) {
    change(settings);
    _commit();
  }

  /// Игры для рулетки: прошлая не повторяется.
  List<GameInfo> get wheelGames =>
      allGames.where((g) => g.id != match?.lastGameId).toList();

  // ----------------------------------------------------------------- партия

  void startMatch(List<({String name, int color})> setup,
      {Set<int> bots = const {}}) {
    _undo.clear();
    final players = <Player>[
      for (var i = 0; i < setup.length; i++)
        Player(
          id: 'p$i',
          name: setup[i].name.trim().isEmpty
              ? 'Игрок ${i + 1}'
              : setup[i].name.trim(),
          color: setup[i].color,
          lives: settings.maxLives,
          bot: bots.contains(i),
        ),
    ];
    savedNames = players.map((p) => p.name).toList();
    showHome = false;
    match = Match(
      players: players,
      order: players.map((p) => p.id).toList(),
      chestNo: 1 + _rng.nextInt(6),
    );
    _log('Партия началась. Сундуков для победы: ${settings.chestsToWin}.');
    _commit();
  }

  void leaveToMenu() {
    showHome = true;
    notifyListeners();
  }

  void resumeMatch() {
    showHome = false;
    notifyListeners();
  }

  void abandonMatch() {
    showHome = false;
    match = null;
    _undo.clear();
    notices.clear();
    _commit();
  }

  int get chestCost => settings.chestCost;

  bool canOpenChest(Player p) => p.points >= settings.chestCost;

  void openChest(Player p) {
    final m = match!;
    final cost = settings.chestCost;
    if (p.points < cost) {
      _note('${p.name}: не хватает ${cost - p.points} оч. на сундук ($cost).');
      notifyListeners();
      return;
    }
    _snapshot();
    p.points -= cost;
    p.chests += 1;
    _log('${p.name} открыл сундук за $cost оч. '
        'Сундуков: ${p.chests}/${settings.chestsToWin}.');
    if (p.chests >= settings.chestsToWin) {
      m.phase = Phase.finished;
      m.winnerId = p.id;
      _note('${p.name} собрал нужное число сундуков и побеждает!', severe: true);
    } else {
      _note('${p.name} открывает сундук: -$cost оч. '
          '(${p.chests}/${settings.chestsToWin}).');
    }
    Sfx.play(m.phase == Phase.finished ? 'win' : 'chest');
    _commit();
  }

  /// Бросок кубиков по выбору. Ничего не сохраняет.
  List<int> rollDice(int count) =>
      [for (var i = 0; i < count; i++) 1 + _rng.nextInt(6)];

  // ----------------------------------------------------------- поле на экране

  bool get _canAct {
    final m = match;
    return m != null && m.phase == Phase.board;
  }

  /// Бросок на ход. Один раз за ход.
  void rollMove() {
    if (!_canAct || match!.dice != null) return;
    match!
      ..dice = rollDice(settings.diceCount)
      ..event = null;
    Sfx.play('dice');
    _commit();
  }

  /// Клетки, на которые текущий игрок может пойти после броска.
  Set<int> get moveTargets {
    if (!_canAct) return {};
    final m = match!;
    if (m.dice == null || m.moved) return {};
    return Board.reachable(
      m.current.position,
      m.dice!.fold(0, (a, b) => a + b),
      stopAt: settings.stopAtChest ? Board.chestNode(m.chestNo) : null,
    );
  }

  void moveTo(int node) {
    if (!moveTargets.contains(node)) return;
    final m = match!;
    final p = m.current;
    _snapshot();
    p.position = node;
    m.moved = true;
    final cell = Board.nodes[node];
    final String text;
    switch (cell.cell) {
      case Cell.plus1 || Cell.plus2 || Cell.minus1 || Cell.minus2:
        final delta = switch (cell.cell) {
          Cell.plus1 => 1,
          Cell.plus2 => 2,
          Cell.minus1 => -1,
          _ => -2,
        };
        final before = p.points;
        p.points = max(0, p.points + delta);
        text = '${p.name}: ${delta > 0 ? '+' : '-'}${delta.abs()} оч. '
            '(было $before, стало ${p.points}).';
      case Cell.card:
        text = '${p.name} берёт карточку «${_drawCard(p).title}».';
      case Cell.damage:
        final shielded = p.shield;
        _damage(p, 1, 'клетка урона');
        text = shielded
            ? '${p.name}: щит спас от урона.'
            : '${p.name} попал на урон и теряет жизнь.';
      case Cell.chest:
        text = cell.chestNo != m.chestNo
            ? '${p.name}: здесь пусто, сундук на точке ${m.chestNo}.'
            : canOpenChest(p)
                ? '${p.name} дошёл до сундука. Его можно открыть.'
                : '${p.name} у сундука, но не хватает '
                    '${settings.chestCost - p.points} оч.';
      case Cell.start || Cell.checkpoint || Cell.empty:
        text = '${p.name}: спокойная клетка.';
    }
    m.event = text;
    _log(text);
    final sound = switch (cell.cell) {
      Cell.plus1 || Cell.plus2 => 'coin',
      Cell.minus1 || Cell.minus2 => 'bad',
      Cell.card => 'card',
      Cell.damage => 'hurt',
      _ => null,
    };
    // звук клетки — когда фишка до неё дойдёт
    if (sound != null) {
      final steps = m.dice!.fold(0, (a, b) => a + b);
      Sfx.play(sound, delayMs: min(230 * steps, 2000));
    }
    _commit();
  }

  CardType _drawCard(Player p) {
    final card = CardType.values[_rng.nextInt(CardType.values.length)];
    p.cards.add(card);
    return card;
  }

  /// Текущий игрок стоит на сундуке и может его открыть.
  bool get canOpenBoardChest {
    if (!_canAct) return false;
    final m = match!;
    return m.current.position == Board.chestNode(m.chestNo) &&
        canOpenChest(m.current);
  }

  void openBoardChest() {
    if (!canOpenBoardChest) return;
    final m = match!;
    openChest(m.current);
    // Сундук переезжает на другую точку.
    // Под чью-то фишку не ставим, пока есть свободные точки.
    var others = [
      for (var i = 1; i <= 6; i++)
        if (i != m.chestNo &&
            m.players.every((p) => p.position != Board.chestNode(i)))
          i
    ];
    if (others.isEmpty) {
      others = [for (var i = 1; i <= 6; i++) if (i != m.chestNo) i];
    }
    m.chestNo = others[_rng.nextInt(others.length)];
    m.event = '${m.current.name} открыл сундук. '
        'Следующий на точке ${m.chestNo}.';
    _commit();
  }

  bool canUseCard(CardType card) {
    if (!_canAct) return false;
    final p = match!.current;
    if (!p.cards.contains(card)) return false;
    return switch (card) {
      CardType.medkit => p.lives < settings.maxLives,
      CardType.shield => !p.shield,
      _ => true,
    };
  }

  /// Карточку разыгрывает тот, чей сейчас ход.
  void useCard(CardType card, {String? targetId}) {
    if (!canUseCard(card)) return;
    final m = match!;
    final p = m.current;
    if (card.needsTarget && (targetId == null || targetId == p.id)) return;
    _snapshot();
    p.cards.remove(card);
    var text = '${p.name} играет «${card.title}».';
    switch (card) {
      case CardType.teleport:
        final t = m.byId(targetId!);
        final here = p.position;
        p.position = t.position;
        t.position = here;
        text = '${p.name} и ${t.name} поменялись местами.';
      case CardType.fighter:
        final t = m.byId(targetId!);
        final shielded = t.shield;
        _damage(t, 1, 'истребитель');
        text = shielded
            ? '${t.name}: щит отразил истребитель.'
            : 'Истребитель: ${t.name} теряет жизнь.';
      case CardType.medkit:
        p.lives += 1;
        text = '${p.name} лечится: ${p.lives}/${settings.maxLives}.';
      case CardType.dice:
        p.extraTurns += 1;
        text = '${p.name} получает ещё один ход.';
      case CardType.shield:
        p.shield = true;
        text = '${p.name} ставит щит до конца раунда.';
    }
    m.event = text;
    _log(text);
    Sfx.play(card == CardType.fighter ? 'hurt' : 'card');
    _commit();
  }

  /// Передать ход. После последнего игрока открывается колесо.
  void endTurn() {
    if (!_canAct || !match!.moved) return;
    final m = match!;
    _snapshot();
    m
      ..dice = null
      ..moved = false
      ..event = null;
    if (m.current.extraTurns > 0) {
      m.current.extraTurns -= 1;
    } else if (m.turn < m.order.length - 1) {
      m.turn += 1;
    } else {
      m.waterId = m.order.last;
      m.phase = Phase.wheel;
      _log('Все сходили.');
    }
    _commit();
  }

  // --------------------------------------------------- рулетка и мини-игра

  void confirmGame(String id) {
    final m = match!;
    _snapshot();
    m.gameId = id;
    m.phase = Phase.play;
    Sfx.play('card');
    _log('Игра: ${gameInfo(id).name}.');
    _commit();
  }

  /// [ranking]: id игроков от 1 места к последнему.
  void submitResults(List<String> ranking) {
    final m = match!;
    _snapshot();
    final lines = <ResultLine>[];
    for (var i = 0; i < ranking.length; i++) {
      final p = m.byId(ranking[i]);
      final pts = settings.pointsForPlace(i);
      p.points += pts;
      lines.add(ResultLine(playerId: p.id, place: i + 1, points: pts));
    }
    _log('Итоги «${m.gameId == null ? '?' : gameInfo(m.gameId!).name}»: '
        '${ranking.map((id) => m.byId(id).name).join(' > ')}.');
    if (ranking.length > 1) {
      _damage(m.byId(ranking.last), 1, 'последнее место');
    }
    m.results = lines;
    for (final p in cardTakers) {
      final card = _drawCard(p);
      _log('${p.name} получает карточку «${card.title}».');
    }
    m.lastGameId = m.gameId;
    m.phase = Phase.summary;
    Sfx.play('win');
    _commit();
  }

  /// Кто берёт карточку из колоды после этой игры.
  List<Player> get cardTakers {
    final m = match!;
    final k = min(settings.cardWinners, max(0, m.results.length - 1));
    final lines = [...m.results]..sort((a, b) => a.place.compareTo(b.place));
    return [for (final r in lines.take(k)) m.byId(r.playerId)];
  }

  void nextRound() {
    final m = match!;
    _snapshot();
    m.round += 1;
    m.gameId = null;
    m.waterId = null;
    m.results = [];
    m.turn = 0;
    m.dice = null;
    m.moved = false;
    m.event = null;
    for (final p in m.players) {
      p.shield = false;
    }
    m.phase = Phase.board;
    _log('Раунд ${m.round}.');
    _commit();
  }

  List<Player> standings() {
    final m = match!;
    return [...m.players]..sort((a, b) {
        final c = b.chests.compareTo(a.chests);
        if (c != 0) return c;
        return b.points.compareTo(a.points);
      });
  }

  // ------------------------------------------------------------------ урон

  void _damage(Player p, int amount, String source) {
    if (p.shield) {
      p.shield = false;
      _log('${p.name}: щит спас от урона ($source).');
      _note('${p.name}: щит спас от урона.');
      return;
    }
    p.lives -= amount;
    _log('${p.name} теряет жизнь ($source). Осталось: ${max(0, p.lives)}.');
    if (p.lives <= 0) {
      p.deaths += 1;
      p.lives = settings.respawnLives.clamp(1, settings.maxLives);
      _log('${p.name} убит и возрождается на чекпоинте.');
      p.position = Board.nearestCheckpoint(p.position);
      if (settings.loseCardsOnDeath) p.cards.clear();
      _note(
        '${p.name} убит. Он на чекпоинте, жизни восстановлены: ${p.lives}.',
        severe: true,
      );
    } else {
      _note('${p.name} теряет жизнь (${p.lives}/${settings.maxLives}).');
    }
  }

  // -------------------------------------------------------------------- бот

  /// Один шаг хода бота. Вызывается экраном партии по таймеру.
  void botStep() {
    if (!_canAct || !match!.current.bot) return;
    final m = match!;
    final p = m.current;
    if (canUseCard(CardType.medkit)) return useCard(CardType.medkit);
    if (canUseCard(CardType.shield)) return useCard(CardType.shield);
    if (canUseCard(CardType.fighter)) {
      final rival = standings().firstWhere((q) => q.id != p.id);
      return useCard(CardType.fighter, targetId: rival.id);
    }
    if (m.dice == null) return rollMove();
    if (!m.moved) {
      int value(int node) => switch (Board.nodes[node].cell) {
            Cell.chest => Board.nodes[node].chestNo == m.chestNo &&
                    canOpenChest(p)
                ? 100
                : 0,
            Cell.card => 4,
            Cell.plus2 => 3,
            Cell.plus1 => 2,
            Cell.minus1 => -1,
            Cell.minus2 => -2,
            Cell.damage => -5,
            _ => 0,
          };
      final targets = moveTargets.toList()..shuffle(_rng);
      return moveTo(targets.reduce((a, b) => value(b) > value(a) ? b : a));
    }
    if (canOpenBoardChest) return openBoardChest();
    if (canUseCard(CardType.dice)) return useCard(CardType.dice);
    endTurn();
  }
}
