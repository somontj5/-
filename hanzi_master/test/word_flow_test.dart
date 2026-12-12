import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_master/board.dart';
import 'package:hanzi_master/data.dart';
import 'package:hanzi_master/session.dart';
import 'package:hanzi_master/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> draw(WidgetTester t, Finder board, List<Offset> med,
    {double scale = 1, Offset shift = Offset.zero}) async {
  final box = t.getRect(board);
  final k = box.width / kBoard;
  Offset at(Offset p) =>
      box.topLeft + (const Offset(512, 512) + (p - const Offset(512, 512)) * scale + shift) * k;
  final g = await t.startGesture(at(med.first));
  for (final p in med.skip(1)) {
    await g.moveTo(at(p));
  }
  await g.up();
  await t.pump();
}

void main() {
  testWidgets('电影 — одно слово: пишутся оба иероглифа, не на эталонном месте',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    late AppState st;
    await tester.runAsync(() async => st = await AppState.load());
    final w = st.byHanzi['电影']!;
    st.selected.add(w.id);
    expect(st.practiceWords().length, 1);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: SessionPage(state: st, chars: st.practiceChars()),
    ));
    await tester.tap(find.text('Перейти к письму'));
    await tester.pump();

    expect(find.text('С подсказками  1 / 1'), findsOneWidget);
    expect(find.text('Подробнее ›'), findsOneWidget);

    final board = find.byType(WritingBoard);
    // страница не должна прокручиваться при письме
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    for (final ch in ['电', '影']) {
      final h = st.chars[ch]!;
      for (final m in h.medians) {
        await draw(tester, board, m, scale: 0.8, shift: const Offset(40, -30));
      }
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(scroll.position.pixels, 0);
    expect(find.text('Верно'), findsOneWidget);
  });

  testWidgets('жест по полю не прокручивает страницу', (tester) async {
    tester.view.physicalSize = const Size(720, 1040); // низкий экран: страница скроллится
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    late AppState st;
    await tester.runAsync(() async => st = await AppState.load());
    st.selected.add(st.byHanzi['电影']!.id);
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: SessionPage(state: st, chars: st.practiceChars()),
    ));
    await tester.tap(find.text('Перейти к письму'));
    await tester.pump();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    final box = tester.getRect(find.byType(WritingBoard));
    final g = await tester.startGesture(box.center);
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(box.center + Offset(0, -20.0 * i));
    }
    await g.up();
    await tester.pump();
    expect(scroll.position.pixels, 0);
  });
}
