/// База дебютов и ловушек. Линия — одна последовательность ходов от начала партии.
/// Пользователь играет за сторону `side`, ответы соперника приложение играет само.
/// В ловушках пользователь — тот, кто её ставит, а соперник идёт на приманку.
library;

import 'extras.dart';

enum LineKind { opening, trap }

enum Side { white, black }

class TreeNode {
  final String san;
  final int ply;
  bool isMain;
  final Map<String, TreeNode> kids = {};
  TreeNode(this.san, this.ply, {this.isMain = false});
}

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

  /// Дерево ходов: у соперника может быть несколько ответов, у вас — один.
  late final TreeNode tree = _buildTree();

  List<List<String>> _buildPaths() {
    final res = <List<String>>[moves];
    for (final v in variationTexts) {
      final m = RegExp(r'^(\d+)(\.\.\.|\.)').firstMatch(v.trim());
      if (m == null) continue;
      final n = int.parse(m.group(1)!);
      final ply = (n - 1) * 2 + (m.group(2) == '...' ? 1 : 0);
      res.add([...moves.take(ply), ...parsePgn(v)]);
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
  OpeningLine('t_reti', 'Миниатюра Рети', _t, _w,
      '1.e4 c6 2.d4 d5 3.Nc3 dxe4 4.Nxe4 Nf6 5.Qd3 e5 6.dxe5 Qa5+ 7.Bd2 Qxe5 8.O-O-O Nxe4 9.Qd8+ Kxd8 10.Bg5+ Kc7 11.Bd8#',
      'Рети — Тартаковер, 1910. Жертва ферзя на d8 приводит к двойному шаху и мату слоном.',
      outcome: 'Мат слоном на d8.',
      notes: {
        '9.': 'Жертва ферзя: король вынужден взять.',
        '10.': 'Двойной шах слоном и ладьёй.',
        '11.': 'Мат слоном на d8.',
      }),

  // ───── ЛОВУШКИ: вы играете чёрными ─────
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
  OpeningLine('t_fool', 'Дурацкий мат', _t, _b, '1.f3 e5 2.g4 Qh4#',
      'Самый короткий мат: после ослабляющих f3 и g4 ферзь бьёт на h4.',
      outcome: 'Мат ферзём на втором ходу.',
      notes: {'2...': 'Диагональ h4–e1 открыта, а король не защищён.'}),
  OpeningLine('t_fishing', 'Ловушка в защите двух коней', _t, _b,
      '1.e4 e5 2.Nf3 Nc6 3.Bc4 Nf6 4.Ng5 d5 5.exd5 Nxd5 6.Nxf7 Kxf7 7.Qf3+ Ke6 8.Nc3 Nb4 9.Qe4 c6',
      'Белые жертвуют коня на f7, но король чёрных выживает и оказывается сильнее атаки.',
      outcome: 'Атака белых отбита, у чёрных лишняя фигура.',
      notes: {'7...': 'Король идёт на e6: это единственный ход.'}),

  // ───── ДЕБЮТЫ: вы играете белыми ─────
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
      'Белые жертвуют коня на f7 и гонят короля на открытую доску. Чёрным нужно точно защищаться.',
      outcome: 'Опасная атака на короле в центре.',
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
];
