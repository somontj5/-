import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/logic/clock.dart';
import 'package:chess_trainer/logic/net.dart';
import 'package:chess_trainer/data/lines.dart';
import 'package:chess_trainer/ui/board.dart';
import 'package:chess_trainer/ui/friend_screen.dart';
import 'package:chess_trainer/ui/mark_style.dart';
import 'package:chess_trainer/ui/theme.dart';

import 'badge_test.dart' show fakeSearch;

Offset center(WidgetTester t, String sq, {bool flipped = false}) {
  final r = t.getRect(find.byType(BoardView));
  final cell = r.width / 8;
  final f = 'abcdefgh'.indexOf(sq[0]), n = int.parse(sq[1]);
  return r.topLeft +
      Offset(((flipped ? 7 - f : f) + 0.5) * cell,
          ((flipped ? n - 1 : 8 - n) + 0.5) * cell);
}

Future<void> play(WidgetTester t, List<String> moves) async {
  for (final m in moves) {
    await t.tapAt(center(t, m.substring(0, 2)));
    await t.pump();
    await t.tapAt(center(t, m.substring(2)));
    await t.pump(const Duration(milliseconds: 600));
  }
}

/// Сеть без сокетов: входящие подаём вручную.
class FakeLink extends NetSession {
  FakeLink() : super.guest('x') {
    connected = true;
  }
  late void Function(Map<String, dynamic>) emit;
  final sent = <Map<String, dynamic>>[];
  @override
  set onMessage(void Function(Map<String, dynamic>)? h) {
    if (h != null) emit = h;
  }

  @override
  void send(Map<String, dynamic> m) => sent.add(m);
  @override
  Future<void> close() async {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GameAnalyzer.debugSearch = fakeSearch;
  });
  tearDown(() => GameAnalyzer.debugSearch = null);

  test('часы: идут у ходящего, добавка, флажок', () {
    var now = DateTime(2000);
    final c = ChessClock(const TimeControl(60, 2), now: () => now);
    bool? flagged;
    c.onFlag = (w) => flagged = w;
    c.moved(true); // белые сходили — пошли часы чёрных
    expect(c.left(true), const Duration(seconds: 62));
    now = now.add(const Duration(seconds: 10));
    expect(c.left(false), const Duration(seconds: 50));
    c.moved(false);
    expect(c.left(false), const Duration(seconds: 52));
    now = now.add(const Duration(seconds: 100));
    c.tick();
    expect(flagged, true);
    expect(c.left(true), Duration.zero);
    expect(c.running, isNull);
    c.dispose();
  });

  Future<void> open(WidgetTester t, Widget w) async {
    await OpeningBook.load('');
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: w));
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  }

  testWidgets('доска по центру; без анализа нет значков и тумблера; мат', (t) async {
    await open(t, const FriendGameScreen(time: TimeControl(300)));
    final board = t.getRect(find.byType(BoardView));
    expect(board.center.dy, closeTo(360, 1));
    expect(board.width, greaterThan(340));
    expect(find.byType(Switch), findsNothing);
    await play(t, ['f2f3', 'e7e5', 'g2g4', 'd8h4']);
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(MarkBadge), findsNothing);
    expect(find.text('Победили чёрные'), findsOneWidget);
    expect(find.text('Разбор партии'), findsOneWidget);
    await t.tap(find.text('Реванш'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('5:00'), findsNWidgets(2));
    await close(t);
  });

  testWidgets('по сети: гость получает время и анализ от хозяина', (t) async {
    final link = FakeLink();
    await open(
        t, FriendGameScreen(link: link, mine: Side.black, started: false));
    expect(find.text('Ждём начала партии…'), findsOneWidget);
    link.emit({'t': 'start', 'an': false, 'sec': 180, 'inc': 2});
    await t.pump();
    expect(find.text('3:00'), findsNWidgets(2));
    link.emit({'t': 'move', 'uci': 'e2e4', 'ms': 170000});
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('2:50'), findsOneWidget);
    await t.tapAt(center(t, 'e7', flipped: true));
    await t.pump();
    await t.tapAt(center(t, 'e5', flipped: true));
    await t.pump(const Duration(milliseconds: 600));
    expect(link.sent.single['uci'], 'e7e5');
    expect(link.sent.single['ms'], greaterThan(170000));
    link.emit({'t': 'flag'});
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Победа!'), findsOneWidget);
    await close(t);
  });

  testWidgets('фигуру можно перетащить', (t) async {
    await open(t, const FriendGameScreen());
    await t.dragFrom(
        center(t, 'e2'), center(t, 'e4') - center(t, 'e2'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('1. e4 '), findsOneWidget);
    await close(t);
  });

  testWidgets('значок на краю доски не вылезает за поле', (t) async {
    await open(t, const FriendGameScreen(analysisOn: true));
    await play(t, ['h2h4']);
    await t.pump(const Duration(seconds: 2));
    await play(t, ['h7h5', 'h1h3']);
    await t.pump(const Duration(seconds: 3));
    final board = t.getRect(find.byType(BoardView));
    for (final e in find.byType(MarkBadge).evaluate()) {
      final r = t.getRect(find.byWidget(e.widget));
      expect(board.expandToInclude(r), board);
    }
    expect(find.byType(MarkBadge), findsWidgets);
    await close(t);
  });
}
