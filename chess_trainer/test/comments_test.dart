import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/logic/gemini.dart';
import 'package:chess_trainer/logic/uci.dart';
import 'package:chess_trainer/ui/board.dart';
import 'package:chess_trainer/ui/coach_panel.dart';
import 'package:chess_trainer/ui/friend_screen.dart';
import 'package:chess_trainer/ui/theme.dart';

int searches = 0;
Future<List<EngLine>> fake(String fen) async {
  searches++;
  final m = ch.Chess.fromFEN(fen).generate_moves().first;
  final u = '${m.fromAlgebraic}${m.toAlgebraic}';
  return [EngLine(20, u, u)];
}

/// Коневая карусель: легальна сколько угодно долго.
List<String> moves(int n) => [
  for (var i = 0; i < n; i++) const ['Nf3', 'Nf6', 'Ng1', 'Ng8'][i % 4],
];

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GameAnalyzer.debugSearch = fake;
  });
  tearDown(() => GameAnalyzer.debugSearch = null);

  test(
    'новый ход стоит одного поиска, старые ходы не переразбираются',
    () async {
      await OpeningBook.load('');
      final a = LiveAnalysis();
      await a.setOn(true, moves(30));
      final old = a.reviews[10];
      searches = 0;
      var notified = 0;
      a.addListener(() => notified++);
      await a.update(moves(31));
      expect(searches, lessThanOrEqualTo(1));
      expect(notified, lessThan(5));
      expect(identical(a.reviews[10], old), isTrue);
      await a.update(['e4']);
      expect(a.reviews.keys, [0]);
      expect(a.reviews[0]!.san, 'e4');
    },
  );

  test('позиции из памяти совпадают с проигрыванием с нуля', () {
    for (final s in [
      moves(9),
      ['e4', 'e5', 'Nf3'],
      ['d4'],
      <String>[],
    ]) {
      final g = ch.Chess();
      for (final m in s) {
        g.move(m);
      }
      expect(gameAt(s, s.length).fen, g.fen);
    }
    expect(lastMoveAt(['e4', 'e5'], 2), {'e7', 'e5'});
  });

  test('пустая похвала убирается', () {
    expect(
      dropPraise('Отличный ход! Пешка на e5 под боем.'),
      'Пешка на e5 под боем.',
    );
    expect(dropPraise('Конь на f3 бьёт e5.'), 'Конь на f3 бьёт e5.');
  });

  for (final size in const [Size(360, 640), Size(360, 720), Size(412, 915)]) {
    testWidgets('комментарии в партии, ${size.width}x${size.height}', (
      t,
    ) async {
      await OpeningBook.load('');
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: const FriendGameScreen(comments: true),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      Future<void> tap(String sq) async {
        final r = t.getRect(find.byType(BoardView));
        final c = r.width / 8;
        await t.tapAt(
          Offset(
            r.left + ('abcdefgh'.indexOf(sq[0]) + .5) * c,
            r.top + (8 - int.parse(sq[1]) + .5) * c,
          ),
        );
        await t.pump();
      }

      for (final sq in ['d2', 'd4', 'd7', 'd5']) {
        await tap(sq);
      }
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(CoachPanel), findsOneWidget);
      expect(find.textContaining('Белые d4'), findsOneWidget);
      expect(find.textContaining('Чёрные d5'), findsOneWidget);
      expect(find.text('Смотрю на ход…'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 2));
    });
  }
}
