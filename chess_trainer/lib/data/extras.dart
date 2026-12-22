/// Боковые ответы соперника, связь дебютов с ловушками и темы задач.
/// Вариант записывается от хода, на котором соперник свернул с главной линии:
/// `3...Nf6 4.Nc3 Be7` — всё до этого хода берётся из главной линии.
library;

/// Дебюты, выучив которые, открываешь ловушку. Пусто — ловушка доступна сразу.
const Map<String, List<String>> kParents = {
  't_legal': ['o_w_italian', 'o_w_vs_philidor'],
  't_friedliver': ['o_w_italian'],
  't_opera': ['o_w_vs_philidor'],
  't_petrov': ['o_w_vs_petrov'],
  't_caro': ['o_w_vs_caro'],
  't_blackburne': ['o_b_italian'],
  't_traxler': ['o_b_twoknights'],
  't_noah': ['o_b_ruy', 'o_b_berlin'],
  't_elephant': ['o_b_qgd'],
  't_budapest': ['o_b_budapest'],
  't_lasker': ['o_b_albin'],
  't_magnussmith': ['o_w_open'],
  't_fishing': ['o_b_ruy'],
  't_wurzburger': ['o_w_viennagambit'],
  't_tarrasch': ['o_w_ruy'],
  't_mortimer': ['o_b_berlin'],
};

/// Тема задач, связанная с ловушкой.
const Map<String, String> kThemes = {
  't_scholar': 'mate',
  't_legal': 'mate',
  't_petrov': 'pin',
  't_caro': 'mate',
  't_opera': 'sac',
  't_friedliver': 'att',
  't_blackburne': 'mate',
  't_elephant': 'hang',
  't_noah': 'hang',
  't_budapest': 'mate',
  't_traxler': 'sac',
  't_lasker': 'sac',
  't_siberian': 'mate',
  't_magnussmith': 'sac',
  't_marshall': 'fork',
  't_fishing': 'mate',
  't_monticelli': 'sac',
  't_wurzburger': 'hang',
  't_tarrasch': 'hang',
  't_mortimer': 'fork',
  't_rubinstein': 'hang',
};

const Map<String, List<String>> kVariations = {
  'o_w_italian': ['3...Nf6 4.d3 Bc5'],
  'o_w_evans': ['5...Be7 6.d4 Na5', '4...Bb6 5.a4 a6 6.Nc3'],
  'o_w_ruy': ['3...Nf6 4.O-O Nxe4 5.d4 Nd6 6.Bxc6 dxc6 7.dxe5 Nf5 8.Qxd8+ Kxd8 9.Nc3'],
  'o_w_scotch': ['4...Bc5 5.Be3 Qf6 6.c3 Nge7', '4...Qh4 5.Nc3 Bb4'],
  'o_w_kg': ['3...Be7 4.Bc4 Bh4+ 5.g3 fxg3 6.O-O', '3...Nf6 4.e5 Nh5'],
  'o_w_alapin': ['2...Nf6 3.e5 Nd5 4.d4 cxd4'],
  'o_w_open': ['5...Nc6 6.Bg5 e6 7.Qd2'],
  'o_w_qg': ['4...Nbd7 5.e3'],
  'o_w_catalan': ['6...c6 7.Qc2', '6...Nbd7 7.Qc2 c6 8.Nbd2'],
  'o_b_najdorf': ['6.Bg5 e6 7.f4 Be7 8.Qf3 Qc7 9.O-O-O', '6.Be2 e5 7.Nb3 Be7 8.O-O O-O'],
  'o_w_english': ['2...Nc6 3.g3 g6 4.Bg2 Bg7 5.d3', '4...Bb4 5.Bg2'],
  'o_b_french': ['3.Nd2 Nf6 4.e5 Nfd7 5.Bd3 c5 6.c3 Nc6 7.Ne2 cxd4 8.cxd4', '4.e5 Nfd7 5.f4 c5 6.Nf3 Nc6'],
  'o_b_grunfeld': ['7.Bc4 O-O 8.Ne2 Nc6', '8.Rb1 O-O 9.Be2'],
  'o_b_caro': ['3.e5 Bf5 4.Nf3'],
  'o_b_kid': ['5.f3 O-O 6.Be3 e5 7.d5 Nh5'],
  'o_b_slav': ['6.Ne5 Nbd7 7.Nxc4'],
  'o_b_nimzo': ['4.Qc2 O-O 5.a3 Bxc3+ 6.Qxc3 b6', '4.f3 d5 5.a3 Bxc3+ 6.bxc3 c5 7.e3 O-O'],
  'o_b_berlin': ['4.d3 Bc5'],
  'o_b_philidor': ['4.dxe5 Nxe4 5.Qd5'],
  'o_b_alekhine': ['4.c4 Nb6 5.f4 dxe5 6.fxe5 Nc6 7.Be3'],
  'o_w_vs_petrov': ['6...Bd6 7.O-O O-O 8.c4'],
  'o_w_vs_philidor': ['3...Nf6 4.Nc3 Nbd7 5.Bc4 Be7 6.O-O'],
  'o_b_italian': ['4.b4 Bb6 5.a4 a6 6.Nc3'],
  'o_b_twoknights': ['4.d3 Be7'],
  'o_b_ruy': ['4.Bxc6 dxc6'],
};

/// Дополнительные пути только для просмотра (в тренировке не засчитываются).
const Map<String, List<String>> kViews = {
  'o_w_evans': ['7...dxc3 8.Qb3 Qf6 9.e5 Qg6 10.Nxc3 Nge7'],
  'o_w_kg': ['5...Qe7 6.d4', '3...d6 4.d4'],
  'o_b_twoknights': ['4.d4 exd4 5.e5 d5 6.Bb5'],
};
