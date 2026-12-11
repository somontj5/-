import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hanzi_master/board.dart';
import 'package:hanzi_master/data.dart';
import 'package:hanzi_master/session.dart';
import 'package:hanzi_master/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> drawStroke(WidgetTester tester, Finder board, List<Offset> med) async {
  final box = tester.getRect(board);
  final k = box.width / kBoard;
  Offset at(Offset p) => box.topLeft + p * k;
  final g = await tester.startGesture(at(med.first));
  for (final p in med.skip(1)) {
    await g.moveTo(at(p));
  }
  await g.up();
  await tester.pump();
}

void main() {
  testWidgets('фраза: до подсказки только русский и поле, потом поэтапно',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    late AppState st;
    await tester.runAsync(() async => st = await AppState.load());
    final rnd = math.Random(5);
    final ws = st.words.where((w) => w.level == 1).toList()..shuffle(rnd);
    for (final w in ws.take(120)) {
      st.known.add(w.id);
    }
    for (final w in ws.skip(120).take(5)) {
      st.selected.add(w.id);
    }

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: SessionPage(
          state: st, chars: st.practiceChars(), startAtPhrases: true),
    ));
    await tester.pump();

    if (find.text('Занятие окончено').evaluate().isNotEmpty) {
      // для этого набора не нашлось фраз — повторим с другим набором
      fail('нет фраз для проверочного набора');
    }

    final task = (tester.state(find.byType(SessionPage)) as dynamic)
        .phrases[0] as PhraseTask;

    // 1. Только русский текст и поле для письма
    expect(find.text(task.sentence.ru), findsOneWidget);
    expect(find.byType(WritingBoard), findsOneWidget);
    expect(find.textContaining('Возможные иероглифы'), findsNothing);
    expect(find.text(task.sentence.zh), findsNothing);
    for (final c in task.sentence.chars) {
      expect(find.text(c), findsNothing, reason: 'иероглиф $c виден до подсказки');
    }

    // 2. Первая подсказка: набор иероглифов, но не сама фраза
    await tester.tap(find.text('Подсказка'));
    await tester.pump();
    expect(find.textContaining('Возможные иероглифы'), findsOneWidget);
    expect(find.text(task.sentence.zh), findsNothing);
    expect(find.text('Показать ответ'), findsOneWidget);
    expect(
        tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Показать ответ')).onPressed,
        isNull);

    // 3. Пишем всю фразу по чертам
    final board = find.byType(WritingBoard);
    for (final ch in task.sentence.chars) {
      final h = st.chars[ch]!;
      for (final m in h.medians) {
        await drawStroke(tester, board, m);
      }
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(find.text('Верно'), findsOneWidget);
    expect(find.text(task.sentence.zh), findsOneWidget);
  });
}
