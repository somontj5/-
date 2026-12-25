/// Модели данных партии. Всё сериализуется в JSON, чтобы партию можно было
/// сохранять и откатывать на шаг назад.
library;

import 'board.dart';

enum CardType { teleport, fighter, medkit, dice, shield }

extension CardInfo on CardType {
  String get title => switch (this) {
        CardType.teleport => 'Телепорт',
        CardType.fighter => 'Истребитель',
        CardType.medkit => 'Аптечка',
        CardType.dice => 'Кубик',
        CardType.shield => 'Щит',
      };

  String get rule => switch (this) {
        CardType.teleport => 'Меняет местами на поле вас и выбранного игрока.',
        CardType.fighter => 'Выбранный игрок теряет 1 жизнь.',
        CardType.medkit => 'Восполняет 1 жизнь.',
        CardType.dice => 'Даёт сходить ещё раз.',
        CardType.shield => 'До конца раунда один раз спасает от урона.',
      };

  bool get needsTarget =>
      this == CardType.teleport || this == CardType.fighter;
}

enum TileType { plus1, plus2, minus1, minus2, damage, chest }

extension TileInfo on TileType {
  String get title => switch (this) {
        TileType.plus1 => '+1 очко',
        TileType.plus2 => '+2 очка',
        TileType.minus1 => '−1 очко',
        TileType.minus2 => '−2 очка',
        TileType.damage => 'Урон',
        TileType.chest => 'Сундук',
      };

  int get pointsDelta => switch (this) {
        TileType.plus1 => 1,
        TileType.minus1 => -1,
        TileType.plus2 => 2,
        TileType.minus2 => -2,
        _ => 0,
      };

  String legend(int chestCost) => switch (this) {
        TileType.plus1 => 'Игрок получает 1 очко.',
        TileType.plus2 => 'Игрок получает 2 очка.',
        TileType.minus1 => 'Игрок теряет 1 очко.',
        TileType.minus2 => 'Игрок теряет 2 очка.',
        TileType.damage => 'Игрок теряет 1 жизнь.',
        TileType.chest => 'Игрок открывает сундук за $chestCost очков.',
      };
}

enum Phase { order, board, wheel, play, results, summary, finished }

class Settings {
  Settings({
    this.maxLives = 3,
    this.respawnLives = 3,
    this.chestsToWin = 3,
    this.chestCost = 50,
    List<int>? placePoints,
    this.cardWinners = 2,
    this.noRepeat = true,
    this.showDice = true,
    this.diceCount = 1,
    this.stopAtChest = true,
    this.loseCardsOnDeath = true,
  }) : placePoints = placePoints ?? [20, 15, 10, 5, 0, 0];

  int maxLives;
  int respawnLives;
  int chestsToWin;
  int chestCost;
  List<int> placePoints;

  /// Сколько лучших мест после игры берут карточку из колоды.
  int cardWinners;
  bool noRepeat;

  /// Показывать ли кубик в приложении (если есть настоящие, можно выключить).
  bool showDice;

  /// Сколько кубиков бросает приложение: 1 или 2.
  int diceCount;

  /// Можно ли остановиться на сундуке, не доходя все шаги.
  bool stopAtChest;
  bool loseCardsOnDeath;

  int pointsForPlace(int index) =>
      index < placePoints.length ? placePoints[index] : placePoints.last;

  Map<String, dynamic> toJson() => {
        'maxLives': maxLives,
        'respawnLives': respawnLives,
        'chestsToWin': chestsToWin,
        'chestCost': chestCost,
        'placePoints': placePoints,
        'cardWinners': cardWinners,
        'noRepeat': noRepeat,
        'showDice': showDice,
        'diceCount': diceCount,
        'stopAtChest': stopAtChest,
        'loseCardsOnDeath': loseCardsOnDeath,
      };

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        maxLives: j['maxLives'] as int? ?? 3,
        respawnLives: j['respawnLives'] as int? ?? 3,
        chestsToWin: j['chestsToWin'] as int? ?? 3,
        chestCost: j['chestCost'] as int? ?? 50,
        placePoints: (j['placePoints'] as List?)?.cast<int>().toList(),
        cardWinners: j['cardWinners'] as int? ?? 2,
        noRepeat: j['noRepeat'] as bool? ?? true,
        showDice: j['showDice'] as bool? ?? true,
        diceCount: j['diceCount'] as int? ?? 1,
        stopAtChest: j['stopAtChest'] as bool? ?? true,
        loseCardsOnDeath: j['loseCardsOnDeath'] as bool? ?? true,
      );
}

