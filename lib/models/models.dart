/// Модели данных партии. Всё сериализуется в JSON, чтобы партию можно было
/// сохранять и откатывать на шаг назад.
library;

enum ItemType { teleport, fighter, medkit, dice, shield }

extension ItemInfo on ItemType {
  String get title => switch (this) {
        ItemType.teleport => 'Телепорт',
        ItemType.fighter => 'Истребитель',
        ItemType.medkit => 'Аптечка',
        ItemType.dice => 'Кубик',
        ItemType.shield => 'Щит',
      };

  String get rule => switch (this) {
        ItemType.teleport => 'Меняет цель и тебя местами на карте.',
        ItemType.fighter => 'Сносит 1 жизнь выбранной цели.',
        ItemType.medkit => 'Восполняет 1 жизнь.',
        ItemType.dice => 'Даёт сходить ещё раз.',
        ItemType.shield => 'До конца раунда один раз не получаешь урон.',
      };

  bool get needsTarget => this == ItemType.teleport || this == ItemType.fighter;

  /// Работает только во время хода по карте.
  bool get boardOnly => this == ItemType.teleport || this == ItemType.dice;
}

enum TileType { empty, plus1, minus1, plus2, minus2, item, damage, chest }

extension TileInfo on TileType {
  String get label => switch (this) {
        TileType.empty => 'ПУСТО',
        TileType.plus1 => 'ОЧКО',
        TileType.minus1 => 'ОЧКО',
        TileType.plus2 => 'ОЧКА',
        TileType.minus2 => 'ОЧКА',
        TileType.item => 'ПРЕДМЕТ',
        TileType.damage => 'УРОН',
        TileType.chest => 'СУНДУК',
      };

  int get pointsDelta => switch (this) {
        TileType.plus1 => 1,
        TileType.minus1 => -1,
        TileType.plus2 => 2,
        TileType.minus2 => -2,
        _ => 0,
      };

  String get legend => switch (this) {
        TileType.empty => 'Ничего не происходит.',
        TileType.plus1 => '+1 очко.',
        TileType.minus1 => '−1 очко.',
        TileType.plus2 => '+2 очка.',
        TileType.minus2 => '−2 очка.',
        TileType.item => 'Берёшь случайный предмет.',
        TileType.damage => '−1 жизнь (щит спасает).',
        TileType.chest => 'Если сундук здесь, можно открыть за ключи-очки.',
      };
}

enum Phase { order, board, wheel, play, results, rewards, finished }

class Settings {
  Settings({
    this.maxLives = 3,
    this.respawnLives = 3,
    this.chestsToWin = 3,
    this.chestMin = 10,
    this.chestMax = 20,
    List<int>? placePoints,
    this.itemWinners = 2,
    this.noRepeat = true,
    this.loseItemsOnDeath = true,
    this.orderByResults = false,
  }) : placePoints = placePoints ?? [10, 8, 6, 4, 2, 0];

  int maxLives;
  int respawnLives;
  int chestsToWin;
  int chestMin;
  int chestMax;
  List<int> placePoints;
  int itemWinners;
  bool noRepeat;
  bool loseItemsOnDeath;

  /// true — следующий раунд ходит в порядке мест прошлой игры,
  /// false — порядок хода каждый раунд случайный.
  bool orderByResults;

  int pointsForPlace(int index) =>
      index < placePoints.length ? placePoints[index] : placePoints.last;

  Settings copy() => Settings.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'maxLives': maxLives,
        'respawnLives': respawnLives,
        'chestsToWin': chestsToWin,
        'chestMin': chestMin,
        'chestMax': chestMax,
        'placePoints': placePoints,
        'itemWinners': itemWinners,
        'noRepeat': noRepeat,
        'loseItemsOnDeath': loseItemsOnDeath,
        'orderByResults': orderByResults,
      };

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        maxLives: j['maxLives'] as int? ?? 3,
        respawnLives: j['respawnLives'] as int? ?? 3,
        chestsToWin: j['chestsToWin'] as int? ?? 3,
        chestMin: j['chestMin'] as int? ?? 10,
        chestMax: j['chestMax'] as int? ?? 20,
        placePoints: (j['placePoints'] as List?)?.cast<int>().toList(),
        itemWinners: j['itemWinners'] as int? ?? 2,
        noRepeat: j['noRepeat'] as bool? ?? true,
        loseItemsOnDeath: j['loseItemsOnDeath'] as bool? ?? true,
        orderByResults: j['orderByResults'] as bool? ?? false,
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
    this.shieldRound,
    List<ItemType>? items,
  }) : items = items ?? [];

  final String id;
  String name;
  int color;
  int lives;
  int points;
  int chests;
  int deaths;

  /// Раунд, до конца которого действует щит. null — щита нет.
  int? shieldRound;
  List<ItemType> items;

  bool get hasShield => shieldRound != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'lives': lives,
        'points': points,
        'chests': chests,
        'deaths': deaths,
        'shieldRound': shieldRound,
        'items': items.map((e) => e.name).toList(),
      };

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id'] as String,
        name: j['name'] as String,
        color: j['color'] as int,
        lives: j['lives'] as int,
        points: j['points'] as int? ?? 0,
        chests: j['chests'] as int? ?? 0,
        deaths: j['deaths'] as int? ?? 0,
        shieldRound: j['shieldRound'] as int?,
        items: (j['items'] as List? ?? [])
            .map((e) => ItemType.values.byName(e as String))
            .toList(),
      );
}

