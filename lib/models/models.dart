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
        CardType.fighter => 'Соперник теряет 1 жизнь.',
        CardType.medkit => 'Восполняет 1 жизнь.',
        CardType.dice => 'Даёт сходить ещё раз.',
        CardType.shield => 'До конца раунда один раз спасает от урона.',
      };

  bool get needsTarget =>
      this == CardType.teleport || this == CardType.fighter;
}

enum Phase { board, wheel, play, summary, finished }

class Settings {
  Settings({
    this.maxLives = 3,
    this.respawnLives = 3,
    this.chestsToWin = 3,
    this.chestCost = 50,
    List<int>? placePoints,
    this.cardWinners = 2,
    this.noRepeat = true,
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
        diceCount: j['diceCount'] as int? ?? 1,
        stopAtChest: j['stopAtChest'] as bool? ?? true,
        loseCardsOnDeath: j['loseCardsOnDeath'] as bool? ?? true,
      );
}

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
    this.bot = false,
  }) : cards = cards ?? [];

  /// Клетка поля, карточки на руках и их действия (только игра на экране).
  int position;
  List<CardType> cards;
  bool shield;
  int extraTurns;
  final bool bot;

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
        'bot': bot,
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
        bot: j['bot'] as bool? ?? false,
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
    this.phase = Phase.board,
    List<String>? order,
    this.gameId,
    this.lastGameId,
    this.waterId,
    List<ResultLine>? results,
    this.winnerId,
    List<String>? log,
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

  /// Кто сходил последним в этом раунде.
  String? waterId;
  List<ResultLine> results;
  String? winnerId;
  List<String> log;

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
        turn: j['turn'] as int? ?? 0,
        dice: (j['dice'] as List?)?.cast<int>().toList(),
        moved: j['moved'] as bool? ?? false,
        chestNo: j['chestNo'] as int? ?? 1,
        event: j['event'] as String?,
      );
}
