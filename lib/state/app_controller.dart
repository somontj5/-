import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';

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
  List<MiniGame> games = defaultGames();
  Match? match;

  /// true — пользователь вышел в меню, не завершая партию.
  bool showHome = false;
  List<String> savedNames = [];

  final List<String> _undo = [];
  final List<Notice> notices = [];

  /// Результаты броска на порядок хода (не сохраняются между запусками).
  Map<String, int> orderRolls = {};

  static const _kMatch = 'match';
  static const _kSettings = 'settings';
  static const _kGames = 'games';
  static const _kNames = 'names';

  // ---------------------------------------------------------------- хранение

  void _load() {
    try {
      final s = _prefs.getString(_kSettings);
      if (s != null) {
        settings = Settings.fromJson(jsonDecode(s) as Map<String, dynamic>);
      }
      final g = _prefs.getString(_kGames);
      if (g != null) {
        games = (jsonDecode(g) as List)
            .map((e) => MiniGame.fromJson(e as Map<String, dynamic>))
            .toList();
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
    _prefs.setString(_kGames, jsonEncode(games.map((e) => e.toJson()).toList()));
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

  // ---------------------------------------------------------- настройки/игры

  void updateSettings(void Function(Settings s) change) {
    change(settings);
    final m = match;
    if (m != null) {
      for (final p in m.players) {
        if (p.lives > settings.maxLives) p.lives = settings.maxLives;
      }
    }
    _commit();
  }

  void addGame(MiniGame g) {
    games.add(g);
    _commit();
  }

  void updateGame(MiniGame g) => _commit();

  void deleteGame(String id) {
    games.removeWhere((g) => g.id == id);
    _commit();
  }

  String newGameId() => 'g_${DateTime.now().microsecondsSinceEpoch}';

  List<MiniGame> get wheelGames {
    final enabled = games.where((g) => g.enabled).toList();
    final last = match?.lastGameId;
    if (settings.noRepeat && last != null && enabled.length > 1) {
      return enabled.where((g) => g.id != last).toList();
    }
    return enabled;
  }

  MiniGame? gameById(String? id) {
    for (final g in games) {
      if (g.id == id) return g;
    }
    return null;
  }

  // ----------------------------------------------------------------- партия

  void startMatch(List<({String name, int color})> setup) {
    _undo.clear();
    orderRolls = {};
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
    match = Match(players: players, order: players.map((p) => p.id).toList());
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
    orderRolls = {};
    notices.clear();
    _commit();
  }

  /// Бросок кубика за каждого игрока для порядка хода. Ничьи решаются случайно.
  void rollForOrder() {
    final m = match!;
    _snapshot();
    orderRolls = {for (final p in m.players) p.id: 1 + _rng.nextInt(6)};
    final tie = {for (final p in m.players) p.id: _rng.nextDouble()};
    final ids = m.players.map((p) => p.id).toList()
      ..sort((a, b) {
        final c = orderRolls[b]!.compareTo(orderRolls[a]!);
        return c != 0 ? c : tie[b]!.compareTo(tie[a]!);
      });
    m.order = ids;
    _commit();
  }

  void setOrder(List<String> ids) {
    final m = match!;
    _snapshot();
    m.order = ids;
    _commit();
  }

  void beginFirstRound() {
    final m = match!;
    _snapshot();
    _log('Порядок хода: ${m.order.map((id) => m.byId(id).name).join(', ')}.');
    m.waterId = null;
    m.phase = Phase.board;
    _commit();
  }

  // -------------------------------------------------------------------- стол

  /// Игрок встал на клетку: применяем её действие.
  void applyTile(Player p, TileType t) {
    final m = match!;
    if (m.phase == Phase.finished) return;
    switch (t) {
      case TileType.plus1:
      case TileType.plus2:
      case TileType.minus1:
      case TileType.minus2:
        _snapshot();
        final before = p.points;
        p.points = max(0, p.points + t.pointsDelta);
        _log('${p.name}: ${t.title} (было $before, стало ${p.points}).');
        if (p.points - before != t.pointsDelta) {
          _note('У ${p.name} не хватило очков, осталось 0.');
        }
        _commit();
      case TileType.damage:
        _snapshot();
        _damage(p, 1, 'клетка урона');
        _commit();
      case TileType.chest:
        openChest(p);
    }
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
      _note('${p.name} открывает сундук: −$cost оч. '
          '(${p.chests}/${settings.chestsToWin}).');
    }
    _commit();
  }

  /// Кнопки «+» и «−» у жизней. Минус до нуля убивает игрока.
  void changeLives(Player p, int delta) {
    if (delta == 0) return;
    if (delta > 0 && p.lives >= settings.maxLives) return;
    _snapshot();
    if (delta > 0) {
      p.lives = min(settings.maxLives, p.lives + delta);
      _log('${p.name}: жизнь +$delta (${p.lives}).');
    } else {
      _damage(p, -delta, 'ручная правка');
    }
    _commit();
  }

  /// Все сходили по карте: последний по порядку становится «водой».
  void endBoard() {
    final m = match!;
    if (m.waterId == null) return;
    _snapshot();
    _log('Все сходили. «Вода»: ${m.byId(m.waterId!).name}.');
    m.phase = Phase.wheel;
    _commit();
  }

  /// Бросок кубиков по выбору. Ничего не сохраняет.
  List<int> rollDice(int count) =>
      [for (var i = 0; i < count; i++) 1 + _rng.nextInt(6)];

  // ---------------------------------------------------- колесо и мини-игра

  void confirmGame(String id) {
    final m = match!;
    _snapshot();
    m.gameId = id;
    m.phase = Phase.play;
    _log('Игра: ${gameById(id)?.name ?? '?'}.');
    _commit();
  }

  void reassignWater(String id) {
    final m = match!;
    _snapshot();
    m.waterId = id;
    _commit();
  }

  void backToWheel() {
    final m = match!;
    _snapshot();
    m.gameId = null;
    m.phase = Phase.wheel;
    _commit();
  }

  void finishPlay() {
    final m = match!;
    _snapshot();
    m.phase = Phase.results;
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
    _log('Итоги «${gameById(m.gameId)?.name ?? '?'}»: '
        '${ranking.map((id) => m.byId(id).name).join(' > ')}.');
    if (ranking.length > 1) {
      _damage(m.byId(ranking.last), 1, 'последнее место');
    }
    m.results = lines;
    m.lastGameId = m.gameId;
    m.phase = Phase.summary;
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
    m.phase = Phase.board;
    _log('Раунд ${m.round}.');
    _commit();
  }

  void finishMatchNow() {
    final m = match!;
    _snapshot();
    m.winnerId = standings().first.id;
    m.phase = Phase.finished;
    _log('Партия завершена досрочно.');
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
    p.lives -= amount;
    _log('${p.name} теряет жизнь ($source). Осталось: ${max(0, p.lives)}.');
    if (p.lives <= 0) {
      p.deaths += 1;
      p.lives = settings.respawnLives.clamp(1, settings.maxLives);
      _log('${p.name} убит и возрождается на чекпоинте.');
      _note(
        '${p.name} убит. Фишку на чекпоинт, жизни восстановлены: ${p.lives}.',
        severe: true,
      );
    } else {
      _note('${p.name} теряет жизнь (${p.lives}/${settings.maxLives}).');
    }
  }

  // ------------------------------------------------------- ручные поправки

  void adjustPoints(Player p, int delta) {
    _snapshot();
    p.points = max(0, p.points + delta);
    _log('Правка: ${p.name} ${delta > 0 ? '+' : '−'}${delta.abs()} оч.');
    _commit();
  }

  void adjustChests(Player p, int delta) {
    _snapshot();
    p.chests = max(0, p.chests + delta);
    _log('Правка: ${p.name} сундуки ${delta > 0 ? '+' : '−'}${delta.abs()}.');
    _commit();
  }

  void renamePlayer(Player p, String name) {
    if (name.trim().isEmpty) return;
    p.name = name.trim();
    _commit();
  }
}
