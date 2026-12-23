/// Сгенерировано tools/fix_archive.py по базе мастеров Lichess.
/// На каждый путь: (сколько полуходов есть в базе, партий в этой позиции).
library;

const Map<String, List<(int, int)>> kArchive = {
  't_scholar': [(5, 45)],
  't_legal': [(7, 4)],
  't_petrov': [(7, 351)],
  't_caro': [(9, 31)],
  't_opera': [(12, 1)],
  't_blackburne': [(6, 2)],
  't_elephant': [(18, 1)],
  't_noah': [(25, 4)],
  't_budapest': [(14, 175)],
  'o_w_italian': [(15, 239), (8, 12511)],
  'o_w_evans': [(17, 19), (12, 374), (11, 78)],
  'o_w_ruy': [(17, 32150), (17, 6237)],
  'o_w_scotch': [(17, 1843), (12, 2535), (10, 156)],
  'o_w_kg': [(15, 93), (8, 150)],
  'o_w_alapin': [(17, 655), (8, 10140)],
  'o_w_open': [(19, 9070), (13, 19220)],
  'o_w_qg': [(22, 340), (9, 977)],
  'o_w_london': [(17, 261)],
  'o_w_english': [(17, 2554), (9, 1366), (9, 2305)],
  'o_w_catalan': [(18, 4692), (13, 2965), (15, 1802)],
  'o_w_danish': [(9, 5)],
  'o_w_viennagambit': [(17, 16)],
  'o_w_morra': [(20, 4)],
  'o_w_bdg': [(13, 34)],
  'o_b_najdorf': [(20, 7409), (17, 2706), (16, 6033)],
  'o_b_french': [(18, 461), (15, 6368), (12, 13891)],
  'o_b_caro': [(20, 6797), (7, 13424)],
  'o_b_grunfeld': [(18, 1218), (16, 390), (17, 6000)],
  'o_b_kid': [(18, 6278), (14, 554)],
  'o_b_slav': [(16, 3038), (13, 4702)],
  'o_b_nimzo': [(20, 1205), (12, 7029), (14, 144)],
  'o_b_berlin': [(16, 9173), (8, 10108)],
  'o_b_philidor': [(18, 129), (9, 191)],
  'o_b_alekhine': [(16, 542), (13, 692)],
  'o_b_scandi': [(16, 565)],
  't_friedliver': [(16, 71)],
  't_traxler': [(12, 10)],
  'o_w_vs_petrov': [(15, 3838), (15, 3362)],
  'o_w_vs_caro': [(21, 2968)],
  'o_w_vs_philidor': [(17, 289), (11, 8332)],
  'o_b_italian': [(16, 491), (11, 78)],
  'o_b_twoknights': [(20, 205), (8, 7077)],
  'o_b_ruy': [(20, 7927), (8, 10697)],
  'o_b_qgd': [(14, 6487)],
  'o_b_budapest': [(18, 263)],
  'o_b_englund': [(10, 10)],
  'o_b_latvian': [(18, 27)],
  'o_b_albin': [(14, 1)],
  'o_b_stafford': [(12, 3)],
  'o_b_dutch': [(18, 15)],
  't_lasker': [(14, 1)],
  't_siberian': [(18, 1)],
  't_magnussmith': [(15, 47)],
  't_marshall': [(18, 7)],
  't_fishing': [(14, 1)],
  't_monticelli': [(25, 25)],
  't_wurzburger': [(16, 2)],
  't_tarrasch': [(21, 28)],
  't_mortimer': [(8, 162)],
  't_rubinstein': [(15, 7)],
};

/// Подпись под путём: что об этой линии говорит архив.
String? archiveText(String id, int path) {
  final a = kArchive[id];
  if (a == null || path >= a.length) return null;
  final (plies, games) = a[path];
  final move = (plies + 1) ~/ 2;
  return 'База мастеров Lichess: до $move-го хода, партий в этой позиции — $games.';
}
