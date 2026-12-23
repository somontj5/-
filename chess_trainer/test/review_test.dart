import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/data/explain.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/main.dart' show games;
import 'package:chess_trainer/ui/analysis_tab.dart';
import 'package:chess_trainer/ui/board.dart';
import 'package:chess_trainer/ui/mark_style.dart';
import 'package:chess_trainer/ui/review_screen.dart';
import 'package:chess_trainer/ui/theme.dart';

import 'badge_test.dart' show fakeSearch;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GameAnalyzer.debugSearch = fakeSearch;
  });
  tearDown(() => GameAnalyzer.debugSearch = null);

  testWidgets('разбор считает все ходы, показывает точность, значок и объяснение',
      (t) async {
    await OpeningBook.load('');
    Explain.parse(File('assets/explain.txt').readAsStringSync());
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: buildTheme(),
        home: const ReviewScreen(sans: ['e4', 'e5', 'Nf3', 'Nc6'])));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
    expect(find.textContaining('Разобрано ходов'), findsNothing);
    expect(find.textContaining('%'), findsNWidgets(2));

    await t.tap(find.byTooltip('Вперёд'));
    await t.pump(const Duration(seconds: 1));
    expect(
        find.descendant(
            of: find.byType(BoardView), matching: find.byType(MarkBadge)),
        findsOneWidget);
    expect(find.textContaining('1.e4'), findsWidgets);

    await t.ensureVisible(find.byType(EvalGraph));
    await t.pump();
    await t.tapAt(t.getRect(find.byType(EvalGraph)).centerRight -
        const Offset(2, 0));
    await t.pump(const Duration(seconds: 1));
    expect(find.textContaining('2...Nc6'), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('вкладка «Анализ»: вставленный PGN разбирается и остаётся в списке',
      (t) async {
    await OpeningBook.load('');
    await games.load();
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: buildTheme(), home: const Scaffold(body: AnalysisTab())));

    Future<void> run(String text) async {
      await t.enterText(find.byType(TextField), text);
      await t.ensureVisible(find.text('Разобрать'));
      await t.pump();
      await t.tap(find.text('Разобрать'));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 500));
      }
    }

    await run('1. e4 e5 2. Zz9');
    expect(find.textContaining('Не получается прочитать ход'), findsOneWidget);
    expect(games.games, isEmpty);

    await run('1. e4 e5 2. Nf3 Nc6 1-0');
    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(games.games.single.sans, ['e4', 'e5', 'Nf3', 'Nc6']);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Вставленная партия'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });
}
