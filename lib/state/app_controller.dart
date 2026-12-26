import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/board.dart';
import '../models/games.dart';
import '../models/models.dart';
import '../sfx.dart';

/// Всплывающее сообщение; с [item] показываем картинку предмета.
class Notice {
  Notice(this.text, {this.item, this.severe = false, this.chest = false});
  final String text;
  final CardType? item;
  final bool severe;
  final bool chest;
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

  static const _kMatch = 'match_v4';
  static const _kSettings = 'settings_v4';
  static const _kNames = 'names_v4';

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
    match = Match.fromJson(
      jsonDecode(_undo.removeLast()) as Map<String, dynamic>,
    );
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

  void _note(
    String text, {
    CardType? item,
    bool severe = false,
    bool chest = false,
  }) => notices.add(Notice(text, item: item, severe: severe, chest: chest));

  void _log(String text) {
    final m = match!;
    m.log.add('Раунд ${m.round}: $text');
    if (m.log.length > 300) m.log.removeAt(0);
  }

  void updateSettings(void Function(Settings s) change) {
    change(settings);
    _commit();
  }

  // ----------------------------------------------------------------- партия

  void startMatch(List<({String name, int color})> setup) {
    _undo.clear();
    notices.clear();
    final players = <Player>[
      for (var i = 0; i < setup.length; i++)
        Player(
          id: 'p$i',
          name: setup[i].name.trim().isEmpty
              ? 'Игрок ${i + 1}'
              : setup[i].name.trim(),
          color: setup[i].color,
          lives: settings.maxLives,
        ),
    ];
    savedNames = players.map((p) => p.name).toList();
    showHome = false;
    match = Match(
      players: players,
      order: players.map((p) => p.id).toList(),
      chestNo: 1 + _rng.nextInt(6),
    );
    _log('Партия началась. Кладов для победы: ${settings.chestsToWin}.');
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

  // ----------------------------------------------------------------- ходьба

  bool get _onBoard => match?.phase == Phase.board;

  void rollMove() {
    if (!_onBoard || match!.dice != null) return;
    final m = match!;
    m.dice = 1 + _rng.nextInt(6);
    m.stepsLeft = m.dice!;
    m.event = null;
    // отменять бросок нельзя, иначе кубик можно перебрасывать
    _undo.clear();
    Sfx.play('dice');
    _commit();
  }

  /// Клетки, куда сейчас можно шагнуть.
  List<int> get stepOptions {
    final m = match;
    if (!_onBoard || !m!.walking || m.offer) return const [];
    return Board.nexts(m.current.position, m.current.prev);
  }

  /// Где может закончиться ход — подсказка на развилке.
  Set<int> get finishCells {
    final m = match;
    if (!_onBoard || !m!.walking) return const {};
    return Board.reachable(
      m.current.position,
      m.stepsLeft,
      prev: m.current.prev,
    );
  }

  /// Дорога одна — фишка идёт сама (вызывает экран по таймеру).
  void autoStep() {
    final options = stepOptions;
    if (options.length == 1) _step(options.first);
  }

  /// Выбор пути на развилке.
  void stepTo(int node) {
    if (!stepOptions.contains(node)) return;
    _snapshot();
    _step(node);
  }

  void _step(int node) {
    final m = match!;
    final p = m.current;
    p.prev = p.position;
    p.position = node;
    m.stepsLeft -= 1;
    Sfx.play('step');
    if (node == Board.chestNode(m.chestNo)) {
      if (p.points >= settings.chestCost) {
        m.offer = true;
        Sfx.play('appear', delayMs: 200);
      } else {
        final need = settings.chestCost - p.points;
        _note('Клад! Не хватает ключей: $need.', chest: true);
      }
    }
    if (m.stepsLeft == 0) _land(p);
    _commit();
  }

  void _land(Player p) {
    final m = match!;
    m.moved = true;
    final cell = Board.nodes[p.position];
    String? text;
    switch (cell.cell) {
      case Cell.plus1 || Cell.plus2 || Cell.minus1 || Cell.minus2:
        final delta = switch (cell.cell) {
          Cell.plus1 => 1,
          Cell.plus2 => 2,
          Cell.minus1 => -1,
          _ => -2,
        };
        p.points = max(0, p.points + delta);
        text = '${p.name}: ${delta > 0 ? '+' : '-'}${delta.abs()} к ключам.';
        _note(text);
        Sfx.play(delta > 0 ? 'coin' : 'bad', delayMs: 250);
      case Cell.card:
        final card = _drawCard(p);
        text = '${p.name} получает: ${card.title}.';
        _note(text, item: card);
        Sfx.play('card', delayMs: 250);
      case Cell.damage:
        text = '${p.name} на клетке урона.';
        Sfx.play('hurt', delayMs: 250);
        _damage(p, 1, 'клетка урона');
      case Cell.chest:
        if (cell.chestNo != m.chestNo) {
          text = 'Тут пусто. Клад на точке ${m.chestNo}.';
        }
      case Cell.start || Cell.checkpoint || Cell.empty:
        text = '${p.name}: спокойная клетка.';
    }
    m.event = text;
    if (text != null) _log(text);
  }

  CardType _drawCard(Player p) {
    final card = CardType.values[_rng.nextInt(CardType.values.length)];
    p.cards.add(card);
    return card;
  }

  // ------------------------------------------------------------------- клад

  void openChest() {
    final m = match;
    if (!_onBoard || !m!.offer) return;
    final p = m.current;
    if (p.points < settings.chestCost) return;
    _snapshot();
    p.points -= settings.chestCost;
    p.chests += 1;
    m.offer = false;
    _log('${p.name} открыл клад. Кладов: ${p.chests}/${settings.chestsToWin}.');
    if (p.chests >= settings.chestsToWin) {
      m.phase = Phase.finished;
      m.winnerId = p.id;
      Sfx.play('win');
    } else {
      _moveTreasure();
      m.event = '${p.name} открыл клад! Новый — на точке ${m.chestNo}.';
      _note(m.event!, chest: true);
      Sfx.play('chest');
      Sfx.play('appear', delayMs: 700);
    }
    _commit();
  }

  void skipChest() {
    final m = match;
    if (!_onBoard || !m!.offer) return;
    m.offer = false;
    _commit();
  }

  /// Новая точка: свободная и по возможности не ближе 3 шагов от всех.
  void _moveTreasure() {
    final m = match!;
    final others = [
      for (var i = 1; i <= 6; i++)
        if (i != m.chestNo) i,
    ];
    bool far(int no, int min) => m.players.every(
      (p) =>
          Board.distance(p.position, Board.chestNode(no), prev: p.prev) >= min,
    );
    var good = others.where((no) => far(no, 3)).toList();
    if (good.isEmpty) good = others.where((no) => far(no, 1)).toList();
    if (good.isEmpty) good = others;
    m.chestNo = good[_rng.nextInt(good.length)];
  }

  // --------------------------------------------------------------- предметы

  /// Предмет берёт из сундучка тот, чей ход, и только до броска кубика.
  bool canUseCard(CardType card) {
    final m = match;
    if (!_onBoard || m!.dice != null) return false;
    final p = m.current;
    if (!p.cards.contains(card)) return false;
    return switch (card) {
      CardType.medkit => p.lives < settings.maxLives,
      CardType.shield => !p.shield,
      CardType.teleport => targetsFor(card).isNotEmpty,
      _ => true,
    };
  }

  List<Player> targetsFor(CardType card) {
    final m = match!;
    final p = m.current;
    return [
      for (final q in m.players)
        if (q.id != p.id &&
            (card != CardType.teleport || q.position != p.position))
          q,
    ];
  }

  void useCard(CardType card, {String? targetId}) {
    if (!canUseCard(card)) return;
    final m = match!;
    final p = m.current;
    if (card.needsTarget && !targetsFor(card).any((q) => q.id == targetId)) {
      return;
    }
    _snapshot();
    p.cards.remove(card);
    var text = '';
    switch (card) {
      case CardType.teleport:
        final t = m.byId(targetId!);
        final here = p.position;
        p.position = t.position;
        t.position = here;
        p.prev = t.prev = -1;
        text = '${p.name} и ${t.name} поменялись местами.';
        _note(text, item: card);
        Sfx.play('jump');
      case CardType.fighter:
        final t = m.byId(targetId!);
        text = 'Истребитель атакует: ${t.name}!';
        _note(text, item: card);
        Sfx.play('shot');
        _damage(t, 1, 'истребитель');
      case CardType.medkit:
        p.lives += 1;
        text = '${p.name} лечится: ${p.lives}/${settings.maxLives}.';
        _note(text, item: card);
        Sfx.play('coin');
      case CardType.dice:
        p.extraTurns += 1;
        text = '${p.name} после этого хода сходит ещё раз.';
        _note(text, item: card);
        Sfx.play('card');
      case CardType.shield:
        p.shield = true;
        text = '${p.name} под щитом.';
        _note(text, item: card);
        Sfx.play('card');
    }
    m.event = text;
    _log(text);
    _commit();
  }

  /// Передать ход. После последнего игрока выбирается игра.
  void endTurn() {
    final m = match;
    if (!_onBoard || !m!.moved || m.offer) return;
    _snapshot();
    m
      ..dice = null
      ..moved = false
      ..event = null;
    if (m.current.extraTurns > 0) {
      m.current.extraTurns -= 1;
    } else if (m.turn < m.order.length - 1) {
      m.turn += 1;
      m.current.shield = false; // щит держится до своего следующего хода
      Sfx.play('turn');
    } else {
      _drawGame();
    }
    _commit();
  }

  // ------------------------------------------------------------------- игра

  void _drawGame() {
    final m = match!;
    if (m.played.length >= liveGames.length) {
      m.played = [m.played.last];
    }
    final left = [
      for (final g in liveGames)
        if (!m.played.contains(g.id)) g,
    ];
    m.gameId = left[_rng.nextInt(left.length)].id;
    m.played.add(m.gameId!);
    m.phase = Phase.wheel;
    _log('Выпала игра «${liveGame(m.gameId!).name}».');
  }

  void _goTo(Phase from, Phase to) {
    final m = match;
    if (m == null || m.phase != from) return;
    m.phase = to;
    _commit();
  }

  /// Барабан докрутился.
  void revealGame() => _goTo(Phase.wheel, Phase.play);
  void openResults() => _goTo(Phase.play, Phase.results);
  void backToRules() => _goTo(Phase.results, Phase.play);

  /// Ведущий — тот, кто в этом круге ходил последним.
  Player get host => match!.byId(match!.order.last);

  /// Водит без места. Вдвоём это невозможно: тогда оба играют.
  Player? get hostOutside {
    final m = match!;
    return liveGame(m.gameId!).host == Host.outside && m.players.length > 2
        ? host
        : null;
  }

  List<Player> get rankedPlayers => [
    for (final p in match!.players)
      if (p != hostOutside) p,
  ];

  /// Место (с нуля), уже занятое ведущим, или null.
  int? get fixedHostPlace => liveGame(match!.gameId!).host == Host.middle
      ? rankedPlayers.length ~/ 2
      : null;

  /// Сколько лучших мест получают предмет: последнее место — никогда.
  int itemPlaces(int ranked) => min(settings.cardWinners, ranked - 1);

  /// [ranking]: id участников от 1 места к последнему.
  void submitResults(List<String> ranking) {
    final m = match;
    if (m == null || m.phase != Phase.results) return;
    final expected = {for (final p in rankedPlayers) p.id};
    if (ranking.length != expected.length ||
        !expected.containsAll(ranking.toSet()) ||
        ranking.toSet().length != ranking.length) {
      return;
    }
    _snapshot();
    final lines = <ResultLine>[];
    for (var i = 0; i < ranking.length; i++) {
      final p = m.byId(ranking[i]);
      final pts = settings.pointsForPlace(i);
      p.points += pts;
      final item = i < itemPlaces(ranking.length) ? _drawCard(p) : null;
      final last = i == ranking.length - 1;
      final shielded = last && p.shield;
      if (last) _damage(p, 1, 'последнее место');
      lines.add(
        ResultLine(
          playerId: p.id,
          place: i + 1,
          points: pts,
          item: item,
          lostLife: last && !shielded,
          shielded: shielded,
        ),
      );
    }
    _log(
      'Итоги «${liveGame(m.gameId!).name}»: '
      '${ranking.map((id) => m.byId(id).name).join(', ')}.',
    );
    notices.clear(); // всё видно на экране наград
    m.results = lines;
    m.phase = Phase.summary;
    Sfx.play('chest');
    _commit();
  }

  void nextRound() {
    final m = match;
    if (m == null || m.phase != Phase.summary) return;
    _snapshot();
    // очередь сдвигается, чтобы ведущим бывали все
    m.order = [...m.order.skip(1), m.order.first];
    m
      ..round += 1
      ..gameId = null
      ..results = []
      ..turn = 0
      ..dice = null
      ..moved = false
      ..event = null
      ..phase = Phase.board;
    m.current.shield = false;
    _log('Раунд ${m.round}.');
    Sfx.play('turn');
    _commit();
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
      p.prev = -1;
      if (settings.loseCardsOnDeath) p.cards.clear();
      _note(
        '${p.name} убит. Он на чекпоинте, жизни восстановлены: ${p.lives}.',
        severe: true,
      );
      Sfx.play('bad', delayMs: 350);
    } else {
      _note('${p.name} теряет жизнь (${p.lives}/${settings.maxLives}).');
    }
  }
}
