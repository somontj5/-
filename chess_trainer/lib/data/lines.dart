/// База дебютов и ловушек. Линия — одна последовательность ходов от начала партии.
/// Пользователь играет за сторону `side`, ответы соперника приложение играет само.
/// В ловушках пользователь — тот, кто её ставит, а соперник идёт на приманку.
library;

import 'extras.dart';
import 'why.dart';

enum LineKind { opening, trap }

enum Side { white, black }

class TreeNode {
  final String san;
  final int ply;
  bool isMain;
  final Map<String, TreeNode> kids = {};
  TreeNode(this.san, this.ply, {this.isMain = false});
}

/// Один путь соперника: от начала партии до конца линии.
/// [diverge] — ход, с которого путь отличается от главного, [rejoin] — ход, с
/// которого дальше всё снова как в главном пути (null — продолжение своё).
class LinePath {
  final List<String> moves;
  final int diverge;
  final int? rejoin;
  final bool view;
  const LinePath(this.moves, this.diverge, this.rejoin, {this.view = false});

  bool get isMain => diverge < 0;

  /// 0 — общий с главным путём до развилки, 1 — отличие, 2 — снова как в главном.
  int zone(int ply) {
    if (isMain || ply < diverge) return 0;
    if (rejoin != null && ply >= rejoin!) return 2;
    return 1;
  }
}

/// Подпись хода: `5.Nf3` или `5...Nf6`.
String plyLabel(int ply, String san) =>
    ply.isEven ? '${ply ~/ 2 + 1}.$san' : '${ply ~/ 2 + 1}...$san';

class OpeningLine {
  final String id;
  final String title;
  final LineKind kind;
  final Side side;
  final List<String> moves;
  final String summary;
  final String outcome;

  /// Комментарии: ключ `5.` — ход белых №5, `5...` — ход чёрных №5.
  final Map<String, String> notes;

  OpeningLine(this.id, this.title, this.kind, this.side, String pgn,
      this.summary,
      {this.outcome = '', this.notes = const {}})
      : moves = parsePgn(pgn);

  bool get isTrap => kind == LineKind.trap;

  List<String> get variationTexts => kVariations[id] ?? const [];
  List<String> get parents => kParents[id] ?? const [];
  String? get theme => kThemes[id];

  /// Все пути: главный и боковые ответы соперника.
  late final List<List<String>> paths = _buildPaths();

  /// «Зачем»: идея, план, типичная ошибка соперника.
  (String, String, String)? get why => kWhy[id];

  List<String> get viewTexts => kViews[id] ?? const [];

  /// Пути, которые учатся: главный и боковые.
  late final List<LinePath> pathInfo = [
    LinePath(moves, -1, null),
    for (var i = 1; i < paths.length; i++) _info(paths[i], false),
  ];

  /// Дополнительные пути только для просмотра.
  late final List<LinePath> viewInfo = [
    for (final v in viewTexts) _info(_pathOf(v), true),
  ];

  LinePath _info(List<String> p, bool view) {
    var d = 0;
    while (d < p.length &&
        d < moves.length &&
        normSan(p[d]) == normSan(moves[d])) {
      d++;
    }
    int? r;
    if (p.length == moves.length) {
      var k = p.length;
      while (k > d && normSan(p[k - 1]) == normSan(moves[k - 1])) {
        k--;
      }
      if (k < p.length) r = k;
    }
    return LinePath(p, d, r, view: view);
  }

  List<String> _pathOf(String v) {
    final m = RegExp(r'^(\d+)(\.\.\.|\.)').firstMatch(v.trim());
    final n = int.parse(m!.group(1)!);
    final ply = (n - 1) * 2 + (m.group(2) == '...' ? 1 : 0);
    return [...moves.take(ply), ...parsePgn(v)];
  }

  /// Дерево ходов: у соперника может быть несколько ответов, у вас — один.
  late final TreeNode tree = _buildTree();

  List<List<String>> _buildPaths() {
    final res = <List<String>>[moves];
    for (final v in variationTexts) {
      res.add(_pathOf(v));
    }
    return res;
  }

  TreeNode _buildTree() {
    final root = TreeNode('', -1, isMain: true);
    for (var i = 0; i < paths.length; i++) {
      var cur = root;
      for (var j = 0; j < paths[i].length; j++) {
        final key = normSan(paths[i][j]);
        cur = cur.kids.putIfAbsent(
            key, () => TreeNode(paths[i][j], j, isMain: i == 0));
      }
    }
    return root;
  }

  bool isUserPly(int ply) => (ply % 2 == 0) == (side == Side.white);

  String? noteAt(int ply) {
    for (final e in notes.entries) {
      final black = e.key.endsWith('...');
      final n = int.tryParse(e.key.replaceAll('.', ''));
      if (n != null && (n - 1) * 2 + (black ? 1 : 0) == ply) return e.value;
    }
    return null;
  }
}

List<String> parsePgn(String pgn) {
  final out = <String>[];
  for (final raw in pgn.split(RegExp(r'\s+'))) {
    final t = raw.replaceFirst(RegExp(r'^\d+\.(\.\.)?'), '');
    if (t.isNotEmpty) out.add(t);
  }
  return out;
}

