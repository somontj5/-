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
    CardType.teleport => 'Вы и выбранный игрок меняетесь местами на карте.',
    CardType.fighter => 'Соперник теряет 1 жизнь.',
    CardType.medkit => 'Восполняет 1 жизнь.',
    CardType.dice => 'Даёт сходить ещё раз.',
    CardType.shield => 'Один раз спасает от урона до вашего следующего хода.',
  };

  bool get needsTarget => this == CardType.teleport || this == CardType.fighter;
}

enum Phase { board, wheel, play, results, summary, finished }

class Settings {
  Settings({
    this.maxLives = 3,
    this.respawnLives = 3,
    this.chestsToWin = 3,
    this.chestCost = 50,
    List<int>? placePoints,
    this.cardWinners = 2,
    this.loseCardsOnDeath = true,
  }) : placePoints = placePoints ?? [20, 15, 10, 5, 0, 0];

  int maxLives;
  int respawnLives;
  int chestsToWin;
  int chestCost;
  List<int> placePoints;

  /// Сколько лучших мест после игры берут карточку из колоды.
  int cardWinners;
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
    'loseCardsOnDeath': loseCardsOnDeath,
  };

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
    maxLives: j['maxLives'] as int? ?? 3,
    respawnLives: j['respawnLives'] as int? ?? 3,
    chestsToWin: j['chestsToWin'] as int? ?? 3,
    chestCost: j['chestCost'] as int? ?? 50,
    placePoints: (j['placePoints'] as List?)?.cast<int>().toList(),
    cardWinners: j['cardWinners'] as int? ?? 2,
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
    this.prev = -1,
    List<CardType>? cards,
    this.shield = false,
    this.extraTurns = 0,
  }) : cards = cards ?? [];

  /// Клетка поля, карточки на руках и их действия (только игра на экране).
  int position;

  /// Клетка, с которой пришли: назад идти нельзя и в следующий ход.
  int prev;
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
    'prev': prev,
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
    prev: j['prev'] as int? ?? -1,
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
    this.item,
    this.lostLife = false,
    this.shielded = false,
  });
  final String playerId;
  final int place;
  final int points;
  final CardType? item;
  final bool lostLife;
  final bool shielded;

  Map<String, dynamic> toJson() => {
    'playerId': playerId,
    'place': place,
    'points': points,
    'item': item?.name,
    'lostLife': lostLife,
    'shielded': shielded,
  };
  factory ResultLine.fromJson(Map<String, dynamic> j) => ResultLine(
    playerId: j['playerId'] as String,
    place: j['place'] as int,
    points: j['points'] as int,
    item: j['item'] == null
        ? null
        : CardType.values.byName(j['item'] as String),
    lostLife: j['lostLife'] as bool? ?? false,
    shielded: j['shielded'] as bool? ?? false,
  );
}

class Match {
  Match({
    required this.players,
    this.round = 1,
    this.phase = Phase.board,
    List<String>? order,
    this.gameId,
    List<String>? played,
    List<ResultLine>? results,
    this.winnerId,
    List<String>? log,
    this.turn = 0,
    this.dice,
    this.stepsLeft = 0,
    this.moved = false,
    this.offer = false,
    this.chestNo = 1,
    this.event,
  }) : order = order ?? [],
       played = played ?? [],
       results = results ?? [],
       log = log ?? [];

  final List<Player> players;
  int round;
  Phase phase;
  List<String> order;

  String? gameId;

  /// Уже выпадавшие игры: повторов нет, пока не сыграны все.
  List<String> played;
  List<ResultLine> results;
  String? winnerId;
  List<String> log;

  /// Чей ход по полю: номер в [order].
  int turn;
  int? dice;
  int stepsLeft;
  bool moved;

  /// Игрок у клада и решает, открывать ли его.
  bool offer;

  /// Точка 1..6, на которой сейчас стоит клад.
  int chestNo;

  /// Что случилось на последнем ходу.
  String? event;

  Player get current => byId(order[turn]);

  /// Кубик брошен, фишка ещё идёт.
  bool get walking => dice != null && !moved;

  Player byId(String id) => players.firstWhere((p) => p.id == id);

  Map<String, dynamic> toJson() => {
    'players': players.map((e) => e.toJson()).toList(),
    'round': round,
    'phase': phase.name,
    'order': order,
    'gameId': gameId,
    'played': played,
    'results': results.map((e) => e.toJson()).toList(),
    'winnerId': winnerId,
    'log': log,
    'turn': turn,
    'dice': dice,
    'stepsLeft': stepsLeft,
    'moved': moved,
    'offer': offer,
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
    played: (j['played'] as List).cast<String>().toList(),
    results: (j['results'] as List)
        .map((e) => ResultLine.fromJson(e as Map<String, dynamic>))
        .toList(),
    winnerId: j['winnerId'] as String?,
    log: (j['log'] as List).cast<String>().toList(),
    turn: j['turn'] as int,
    dice: j['dice'] as int?,
    stepsLeft: j['stepsLeft'] as int,
    moved: j['moved'] as bool,
    offer: j['offer'] as bool,
    chestNo: j['chestNo'] as int,
    event: j['event'] as String?,
  );
}