class Chest {
  Chest({required this.spot, required this.cost});
  final int spot;
  final int cost;

  Map<String, dynamic> toJson() => {'spot': spot, 'cost': cost};
  factory Chest.fromJson(Map<String, dynamic> j) =>
      Chest(spot: j['spot'] as int, cost: j['cost'] as int);
}

class Reward {
  Reward({required this.playerId, required this.item, this.revealed = false});
  final String playerId;
  final ItemType item;
  bool revealed;

  Map<String, dynamic> toJson() =>
      {'playerId': playerId, 'item': item.name, 'revealed': revealed};
  factory Reward.fromJson(Map<String, dynamic> j) => Reward(
        playerId: j['playerId'] as String,
        item: ItemType.values.byName(j['item'] as String),
        revealed: j['revealed'] as bool? ?? false,
      );
}

class ResultLine {
  ResultLine({
    required this.playerId,
    required this.place,
    required this.points,
    this.note = '',
  });
  final String playerId;
  final int place;
  final int points;
  final String note;

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'place': place,
        'points': points,
        'note': note,
      };
  factory ResultLine.fromJson(Map<String, dynamic> j) => ResultLine(
        playerId: j['playerId'] as String,
        place: j['place'] as int,
        points: j['points'] as int,
        note: j['note'] as String? ?? '',
      );
}

class Match {
  Match({
    required this.players,
    this.round = 1,
    this.phase = Phase.order,
    List<String>? order,
    this.turn = 0,
    this.chest,
    this.gameId,
    this.lastGameId,
    this.waterId,
    List<Reward>? rewards,
    List<ResultLine>? results,
    this.winnerId,
    List<String>? log,
  })  : order = order ?? [],
        rewards = rewards ?? [],
        results = results ?? [],
        log = log ?? [];

  final List<Player> players;
  int round;
  Phase phase;
  List<String> order;
  int turn;
  Chest? chest;
  String? gameId;
  String? lastGameId;

  /// Кто сходил последним в этом раунде — тот «вода» в следующей игре.
  String? waterId;
  List<Reward> rewards;
  List<ResultLine> results;
  String? winnerId;
  List<String> log;

  Player byId(String id) => players.firstWhere((p) => p.id == id);

  Map<String, dynamic> toJson() => {
        'players': players.map((e) => e.toJson()).toList(),
        'round': round,
        'phase': phase.name,
        'order': order,
        'turn': turn,
        'chest': chest?.toJson(),
        'gameId': gameId,
        'lastGameId': lastGameId,
        'waterId': waterId,
        'rewards': rewards.map((e) => e.toJson()).toList(),
        'results': results.map((e) => e.toJson()).toList(),
        'winnerId': winnerId,
        'log': log,
      };

  factory Match.fromJson(Map<String, dynamic> j) => Match(
        players: (j['players'] as List)
            .map((e) => Player.fromJson(e as Map<String, dynamic>))
            .toList(),
        round: j['round'] as int,
        phase: Phase.values.byName(j['phase'] as String),
        order: (j['order'] as List).cast<String>().toList(),
        turn: j['turn'] as int,
        chest: j['chest'] == null
            ? null
            : Chest.fromJson(j['chest'] as Map<String, dynamic>),
        gameId: j['gameId'] as String?,
        lastGameId: j['lastGameId'] as String?,
        waterId: j['waterId'] as String?,
        rewards: (j['rewards'] as List)
            .map((e) => Reward.fromJson(e as Map<String, dynamic>))
            .toList(),
        results: (j['results'] as List)
            .map((e) => ResultLine.fromJson(e as Map<String, dynamic>))
            .toList(),
        winnerId: j['winnerId'] as String?,
        log: (j['log'] as List).cast<String>().toList(),
      );
}