String normSan(String s) => s.replaceAll(RegExp(r'[+#!?]'), '');

const _w = Side.white;
const _b = Side.black;
const _t = LineKind.trap;
const _o = LineKind.opening;

final List<OpeningLine> allLines = [
  // ───── ЛОВУШКИ: вы играете белыми ─────
  OpeningLine('t_scholar', 'Детский мат', _t, _w,
      '1.e4 e5 2.Bc4 Nc6 3.Qh5 Nf6 4.Qxf7#',
      'Ферзь и слон целятся в f7. Если чёрные не защитят этот пункт, будет мат на четвёртом ходу.',
      outcome: 'Мат ферзём на f7.',
      notes: {
        '3.': 'Ферзь бьёт e5 и вместе со слоном давит на f7.',
        '4.': 'Мат: ферзь на f7 защищён слоном c4.',
      }),
  OpeningLine('t_legal', 'Мат Легаля', _t, _w,
      '1.e4 e5 2.Nf3 d6 3.Bc4 Bg4 4.Nc3 g6 5.Nxe5 Bxd1 6.Bxf7+ Ke7 7.Nd5#',
      'Чёрные связали коня f3, но забыли, что конь может уйти и оставить ферзя под боем. Жертва ферзя — и мат тремя лёгкими фигурами.',
      outcome: 'Мат конём на d5. Ферзь отдан ради мата.',
      notes: {
        '5.': 'Жертва ферзя: конь берёт e5, а слон g4 забирает ферзя.',
        '6.': 'Слон берёт f7 с шахом и загоняет короля на e7.',
        '7.': 'Мат: конь d5 даёт шах, поля отхода закрыты.',
      }),
  OpeningLine('t_petrov', 'Ловушка в защите Петрова', _t, _w,
      '1.e4 e5 2.Nf3 Nf6 3.Nxe5 Nxe4 4.Qe2 Nf6 5.Nc6+ Qe7 6.Nxe7 Bxe7',
      'После 4.Qe2 чёрные должны сыграть 4...Qe7. Если конь вернётся на f6, открытый шах выигрывает ферзя.',
      outcome: 'Белые выиграли ферзя за коня.',
      notes: {
        '4.': 'Ферзь связывает коня e4. Правильный ответ чёрных — 4...Qe7.',
        '5.': 'Вскрытый шах ферзём e2 и одновременно удар по ферзю d8.',
      }),
  OpeningLine('t_caro', 'Мат конём в Каро-Канн', _t, _w,
      '1.e4 c6 2.d4 d5 3.Nc3 dxe4 4.Nxe4 Nd7 5.Qe2 Ngf6 6.Nd6#',
      'Ферзь e2 готовит удар Nd6#. Конь на d7 закрывает ферзя и слона, поэтому после 5...Ngf6 следует мат.',
      outcome: 'Мат конём на d6.',
      notes: {
        '5.': 'Ферзь e2 поддерживает коня на e4 и нацелен на линию e.',
        '6.': 'Мат: король e8 заперт собственными фигурами.',
      }),
  OpeningLine('t_opera', 'Партия в опере (Морфи)', _t, _w,
      '1.e4 e5 2.Nf3 d6 3.d4 Bg4 4.dxe5 Bxf3 5.Qxf3 dxe5 6.Bc4 Nf6 7.Qb3 Qe7 8.Nc3 c6 9.Bg5 b5 10.Nxb5 cxb5 11.Bxb5+ Nbd7 12.O-O-O Rd8 13.Rxd7 Rxd7 14.Rd1 Qe6 15.Bxd7+ Nxd7 16.Qb8+ Nxb8 17.Rd8#',
      'Знаменитая партия Пола Морфи (1858): быстрое развитие, жертвы и мат ладьёй при участии слона.',
      outcome: 'Мат ладьёй на d8.',
      notes: {
        '10.': 'Жертва коня ради открытия линий.',
        '12.': 'Длинная рокировка включает ладью в атаку.',
        '16.': 'Жертва ферзя: конь вынужден встать на b8.',
        '17.': 'Мат: ладья d8 защищена слоном g5.',
      }),
  OpeningLine('t_blackburne', 'Ловушка Блэкберна', _t, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Nd4 4.Nxe5 Qg5 5.Nxf7 Qxg2 6.Rf1 Qxe4+ 7.Be2 Nf3#',
      'Чёрные жертвуют пешку. Если белые жадно берут материал, ферзь и конь ставят мат.',
      outcome: 'Мат конём на f3.',
      notes: {
        '3...': 'Неожиданный выпад: конь идёт на d4, предлагая взять пешку.',
        '4...': 'Ферзь бьёт сразу e5 и g2.',
        '7...': 'Мат: слон e2 связан ферзём, взять коня нечем.',
      }),
  OpeningLine('t_elephant', 'Ловушка «Слон» в ферзевом гамбите', _t, _b,
      '1.d4 d5 2.c4 e6 3.Nc3 Nf6 4.Bg5 Nbd7 5.cxd5 exd5 6.Nxd5 Nxd5 7.Bxd8 Bb4+ 8.Qd2 Bxd2+ 9.Kxd2 Kxd8',
      'Белые «выигрывают» пешку d5, но после 6...Nxd5 7.Bxd8 чёрные ставят шах, разменивают ферзей и забирают слона.',
      outcome: 'Чёрные выиграли лишнюю фигуру.',
      notes: {
        '6...': 'Конь берёт коня и не боится 7.Bxd8.',
        '7...': 'Шах слоном: белый ферзь вынужден встать на d2.',
      }),
  OpeningLine('t_noah', 'Ковчег Ноя', _t, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 a6 4.Ba4 d6 5.d4 b5 6.Bb3 Nxd4 7.Nxd4 exd4 8.Qxd4 c5 9.Qd5 Be6 10.Qc6+ Bd7 11.Qd5 c4 12.Bxc4 bxc4 13.Qxc4',
      'Белые берут пешку d4, но слон b3 оказывается в ловушке за пешками b5 и c4. Он стоит чёрным двух пешек.',
      outcome: 'Слон белых пойман за две пешки.',
      notes: {
        '8...': 'Пешка c5 прогоняет ферзя с d4.',
        '11...': 'Пешка c4 запирает слона b3: ему некуда идти.',
      }),
  OpeningLine('t_budapest', 'Ловушка Кининжера (гамбит Будапешт)', _t, _b,
      '1.d4 Nf6 2.c4 e5 3.dxe5 Ng4 4.Bf4 Nc6 5.Nf3 Bb4+ 6.Nbd2 Qe7 7.a3 Ngxe5 8.axb4 Nd3#',
      'Белые берут слона на b4, а чёрные отвечают матом конём на d3.',
      outcome: 'Мат конём на d3.',
      notes: {
        '6...': 'Ферзь e7 связывает белую пешку e2 с королём.',
        '8...': 'Мат: пешка e2 связана ферзём, взять коня нечем.',
      }),
  OpeningLine('o_w_italian', 'Итальянская партия', _o, _w,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Bc5 4.c3 Nf6 5.d3 d6 6.O-O O-O 7.Re1 a6 8.Bb3',
      'Спокойная «тихая игра»: слон c4, пешки c3 и d3 и перегруппировка фигур.',
      outcome: 'Крепкий центр.'),
  OpeningLine('o_w_evans', 'Гамбит Эванса', _o, _w,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Bc5 4.b4 Bxb4 5.c3 Ba5 6.d4 exd4 7.O-O d6 8.cxd4 Bb6 9.Nc3',
      'Острый гамбит: пешка b4 за быстрый центр и открытые линии.',
      outcome: 'Центр и инициатива за пешку.'),
  OpeningLine('o_w_ruy', 'Испанская партия', _o, _w,
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 a6 4.Ba4 Nf6 5.O-O Be7 6.Re1 b5 7.Bb3 d6 8.c3 O-O 9.h3',
      'Главный дебют классических шахмат: давление на коня c6 и подготовка d4.',
      outcome: 'Классическая позиция Руи Лопеса.'),
  OpeningLine('o_w_scotch', 'Шотландская партия', _o, _w,
      '1.e4 e5 2.Nf3 Nc6 3.d4 exd4 4.Nxd4 Nf6 5.Nxc6 bxc6 6.e5 Qe7 7.Qe2 Nd5 8.c4 Ba6 9.b3',
      'Белые сразу открывают центр и получают простую игру.',
      outcome: 'Пространство и активные фигуры.'),
  OpeningLine('o_w_kg', 'Королевский гамбит', _o, _w,
      '1.e4 e5 2.f4 exf4 3.Nf3 g5 4.h4 g4 5.Ne5 Nf6 6.Bc4 d5 7.exd5 Bd6 8.d4',
      'Романтичный гамбит XIX века: пешка за атаку и открытую линию f.',
      outcome: 'Центр и атака за пешку.'),
  OpeningLine('o_w_alapin', 'Сицилианская: Алапин', _o, _w,
      '1.e4 c5 2.c3 d5 3.exd5 Qxd5 4.d4 Nf6 5.Nf3 Bg4 6.Be2 e6 7.h3 Bh5 8.O-O Nc6 9.Be3',
      'Белые строят большой центр пешками c3 и d4.',
      outcome: 'Здоровый центр.'),
  OpeningLine('o_w_open', 'Сицилианская: открытый вариант', _o, _w,
      '1.e4 c5 2.Nf3 d6 3.d4 cxd4 4.Nxd4 Nf6 5.Nc3 a6 6.Be3 e5 7.Nb3 Be6 8.f3 Be7 9.Qd2 O-O 10.O-O-O',
      'Английская атака: длинная рокировка и штурм королевского фланга.',
      outcome: 'Разносторонние рокировки.'),
  OpeningLine('o_w_qg', 'Ферзевый гамбит', _o, _w,
      '1.d4 d5 2.c4 e6 3.Nc3 Nf6 4.Bg5 Be7 5.e3 O-O 6.Nf3 h6 7.Bh4 b6 8.cxd5 Nxd5 9.Bxe7 Qxe7 10.Nxd5 exd5 11.Rc1 Be6',
      'Классика позиционной игры: размен слонов и давление по линии c.',
      outcome: 'Небольшой перевес в пространстве.'),
  OpeningLine('o_w_london', 'Лондонская система', _o, _w,
      '1.d4 d5 2.Bf4 Nf6 3.e3 e6 4.Nf3 c5 5.c3 Nc6 6.Nbd2 Bd6 7.Bg3 O-O 8.Bd3 Qe7 9.Ne5',
      'Универсальная расстановка почти против любого ответа.',
      outcome: 'Надёжная позиция с планом Ne5.'),
  OpeningLine('o_w_english', 'Английское начало', _o, _w,
      '1.c4 e5 2.Nc3 Nf6 3.Nf3 Nc6 4.g3 d5 5.cxd5 Nxd5 6.Bg2 Nb6 7.O-O Be7 8.a3 O-O 9.b4',
      'Фланговое начало: контроль поля d5 и слон на g2.',
      outcome: 'Пространство на ферзевом фланге.'),
  OpeningLine('o_w_catalan', 'Каталонское начало', _o, _w,
      '1.d4 Nf6 2.c4 e6 3.g3 d5 4.Bg2 Be7 5.Nf3 O-O 6.O-O dxc4 7.Qc2 a6 8.a4 Bd7 9.Qxc4 Bc6',
      'Слон g2 давит по диагонали на ферзевый фланг.',
      outcome: 'Давление за возвращённую пешку.'),

  OpeningLine('o_w_danish', 'Датский гамбит', _o, _w, '1.e4 e5 2.d4 exd4 3.c3 dxc3 4.Bc4 d6 5.Nxc3 Nf6 6.Nf3 Be7 7.O-O O-O 8.Qd3 Nc6 9.Bg5 Bg4',
      'Белые жертвуют две пешки за быстрое развитие и атаку по диагоналям.',
      outcome: 'Активные слоны и опасная атака.'),
  OpeningLine('o_w_viennagambit', 'Венский гамбит', _o, _w, '1.e4 e5 2.Nc3 Nf6 3.f4 d5 4.fxe5 Nxe4 5.Nf3 Be7 6.d4 O-O 7.Bd3 f5 8.exf6 Bxf6 9.O-O Nxc3 10.bxc3',
      'Белые идут на f4 и открывают линию f ради атаки в центре.',
      outcome: 'Острая игра и инициатива.'),
  OpeningLine('o_w_morra', 'Гамбит Морры', _o, _w, '1.e4 c5 2.d4 cxd4 3.c3 dxc3 4.Nxc3 Nc6 5.Nf3 d6 6.Bc4 e6 7.O-O Nf6 8.Qe2 Be7 9.Rd1 e5 10.Bg5 O-O',
      'Белые отдают пешку c ради быстрого развития и давления по открытым линиям.',
      outcome: 'Активные фигуры за пешку.'),
  OpeningLine('o_w_bdg', 'Гамбит Блэкмара — Димера', _o, _w, '1.d4 d5 2.e4 dxe4 3.Nc3 Nf6 4.f3 exf3 5.Nxf3 Bg4 6.h3 Bxf3 7.Qxf3 e6 8.Bd3 Nc6 9.Be3 Bd6',
      'Белые жертвуют пешку в центре, чтобы получить открытую линию f и быструю атаку.',
      outcome: 'Острая игра: пешка за инициативу.'),

  // ───── ДЕБЮТЫ: вы играете чёрными ─────
  OpeningLine('o_b_najdorf', 'Сицилианская: Найдорф', _o, _b,
      '1.e4 c5 2.Nf3 d6 3.d4 cxd4 4.Nxd4 Nf6 5.Nc3 a6 6.Be3 e5 7.Nb3 Be6 8.f3 Be7 9.Qd2 O-O 10.O-O-O Nbd7',
      'Самое боевое продолжение Сицилианской защиты. Пешка a6 готовит b5.',
      outcome: 'Контратака на ферзевом фланге.'),
  OpeningLine('o_b_french', 'Французская защита', _o, _b,
      '1.e4 e6 2.d4 d5 3.Nc3 Nf6 4.Bg5 Be7 5.e5 Nfd7 6.Bxe7 Qxe7 7.f4 O-O 8.Nf3 c5 9.Qd2 Nc6',
      'Чёрные контратакуют центр пешкой c5.',
      outcome: 'Нормальная французская позиция.'),
  OpeningLine('o_b_caro', 'Защита Каро-Канн', _o, _b,
      '1.e4 c6 2.d4 d5 3.Nc3 dxe4 4.Nxe4 Bf5 5.Ng3 Bg6 6.h4 h6 7.Nf3 Nd7 8.h5 Bh7 9.Bd3 Bxd3 10.Qxd3 e6',
      'Надёжная защита: слон выходит до пешки e6.',
      outcome: 'Прочная структура.'),
  OpeningLine('o_b_grunfeld', 'Защита Грюнфельда', _o, _b,
      '1.d4 Nf6 2.c4 g6 3.Nc3 d5 4.cxd5 Nxd5 5.e4 Nxc3 6.bxc3 Bg7 7.Nf3 c5 8.Be3 Qa5 9.Qd2 O-O',
      'Белые строят центр, а чёрные подрывают его фигурами.',
      outcome: 'Динамическое равновесие.'),
  OpeningLine('o_b_kid', 'Староиндийская защита', _o, _b,
      '1.d4 Nf6 2.c4 g6 3.Nc3 Bg7 4.e4 d6 5.Nf3 O-O 6.Be2 e5 7.O-O Nc6 8.d5 Ne7 9.Ne1 Nd7',
      'Чёрные дают белым центр, а потом атакуют королевский фланг.',
      outcome: 'План f5 и штурм короля.'),
  OpeningLine('o_b_slav', 'Славянская защита', _o, _b,
      '1.d4 d5 2.c4 c6 3.Nf3 Nf6 4.Nc3 dxc4 5.a4 Bf5 6.e3 e6 7.Bxc4 Bb4 8.O-O Nbd7',
      'Чёрные держат пешку d5 и выводят слона за цепь.',
      outcome: 'Очень надёжная позиция.'),
  OpeningLine('o_b_nimzo', 'Защита Нимцовича', _o, _b,
      '1.d4 Nf6 2.c4 e6 3.Nc3 Bb4 4.e3 O-O 5.Bd3 d5 6.Nf3 c5 7.O-O Nc6 8.a3 Bxc3 9.bxc3 dxc4 10.Bxc4 Qc7',
      'Слон b4 связывает коня c3 и портит пешки белых.',
      outcome: 'Сдвоенные пешки c у белых.'),
  OpeningLine('o_b_berlin', 'Берлинская защита', _o, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 Nf6 4.O-O Nxe4 5.d4 Nd6 6.Bxc6 dxc6 7.dxe5 Nf5 8.Qxd8+ Kxd8',
      '«Берлинская стена»: ранний размен ферзей и очень надёжный эндшпиль.',
      outcome: 'Эндшпиль, в котором чёрные почти не рискуют.'),
  OpeningLine('o_b_philidor', 'Защита Филидора', _o, _b,
      '1.e4 e5 2.Nf3 d6 3.d4 Nf6 4.Nc3 Nbd7 5.Bc4 Be7 6.O-O O-O 7.Qe2 c6 8.a4 exd4 9.Nxd4 Re8',
      'Пешка d6 держит e5, фигуры выходят без спешки.',
      outcome: 'Прочная игра.'),
  OpeningLine('o_b_alekhine', 'Защита Алёхина', _o, _b,
      '1.e4 Nf6 2.e5 Nd5 3.d4 d6 4.Nf3 Bg4 5.Be2 e6 6.O-O Be7 7.c4 Nb6 8.Nc3 O-O',
      'Чёрные заманивают пешки белых вперёд, чтобы потом атаковать их.',
      outcome: 'У белых пространство, у чёрных контригра.'),
  OpeningLine('o_b_scandi', 'Скандинавская защита', _o, _b,
      '1.e4 d5 2.exd5 Qxd5 3.Nc3 Qa5 4.d4 Nf6 5.Nf3 c6 6.Bc4 Bf5 7.Bd2 e6 8.Qe2 Bb4',
      'Чёрные сразу снимают пешку e4 и выводят ферзя.',
      outcome: 'Развитая позиция без слабостей.'),

  // ───── новые линии для связки «дебют → ловушки» ─────
  OpeningLine('t_friedliver', 'Жареная печень (Fried Liver)', _t, _w,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Nf6 4.Ng5 d5 5.exd5 Nxd5 6.Nxf7 Kxf7 7.Qf3+ Ke6 8.Nc3 Nb4 9.Qe4 c6 10.a3 Na6 11.d4',
      'Белые жертвуют коня на f7 и гонят короля на открытую доску. Движок оценивает позицию почти ровно: это не ловушка на выигрыш, а острая атака, где чёрным легко ошибиться.',
      outcome: 'Не выигрыш материала, а опасная инициатива: оценка движка почти равная.',
      notes: {'6.': 'Жертва коня: король вынужден взять.', '7.': 'Шах ферзём: король идёт в центр.'}),
  OpeningLine('t_traxler', 'Контратака Тракслера', _t, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Nf6 4.Ng5 Bc5 5.Nxf7 Bxf2+ 6.Kxf2 Nxe4+ 7.Ke1 Qh4+ 8.g3 Nxg3 9.Nxh8 Nxh1',
      'Чёрные отвечают на 4.Ng5 жертвой слона на f2. Белые берут материал, но король попадает под сильную атаку.',
      outcome: 'Чёрные забирают ладью h1 с сильной атакой.',
      notes: {'5...': 'Жертва слона: король вынужден выйти.', '7...': 'Шах ферзём с темпом.'}),
  OpeningLine('o_w_vs_petrov', 'Против защиты Петрова', _o, _w,
      '1.e4 e5 2.Nf3 Nf6 3.Nxe5 d6 4.Nf3 Nxe4 5.d4 d5 6.Bd3 Nc6 7.O-O Be7 8.c4',
      'Главная линия: после 3.Nxe5 d6 4.Nf3 Nxe4 5.d4 белые получают лёгкое преимущество.',
      outcome: 'Давление в центре, у белых ловушки на связке по линии e.'),
  OpeningLine('o_w_vs_caro', 'Против Каро-Канн', _o, _w,
      '1.e4 c6 2.d4 d5 3.Nc3 dxe4 4.Nxe4 Bf5 5.Ng3 Bg6 6.h4 h6 7.Nf3 Nd7 8.h5 Bh7 9.Bd3 Bxd3 10.Qxd3 e6 11.Bf4',
      'Классический вариант с ходом h4: белые получают активную игру.',
      outcome: 'Белые развиты лучше, в Каро-Канн бывают острые ловушки.'),
  OpeningLine('o_w_vs_philidor', 'Против защиты Филидора', _o, _w,
      '1.e4 e5 2.Nf3 d6 3.d4 exd4 4.Nxd4 Nf6 5.Nc3 Be7 6.Be2 O-O 7.O-O Re8 8.f4 Bf8 9.Bf3',
      'Белые занимают центр и получают больше пространства.',
      outcome: 'Пространство в центре; тут встречаются мат Легаля и партия в опере.'),
  OpeningLine('o_b_italian', 'Итальянская партия за чёрных', _o, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Bc5 4.c3 Nf6 5.d3 d6 6.O-O O-O 7.Re1 a6 8.Bb3 Ba7',
      'Симметричная схема: слон c5, затем d6 и рокировка. Слон отходит на a7.',
      outcome: 'Здоровая позиция. Здесь живёт ловушка Блэкберна.'),
  OpeningLine('o_b_twoknights', 'Защита двух коней', _o, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Nf6 4.Ng5 d5 5.exd5 Na5 6.Bb5+ c6 7.dxc6 bxc6 8.Be2 h6 9.Nf3 e4 10.Ne5 Bd6',
      'Чёрные идут на жертву пешки ради быстрого развития и атаки.',
      outcome: 'Две ловушки: жертва на f7 и контратака Тракслера.'),
  OpeningLine('o_b_ruy', 'Испанская партия за чёрных (Брейер)', _o, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 a6 4.Ba4 Nf6 5.O-O Be7 6.Re1 b5 7.Bb3 d6 8.c3 O-O 9.h3 Nb8 10.d4 Nbd7',
      'Конь возвращается на b8, чтобы выйти на лучшее поле d7.',
      outcome: 'Одна из самых надёжных систем. Ковчег Ноя ждёт после ...a6.'),
  OpeningLine('o_b_qgd', 'Отказанный ферзевый гамбит', _o, _b,
      '1.d4 d5 2.c4 e6 3.Nc3 Nf6 4.Bg5 Be7 5.e3 O-O 6.Nf3 h6 7.Bh4 b6',
      'Классическая система Тартаковера: чёрные играют b6 и Bb7.',
      outcome: 'Надёжная позиция. В ней живёт ловушка «Слон».'),
  OpeningLine('o_b_budapest', 'Гамбит Будапешт', _o, _b,
      '1.d4 Nf6 2.c4 e5 3.dxe5 Ng4 4.Bf4 Nc6 5.Nf3 Bb4+ 6.Nbd2 Qe7 7.e3 Ngxe5 8.Nxe5 Nxe5 9.Be2 O-O',
      'Чёрные отдают пешку ради быстрого развития и атаки на белого короля.',
      outcome: 'Активная игра; рядом ловушка Кининжера.'),
  OpeningLine('o_b_englund', 'Гамбит Энглунда', _o, _b, '1.d4 e5 2.dxe5 Nc6 3.Nf3 Qe7 4.Bf4 Qb4+ 5.Bd2 Qxb2 6.Bc3 Bb4 7.Qd2 Bxc3 8.Nxc3 Qxc3 9.Qxc3 Nxe5 10.Qxe5+',
      'Чёрные сразу отвечают на d4 ходом e5, пытаясь запутать соперника.',
      outcome: 'Острая игра с ловушками.'),
  OpeningLine('o_b_latvian', 'Латышский гамбит', _o, _b, '1.e4 e5 2.Nf3 f5 3.Nxe5 Qf6 4.d4 d6 5.Nc4 fxe4 6.Nc3 Qg6 7.Ne3 c6 8.Be2 Nf6 9.O-O Be7',
      'Агрессивная защита: чёрные играют f5 уже на втором ходу.',
      outcome: 'Острая игра и шансы на контратаку.'),
  OpeningLine('o_b_albin', 'Гамбит Альбина', _o, _b, '1.d4 d5 2.c4 e5 3.dxe5 d4 4.Nf3 Nc6 5.g3 Be6 6.Bg2 Qd7 7.O-O O-O-O 8.Nbd2 f6',
      'Чёрные отдают пешку, но получают сильную проходную пешку d4.',
      outcome: 'Контригра за пешку.'),
  OpeningLine('o_b_stafford', 'Гамбит Стаффорда', _o, _b, '1.e4 e5 2.Nf3 Nf6 3.Nxe5 Nc6 4.Nxc6 dxc6 5.d3 Bc5 6.Be2 h5 7.O-O Ng4 8.Bxg4 hxg4',
      'Чёрные быстро развиваются и ловят соперника на типичных ошибках.',
      outcome: 'Простые планы и ловушки.'),
  OpeningLine('o_b_dutch', 'Голландская защита', _o, _b, '1.d4 f5 2.c4 Nf6 3.g3 e6 4.Bg2 Be7 5.Nf3 O-O 6.O-O d6 7.Nc3 Qe8 8.Re1 Qh5 9.e4 fxe4',
      'Чёрные берут под контроль поле e4 и борются за инициативу.',
      outcome: 'Активная игра за чёрных.'),

  // ───── НОВЫЕ ЛОВУШКИ (найдены поиском по Maia + Stockfish) ─────
  // ───── ЛОВУШКИ ИЗ ОТКРЫТЫХ ИСТОЧНИКОВ (Википедия, Lichess) ─────
  OpeningLine('t_lasker', 'Ловушка Ласкера (гамбит Альбина)', _t, _b,
      '1.d4 d5 2.c4 e5 3.dxe5 d4 4.e3 Bb4+ 5.Bd2 dxe3 6.Bxb4 exf2+ 7.Ke2 fxg1=N+ 8.Rxg1 Bg4+',
      'Белые зевают после 4.e3: чёрные жертвуют слона, берут f2 с шахом и превращают пешку в коня. Источник: Википедия: Albin Countergambit, Lasker Trap.',
      outcome: 'Чёрные выигрывают ферзя: редкое превращение в коня.',
      notes: {'5...': 'Жертва: пешка берёт e3, слон b4 остаётся под боем.', '6...': 'Шах пешкой с f2.', '7...': 'Превращение в коня с шахом: пешка берёт g1 как конь.', '8...': 'Вилка: шах слоном, ферзь d1 пропадает.'}),
  OpeningLine('t_siberian', 'Сибирская ловушка (гамбит Мора)', _t, _b,
      '1.e4 c5 2.d4 cxd4 3.c3 dxc3 4.Nxc3 Nc6 5.Nf3 e6 6.Bc4 Qc7 7.O-O Nf6 8.Qe2 Ng4 9.h3 Nd4 10.Nxd4 Qh2#',
      'После 8...Ng4 белые должны играть 9.Nb5. Естественное 9.h3? позволяет 9...Nd4 с матом на h2. Источник: Википедия: Siberian Trap.',
      outcome: 'Мат ферзём на h2.',
      notes: {'8...': 'Конь идёт на g4 и целится в h2.', '9...': 'Угроза Nxf3+ и Qh2#.', '10...': 'Мат: король g1 заперт, ферзь прикрыт конём g4.'}),
  OpeningLine('t_magnussmith', 'Ловушка Магнуса Смита (Сицилианская)', _t, _w,
      '1.e4 c5 2.Nf3 d6 3.d4 cxd4 4.Nxd4 Nf6 5.Nc3 Nc6 6.Bc4 g6 7.Nxc6 bxc6 8.e5 dxe5 9.Bxf7+ Kxf7 10.Qxd8',
      'В атаке Фишера–Созина ответ 6...g6? ведёт к размену на c6 и удару e5; после 8...dxe5? жертва слона выигрывает ферзя. Источник: Википедия: Magnus Smith Trap.',
      outcome: 'Белые выигрывают ферзя.',
      notes: {'7.': 'Размен убирает защитника d8-ферзя.', '8.': 'Удар по коню f6 и открытие линии d.', '9.': 'Жертва слона: король берёт, ферзь d1 берёт ферзя d8.'}),
  OpeningLine('t_marshall', 'Ловушка Маршалла (защита Петрова)', _t, _b,
      '1.e4 e5 2.Nf3 Nf6 3.Nxe5 d6 4.Nf3 Nxe4 5.d4 d5 6.Bd3 Bd6 7.O-O O-O 8.c4 Bg4 9.cxd5 f5 10.Re1 Bxh2+ 11.Kxh2 Nxf2 12.Qe2 Nxd3 13.Qxd3 Bxf3 14.Qxf3 Qh4+',
      'После 10.Re1? (надо 10.Nc3) чёрные жертвуют слона на h2, вилкой коня на f2 забирают слона d3 и выигрывают ладью e1. Источник: Википедия: Marshall Trap.',
      outcome: 'Чёрные выигрывают материал: ладья e1 падает.',
      notes: {'10...': 'Неожиданный удар: слон берёт h2 с шахом.', '11...': 'Конь берёт f2: вилка на ферзя d1 и слона d3.', '14...': 'Шах ферзём: следом Qxe1.'}),
  OpeningLine('t_fishing', 'Удочка (Fishing Pole)', _t, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 a6 4.Bxc6 dxc6 5.O-O Bg4 6.h3 h5 7.hxg4 hxg4 8.Nxe5 Qh4 9.f4 g3 10.Qh5 Rxh5 11.Rf3 Qh1#',
      'Слон g4 — наживка, пешка h5 — крючок. Если белые берут слона и затем коня e5, чёрные ставят мат по линии h. Источник: Википедия: Fishing Pole Trap.',
      outcome: 'Мат ферзём на h1.',
      notes: {'6...': 'Крючок: пешка h5 открывает линию h.', '8...': 'Ферзь h4 берёт под удар h2 и f2.', '11...': 'Мат: король g1 задохнулся у края доски.'}),
  OpeningLine('t_monticelli', 'Ловушка Монтичелли (Бого-индийская)', _t, _w,
      '1.d4 Nf6 2.c4 e6 3.Nf3 Bb4+ 4.Bd2 Bxd2+ 5.Qxd2 b6 6.g3 Bb7 7.Bg2 O-O 8.Nc3 Ne4 9.Qc2 Nxc3 10.Ng5 Ne4 11.Bxe4 Bxe4 12.Qxe4 Qxg5 13.Qxa8',
      'После 9...Nxc3 удар 10.Ng5! грозит и Qxh7#, и Bxb7. Чёрные теряют качество, получая лишь пешки. Источник: Википедия: Monticelli Trap.',
      outcome: 'Белые выигрывают качество (ладью за лёгкую фигуру).',
      notes: {'10.': 'Двойная угроза: мат на h7 и вилка на b7.', '13.': 'Ферзь берёт ладью a8.'}),
  OpeningLine('t_wurzburger', 'Ловушка Вюрцбургера (гамбит Вены)', _t, _w,
      '1.e4 e5 2.Nc3 Nf6 3.f4 d5 4.fxe5 Nxe4 5.d3 Qh4+ 6.g3 Nxg3 7.Nf3 Qh5 8.Nxd5 Bg4 9.Ng5 Bxd1 10.hxg3 Bxc2 11.Nxc7+ Kd8 12.Nxa8',
      'Чёрные собирают много пешек, но ферзь на h5 и слон на c2 оказываются в ловушке. Дальше белые выигрывают фигуру. Источник: Википедия: Würzburger Trap.',
      outcome: 'Белые выигрывают лишнюю фигуру.',
      notes: {'5.': 'Спокойный ход: надо дать ферзю выйти на h4.', '10.': 'Ладья забирает коня, угроза на ферзя h5.', '11.': 'Конь берёт c7 с шахом и вилкой на ладью a8.'}),
  OpeningLine('t_tarrasch', 'Ловушка Тарраша (открытая испанская)', _t, _w,
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 a6 4.Ba4 Nf6 5.O-O Nxe4 6.d4 b5 7.Bb3 d5 8.dxe5 Be6 9.c3 Be7 10.Re1 O-O 11.Nd4 Qd7 12.Nxe6 fxe6 13.Rxe4',
      'Пешка d5 связана и держит коня e4. После 11...Qd7? размен на e6 выигрывает фигуру. Источник: Википедия: Tarrasch Trap.',
      outcome: 'Белые выигрывают коня.',
      notes: {'11.': 'Конь идёт на d4, целясь на e6.', '12.': 'Размен на e6 лишает пешку d5 защиты.', '13.': 'Ладья берёт коня e4: пешка d5 связана и не может взять.'}),
  OpeningLine('t_mortimer', 'Ловушка Мортимера (Берлин)', _t, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bb5 Nf6 4.d3 Ne7 5.Nxe5 c6 6.Bc4 Qa5+ 7.c3 Qxe5',
      'Ход 4...Ne7 нарочно слабый: если белые жадно берут пешку 5.Nxe5?, то 5...c6! бьёт слона, а при отходе ферзь вилкой берёт коня. Источник: Википедия: Mortimer Trap.',
      outcome: 'Чёрные выигрывают фигуру.',
      notes: {'5...': 'Приманка: пешка e5 «висит».', '6...': 'Шах ферзём: вилка на короля и коня e5.'}),
  OpeningLine('t_rubinstein', 'Ловушка Рубинштейна (ферзевый гамбит)', _t, _w,
      '1.d4 d5 2.Nf3 Nf6 3.c4 e6 4.Bg5 Nbd7 5.e3 Be7 6.Nc3 O-O 7.Rc1 Re8 8.Qc2 a6 9.cxd5 exd5 10.Bd3 c6 11.O-O Ne4 12.Bf4 f5 13.Nxd5 cxd5 14.Bc7 Qxc7 15.Qxc7',
      'После 12...f5? белые берут пешку d5. Взять коня нельзя: 13...cxd5? 14.Bc7 запирает ферзя на линии d8. Источник: Википедия: Rubinstein Trap.',
      outcome: 'Белые выигрывают ферзя за слона.',
      notes: {'13.': 'Конь берёт пешку d5; если взять его, ферзь попадёт в ловушку.', '14.': 'Слон c7 бьёт ферзя d8, а отступить ему некуда.', '15.': 'Ферзь берёт слона: чёрные теряют ферзя за слона.'}),
];
