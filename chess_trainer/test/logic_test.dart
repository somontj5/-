import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/data/lines.dart';
import 'package:chess_trainer/logic/engine.dart';
import 'package:chess_trainer/logic/progress.dart';
import 'package:chess_trainer/logic/puzzles.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('каждый путь учится отдельно: 3 чистых по одному пути не выучивают линию', () async {
    final p = Progress();
    await p.load();
    final t = allLines.firstWhere((l) => l.id == 't_legal');
    final it = allLines.firstWhere((l) => l.id == 'o_w_italian');
    final n = it.paths.length;
    expect(n >= 2, isTrue);
    expect(p.isUnlocked(t), isFalse);
    p.recordPass('o_w_italian', path: 0, mistakes: 0, hints: 0);
    p.recordPass('o_w_italian', path: 0, mistakes: 0, hints: 0);
    expect(p.streakOfPath('o_w_italian', 0), 2);
    expect(p.recordPass('o_w_italian', path: 0, mistakes: 0, hints: 1), PassResult.hinted);
    expect(p.streakOfPath('o_w_italian', 0), 0);
    expect(p.recordPass('o_w_italian', path: 0, mistakes: 2, hints: 0), PassResult.withMistakes);
    for (var i = 0; i < Progress.goal; i++) {
      p.recordPass('o_w_italian', path: 0, mistakes: 0, hints: 0);
    }
    expect(p.pathDone('o_w_italian', 0), isTrue);
    expect(p.pathDone('o_w_italian', 1), isFalse);
    expect(p.isLearned('o_w_italian'), isFalse);
    expect(p.starsOf('o_w_italian'), 3);
    expect(p.totalStars('o_w_italian'), 3 * n);
    expect(p.isUnlocked(t), isFalse);
    expect(p.nextPath('o_w_italian'), 1);
    for (var k = 1; k < n; k++) {
      for (var i = 0; i < Progress.goal; i++) {
        p.recordPass('o_w_italian', path: k, mistakes: 0, hints: 0);
      }
    }
    expect(p.isLearned('o_w_italian'), isTrue);
    expect(p.starsOf('o_w_italian'), 3 * n);
    expect(p.isUnlocked(t), isTrue);
    expect(p.unlockedBy('o_w_italian').length >= 2, isTrue);
  });

  test('1 дебют с 3 путями = 9 звёзд', () async {
    final p = Progress();
    await p.load();
    final three = allLines.firstWhere((l) => l.paths.length == 3);
    expect(p.totalStars(three.id), 9);
    for (var k = 0; k < 3; k++) {
      for (var i = 0; i < 3; i++) {
        p.recordPass(three.id, path: k, mistakes: 0, hints: 0);
      }
    }
    expect(p.starsOf(three.id), 9);
    expect(p.isLearned(three.id), isTrue);
  });

  test('интервальное повторение: 1, 3, 7 дней, провал возвращает на день', () async {
    var now = DateTime(2025, 1, 1);
    final p = Progress(clock: () => now);
    await p.load();
    for (var i = 0; i < Progress.goal; i++) {
      p.recordPass('t_fool', mistakes: 0, hints: 0);
    }
    expect(p.isLearned('t_fool'), isTrue);
    expect(p.isDue('t_fool'), isFalse);
    now = now.add(const Duration(days: 1, hours: 1));
    expect(p.isDue('t_fool'), isTrue);
    p.recordPass('t_fool', mistakes: 0, hints: 0);
    expect(p.isDue('t_fool'), isFalse);
    expect(p.daysLeft('t_fool'), 3);
    now = now.add(const Duration(days: 3, hours: 1));
    p.recordPass('t_fool', mistakes: 0, hints: 0);
    expect(p.daysLeft('t_fool'), 7);
    now = now.add(const Duration(days: 7, hours: 1));
    p.recordPass('t_fool', mistakes: 1, hints: 0);
    expect(p.daysLeft('t_fool'), 1);
  });

  test('бот ведёт в выученную ловушку', () async {
    final p = Progress();
    await p.load();
    for (var i = 0; i < 3; i++) {
      p.recordPass('t_scholar', mistakes: 0, hints: 0);
    }
    final bot = BotBrain(p, Side.white);
    expect(bot.pool.map((l) => l.id), contains('t_scholar'));
    final g = ch.Chess();
    final hist = <String>[];
    final line = allLines.firstWhere((l) => l.id == 't_scholar');
    for (var i = 0; i < 4; i++) {
      final cands = bot.matching(hist).where((c) => c.$2.length > hist.length);
      final m = i.isEven
          ? moveFromSan(g, cands.first.$2[hist.length])!
          : bot.choose(g, hist).move;
      hist.add(normSan(g.move_to_san(m)));
      g.make_move(m);
    }
    // партия идёт по главному или боковому пути ловушки
    expect(
        line.paths.any((p) =>
            [for (var i = 0; i < 4; i++) normSan(p[i])].join(' ') == hist.join(' ')),
        isTrue);
    final g2 = ch.Chess();
    g2.move('h4');
    final c = bot.choose(g2, ['h4']);
    expect(g2.generate_moves().any((m) => m.from == c.move.from && m.to == c.move.to), isTrue);
  });

  test('задачи: рейтинг подстраивается, нерешённые возвращаются 1/3/7 дней', () async {
    var now = DateTime(2025, 1, 1);
    final s = PuzzleStore(clock: () => now);
    await s.load(text: '''a|rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2|g1f3 b8c6 f1c4|1500|other
b|rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2|g1f3 b8c6 f1c4|900|mate''');
    expect(s.all.length, 2);
    final a = s.all[0], b = s.all[1];
    s.record(a, ok: true);
    expect(s.rating > 1000, isTrue);
    final r = s.rating;
    s.record(b, ok: false);
    expect(s.rating < r, isTrue);
    expect(s.dueCount, 0);
    now = now.add(const Duration(days: 1, hours: 1));
    expect(s.dueCount, 1);
    expect(s.next()!.id, 'b');
    s.record(b, ok: false); // повторная ошибка — реже
    now = now.add(const Duration(days: 2));
    expect(s.dueCount, 0);
    now = now.add(const Duration(days: 2));
    expect(s.dueCount, 1);
    s.record(b, ok: true);
    expect(s.dueCount, 0);
  });

  test('moveFromUci находит ход', () {
    final g = ch.Chess();
    final m = moveFromUci(g, 'e2e4')!;
    expect(m.toAlgebraic, 'e4');
  });
}
