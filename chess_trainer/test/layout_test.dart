import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/data/lines.dart';
import 'package:chess_trainer/main.dart';
import 'package:chess_trainer/ui/line_screen.dart';
import 'package:chess_trainer/ui/bot_game_screen.dart';
import 'package:chess_trainer/ui/friend_screen.dart';
import 'package:chess_trainer/logic/clock.dart';
import 'package:chess_trainer/ui/puzzle_screen.dart';
import 'package:chess_trainer/ui/review_screen.dart';
import 'package:chess_trainer/ui/theme.dart';

void main() {
  for (final size in const [Size(360, 640), Size(360, 720), Size(412, 915)]) {
    testWidgets('нет переполнений на ${size.width.toInt()}x${size.height.toInt()}', (t) async {
      SharedPreferences.setMockInitialValues({});
      await progress.load();
      await puzzles.load(text: 'a|rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2|g1f3 b8c6 f1c4|1500|fork');
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const ChessTrapApp());
      for (final label in [
        'Учить', 'Дебюты', 'Ловушки', 'Задачи', 'Играть', 'Вдвоём', 'По сети', 'С ботом',
        'Анализ', 'Прогресс', 'Учить'
      ]) {
        await t.tap(find.text(label).last);
        await t.pump(const Duration(milliseconds: 300));
        await t.pump(const Duration(milliseconds: 300));
      }
      for (final id in ['o_w_italian', 't_legal', 't_opera', 't_lasker', 'o_b_najdorf', 'o_w_danish', 'o_b_latvian', 't_fishing']) {
        final l = allLines.firstWhere((x) => x.id == id);
        for (final w in [LineScreen(line: l), TrainScreen(line: l)]) {
          await t.pumpWidget(MaterialApp(theme: buildTheme(), home: w));
          await t.pump(const Duration(seconds: 1));
          if (w is LineScreen) {
            await t.tap(find.byTooltip('Вперёд'));
            await t.pump();
            for (final tab in ['Ходы', 'О линии', 'Объяснение']) {
              await t.ensureVisible(find.text(tab));
              await t.pump();
              await t.tap(find.text(tab));
              await t.pump(const Duration(seconds: 1));
            }
          }
        }
      }
      for (final w in [const PuzzleScreen(), const ReviewScreen(sans: ['e4', 'e5']), const BotGameScreen(side: Side.black, time: TimeControl(60), analysisOn: true), const FriendGameScreen(time: TimeControl(600))]) {
        await t.pumpWidget(MaterialApp(theme: buildTheme(), home: w));
        await t.pump(const Duration(seconds: 1));
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
