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
    _log('Партия началась. Нужно сундуков для победы: ${settings.chestsToWin}.');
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

  Player get current {
    final m = match!;
    return m.byId(m.order[m.turn]);
  }

  /// Броски кубика за первый порядок хода. Ничьи разрешаются случайно.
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
    _enterBoard();
    _commit();
  }

  void _enterBoard() {
    final m = match!;
    m.turn = 0;
    m.phase = Phase.board;
    if (m.chest == null) _spawnChest();
  }

  void _spawnChest({int? avoidSpot}) {
    final m = match!;
    int spot;
    do {
      spot = 1 + _rng.nextInt(6);
    } while (spot == avoidSpot);
    final lo = min(settings.chestMin, settings.chestMax);
    final hi = max(settings.chestMin, settings.chestMax);
    final cost = lo + _rng.nextInt(hi - lo + 1);
    m.chest = Chest(spot: spot, cost: cost);
    _log('Появился сундук на точке №$spot, цена $cost оч.');
  }

  // ------------------------------------------------------------ ход по карте

  void applyTile(TileType t) {
    final m = match!;
    final p = current;
    _snapshot();
    switch (t) {
      case TileType.plus1:
      case TileType.minus1:
      case TileType.plus2:
      case TileType.minus2:
        final before = p.points;
        p.points = max(0, p.points + t.pointsDelta);
        final real = p.points - before;
        _log('${p.name}: клетка ${_signed(t.pointsDelta)} оч. (итог: $real).');
        if (real != t.pointsDelta) {
          _note('У ${p.name} не хватило очков, ушли в 0.');
        }
      case TileType.item:
        final it = _randomItem();
        p.items.add(it);
        _log('${p.name} взял предмет: ${it.title}.');
        _note('${p.name} получает предмет: ${it.title}.');
      case TileType.damage:
        _damage(p, 1, 'клетка урона');
      case TileType.empty:
      case TileType.chest:
        break;
    }
    _commit();
    if (m.phase == Phase.finished) return;
  }

  String _signed(int v) => v > 0 ? '+$v' : '−${v.abs()}';

  bool get canOpenChest {
    final m = match;
    if (m == null || m.chest == null || m.phase != Phase.board) return false;
    return current.points >= m.chest!.cost;
  }

  void openChest() {
    final m = match!;
    final c = m.chest;
    if (c == null) return;
    final p = current;
    if (p.points < c.cost) return;
    _snapshot();
    p.points -= c.cost;
    p.chests += 1;
    _log('${p.name} открыл сундук (№${c.spot}) за ${c.cost} оч. '
        'Сундуков: ${p.chests}/${settings.chestsToWin}.');
    m.chest = null;
    if (p.chests >= settings.chestsToWin) {
      m.phase = Phase.finished;
      m.winnerId = p.id;
      _note('${p.name} собрал нужное число сундуков и побеждает!', severe: true);
    } else {
      _note('${p.name} открывает сундук! Новый сундук уже на карте.');
      _spawnChest(avoidSpot: c.spot);
    }
    _commit();
  }

  void endTurn() {
    final m = match!;
    _snapshot();
    if (m.turn < m.order.length - 1) {
      m.turn++;
    } else {
      m.waterId = m.order.last;
      _log('Все сходили. «Вода» — ${m.byId(m.waterId!).name}.');
      m.phase = Phase.wheel;
    }
    _commit();
  }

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

  /// [ranking] — id игроков от 1 места к последнему.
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
        '${ranking.map((id) => m.byId(id).name).join(' › ')}.');

    // Последнее место теряет жизнь (щит спасает).
    final loser = m.byId(ranking.last);
    _damage(loser, 1, 'последнее место');

    // Щиты действуют до конца раунда.
    for (final p in m.players) {
      if (p.shieldRound != null && p.shieldRound! <= m.round) p.shieldRound = null;
    }

    // Предметы лучшим местам.
    m.rewards = [];
    final k = min(settings.itemWinners, max(0, ranking.length - 1));
    for (var i = 0; i < k; i++) {
      final item = _randomItem();
      m.byId(ranking[i]).items.add(item);
      m.rewards.add(Reward(playerId: ranking[i], item: item));
      _log('${m.byId(ranking[i]).name} получает предмет: ${item.title}.');
    }
    m.results = lines;
    m.lastGameId = m.gameId;
    m.phase = Phase.rewards;
    _commit();
  }

  void revealReward(int index) {
    final m = match!;
    if (index < 0 || index >= m.rewards.length) return;
    m.rewards[index].revealed = true;
    _commit();
  }

  void nextRound() {
    final m = match!;
    _snapshot();
    m.round += 1;
    m.gameId = null;
    m.rewards = [];
    if (settings.orderByResults && m.results.isNotEmpty) {
      final byPlace = [...m.results]..sort((a, b) => a.place.compareTo(b.place));
      m.order = byPlace.map((r) => r.playerId).toList();
    } else {
      m.order = (m.players.map((p) => p.id).toList()..shuffle(_rng));
    }
    m.results = [];
    _enterBoard();
    _log('Раунд ${m.round}. Порядок: ${m.order.map((id) => m.byId(id).name).join(', ')}.');
    _commit();
  }

  void finishMatchNow() {
    final m = match!;
    _snapshot();
    final ranked = standings();
    m.winnerId = ranked.first.id;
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

  // ---------------------------------------------------------------- предметы

  ItemType _randomItem() => ItemType.values[_rng.nextInt(ItemType.values.length)];

  /// Причина, по которой предмет сейчас нельзя применить, либо null.
  String? itemBlockReason(Player p, ItemType t) {
    final m = match!;
    if (m.phase == Phase.finished) return 'Партия закончена.';
    if (t.boardOnly) {
      if (m.phase != Phase.board) return 'Работает только во время хода по карте.';
      if (current.id != p.id) return 'Использовать можно только в свой ход.';
    }
    if (t == ItemType.medkit && p.lives >= settings.maxLives) {
      return 'Жизни уже полные.';
    }
    if (t == ItemType.shield && p.hasShield) return 'Щит уже активен.';
    return null;
  }

  /// Применяет предмет. [target] нужен для телепорта и истребителя.
  void useItem(Player p, ItemType t, {Player? target}) {
    final m = match!;
    if (itemBlockReason(p, t) != null) return;
    if (t.needsTarget && (target == null || target.id == p.id)) return;
    final idx = p.items.indexOf(t);
    if (idx < 0) return;
    _snapshot();
    p.items.removeAt(idx);
    switch (t) {
      case ItemType.medkit:
        p.lives = min(settings.maxLives, p.lives + 1);
        _log('${p.name} использует Аптечку (+1 жизнь).');
        _note('${p.name} восстанавливает 1 жизнь.');
      case ItemType.shield:
        p.shieldRound = m.round + (m.phase == Phase.rewards ? 1 : 0);
        _log('${p.name} активирует Щит.');
        _note('${p.name} под щитом: ближайший урон не пройдёт.');
      case ItemType.fighter:
        _log('${p.name} запускает Истребитель в ${target!.name}.');
        _damage(target, 1, 'Истребитель (${p.name})');
      case ItemType.teleport:
        _log('${p.name} меняется местами с ${target!.name} (Телепорт).');
        _note('Поменяй местами фишки: ${p.name} ⇄ ${target.name}.');
      case ItemType.dice:
        _log('${p.name} использует Кубик: ходит ещё раз.');
        _note('${p.name} бросает кубик ещё раз.');
    }
    _commit();
  }

  // ------------------------------------------------------------------ урон

  void _damage(Player p, int amount, String source) {
    if (p.hasShield) {
      p.shieldRound = null;
      _log('Щит ${p.name} поглотил урон ($source).');
      _note('Щит спас ${p.name} от урона ($source).');
      return;
    }
    p.lives -= amount;
    _log('${p.name} теряет жизнь ($source). Осталось: ${max(0, p.lives)}.');
    if (p.lives <= 0) {
      p.deaths += 1;
      p.lives = settings.respawnLives.clamp(1, settings.maxLives);
      if (settings.loseItemsOnDeath) p.items.clear();
      _log('${p.name} убит и возрождается на чекпоинте.');
      _note(
        '${p.name} убит! Переставь фишку на любой чекпоинт. '
        'Жизни восстановлены: ${p.lives}.'
        '${settings.loseItemsOnDeath ? ' Предметы потеряны.' : ''}',
        severe: true,
      );
    } else {
      _note('${p.name} теряет жизнь (${p.lives}/${settings.maxLives}).');
    }
  }

  // ------------------------------------------------------- ручные поправки

  void adjust(Player p, {int points = 0, int lives = 0, int chests = 0}) {
    _snapshot();
    p.points = max(0, p.points + points);
    p.lives = (p.lives + lives).clamp(1, settings.maxLives);
    p.chests = max(0, p.chests + chests);
    _log('Ручная правка ${p.name}: '
        '${points != 0 ? 'очки ${_signed(points)} ' : ''}'
        '${lives != 0 ? 'жизни ${_signed(lives)} ' : ''}'
        '${chests != 0 ? 'сундуки ${_signed(chests)}' : ''}'.trim());
    _commit();
  }

  void renamePlayer(Player p, String name) {
    if (name.trim().isEmpty) return;
    p.name = name.trim();
    _commit();
  }
}