class MiniGame {
  MiniGame({
    required this.id,
    required this.name,
    this.rules = '',
    this.waterRole = '',
    this.enabled = true,
  });

  String id;
  String name;
  String rules;

  /// Как называется роль «воды» в этой игре (убийца, волк, искатель...).
  /// Пусто — в игре нет особой роли.
  String waterRole;
  bool enabled;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'rules': rules,
        'waterRole': waterRole,
        'enabled': enabled,
      };

  factory MiniGame.fromJson(Map<String, dynamic> j) => MiniGame(
        id: j['id'] as String,
        name: j['name'] as String,
        rules: j['rules'] as String? ?? '',
        waterRole: j['waterRole'] as String? ?? '',
        enabled: j['enabled'] as bool? ?? true,
      );
}

List<MiniGame> defaultGames() => [
      MiniGame(
        id: 'g_pointer',
        name: 'Указатель сторон',
        waterRole: 'Указатель',
        rules:
            'Указатель показывает сторону и считает до 3. На счёт 3 все '
            'одновременно поворачивают голову в любую сторону. Кто повернул '
            'голову туда же, куда указал указатель, — выбывает. Если выбыло '
            'больше двух человек, между ними быстрый реванш за место. '
            '1 место — тот, кто выбыл последним.',
      ),
      MiniGame(
        id: 'g_blind',
        name: 'Слепой убийца',
        waterRole: 'Убийца',
        rules:
            'Убийца с повязкой на глазах ищет в комнате жертв. Убитые жертвы '
            'стоят в сторонке. 1 место — последний выживший, последнее — '
            'убитый первым. Убийца занимает среднее место.',
      ),
      MiniGame(
        id: 'g_color',
        name: 'Какой цвет',
        waterRole: 'Главный',
        rules:
            'Главный называет любой цвет. Кто последним не дотронулся до '
            'этого цвета — выбывает. Игра идёт, пока не останется один '
            'оставшийся — он победитель.',
      ),
      MiniGame(
        id: 'g_fox',
        name: 'Хитрая лиса',
        waterRole: 'Лиса',
        rules:
            'Лиса стоит у стены и считает до 3 в разном темпе. Цель игроков — '
            'дотронуться до лисы. Если лиса заметила, что кто-то двинулся, '
            'он возвращается на старт. Кто дотронулся — занимает очередное '
            'высшее место и выходит из игры. Игра идёт, пока не останется '
            'один игрок.',
      ),
      MiniGame(
        id: 'g_moat',
        name: 'Ров',
        waterRole: 'Волк',
        rules:
            'Волк ходит по ограниченной территории и не может её покинуть — '
            'это ров. Зайцы должны перепрыгнуть ров так, чтобы волк их не '
            'поймал. Кто больше раз перепрыгнет за отведённое время — '
            'побеждает.',
      ),
      MiniGame(
        id: 'g_hide',
        name: 'Прятки',
        waterRole: 'Искатель',
        rules:
            'Искатель ждёт 30 секунд с закрытыми глазами, потом ищет. '
            'Спрятавшийся, который успел постучать, занимает самое высокое '
            'из доступных мест. Найденный — самое последнее из доступных. '
            'Искатель занимает место выше, чем последний найденный.',
      ),
      MiniGame(
        id: 'g_zombie',
        name: 'Зомби-апокалипсис',
        waterRole: 'Зомби',
        rules:
            'Зомби заражает касанием. Последний выживший — 1 место. '
            'Первый зараженный — самое низкое место. Зомби получает место '
            'в середине рейтинга. В спорных случаях (например, 4 игрока и '
            'середина между 2 и 3) зомби берёт более низкое — 3 место.',
      ),
      MiniGame(
        id: 'g_roosters',
        name: 'Петухи',
        rules:
            'Встань на одну ногу, скрести руки на груди и выталкивай '
            'соперников из зоны. Кто остался в зоне последним — 1 место.',
      ),
    ];

class Player {
  Player({
    required this.id,
    required this.name,
    required this.color,
    required this.lives,
    this.points = 0,
    this.chests = 0,
    this.deaths = 0,
    this.position = Board.start,
    List<CardType>? cards,
    this.shield = false,
    this.extraTurns = 0,
  }) : cards = cards ?? [];

  /// Клетка поля, карточки на руках и их действия (только игра на экране).
  int position;
  List<CardType> cards;
  bool shield;
  int extraTurns;

  final String id;
  String name;
  int color;
  int lives;
  int points;
  int chests;
  int deaths;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'lives': lives,
        'points': points,
        'chests': chests,
        'deaths': deaths,
        'position': position,
        'cards': [for (final c in cards) c.name],
        'shield': shield,
        'extraTurns': extraTurns,
      };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id'] as String,
        name: j['name'] as String,
        color: j['color'] as int,
        lives: j['lives'] as int,
        points: j['points'] as int? ?? 0,
        chests: j['chests'] as int? ?? 0,
        deaths: j['deaths'] as int? ?? 0,
        position: j['position'] as int? ?? Board.start,
        cards: (j['cards'] as List?)
            ?.map((e) => CardType.values.byName(e as String))
            .toList(),
        shield: j['shield'] as bool? ?? false,
        extraTurns: j['extraTurns'] as int? ?? 0,
      );
}

class ResultLine {
  ResultLine({
    required this.playerId,
    required this.place,
    required this.points,
  });
  final String playerId;
  final int place;
  final int points;

  Map<String, dynamic> toJson() =>
      {'playerId': playerId, 'place': place, 'points': points};
  factory ResultLine.fromJson(Map<String, dynamic> j) => ResultLine(
        playerId: j['playerId'] as String,
        place: j['place'] as int,
        points: j['points'] as int,
      );
}

class Match {
  Match({
    required this.players,
    this.round = 1,
    this.phase = Phase.order,
    List<String>? order,
    this.gameId,
    this.lastGameId,
    this.waterId,
    List<ResultLine>? results,
    this.winnerId,
    List<String>? log,
    this.digital = false,
    this.turn = 0,
    this.dice,
    this.moved = false,
    this.chestNo = 1,
    this.event,
  })  : order = order ?? [],
        results = results ?? [],
        log = log ?? [];

  final List<Player> players;
  int round;
  Phase phase;
  List<String> order;

  String? gameId;
  String? lastGameId;

  /// Кто сходил последним в этом раунде, тот «вода» в следующей игре.
  String? waterId;
  List<ResultLine> results;
  String? winnerId;
  List<String> log;

  /// true — поле и карточки в приложении.
  final bool digital;

  /// Чей ход по полю: номер в [order].
  int turn;
  List<int>? dice;
  bool moved;

  /// Точка 1..6, на которой сейчас стоит сундук.
  int chestNo;

  /// Что случилось на последнем ходу.
  String? event;

  Player get current => byId(order[turn]);

  Player byId(String id) => players.firstWhere((p) => p.id == id);

  Map<String, dynamic> toJson() => {
        'players': players.map((e) => e.toJson()).toList(),
        'round': round,
        'phase': phase.name,
        'order': order,
        'gameId': gameId,
        'lastGameId': lastGameId,
        'waterId': waterId,
        'results': results.map((e) => e.toJson()).toList(),
        'winnerId': winnerId,
        'log': log,
        'digital': digital,
        'turn': turn,
        'dice': dice,
        'moved': moved,
        'chestNo': chestNo,
        'event': event,
      };

  factory Match.fromJson(Map<String, dynamic> j) => Match(
        players: (j['players'] as List)
            .map((e) => Player.fromJson(e as Map<String, dynamic>))
            .toList(),
        round: j['round'] as int,
        phase: Phase.values.byName(j['phase'] as String),
        order: (j['order'] as List).cast<String>().toList(),
        gameId: j['gameId'] as String?,
        lastGameId: j['lastGameId'] as String?,
        waterId: j['waterId'] as String?,
        results: (j['results'] as List)
            .map((e) => ResultLine.fromJson(e as Map<String, dynamic>))
            .toList(),
        winnerId: j['winnerId'] as String?,
        log: (j['log'] as List).cast<String>().toList(),
        digital: j['digital'] as bool? ?? false,
        turn: j['turn'] as int? ?? 0,
        dice: (j['dice'] as List?)?.cast<int>().toList(),
        moved: j['moved'] as bool? ?? false,
        chestNo: j['chestNo'] as int? ?? 1,
        event: j['event'] as String?,
      );
}
