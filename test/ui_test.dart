import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:party_quest/main.dart';
import 'package:party_quest/models/models.dart';
import 'package:provider/provider.dart';

import 'controller_test.dart' show make, walk;

void main() {
  for (final (size, players) in const [
    (Size(568, 320), 6),
    (Size(640, 360), 4),
    (Size(915, 412), 4),
    (Size(1280, 800), 2),
  ]) {
    testWidgets('все экраны без переполнений $size, игроков $players', (
      t,
    ) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final c = await make(players: players);
      for (final p in c.match!.players) {
        p.cards = [...CardType.values, ...CardType.values];
      }
      Future<void> pump() => t.pump(const Duration(seconds: 1));
      Future<void> check() async {
        await pump();
        expect(t.takeException(), isNull);
      }

      await t.pumpWidget(
        ChangeNotifierProvider.value(value: c, child: const PartyApp()),
      );
      await check();
      await t.tap(find.textContaining('Сундучок').last);
      await check();
      await t.tap(find.byKey(const ValueKey('item-fighter')));
      await t.pumpAndSettle();
      await t.tap(find.text('P2').last);
      await check();
      c.rollMove();
      await check();
      walk(c);
      await check();
      c.match!.offer = true;
      c.notifyListeners();
      await check();
      c.skipChest();
      while (c.match!.phase == Phase.board) {
        if (c.match!.dice == null) c.rollMove();
        walk(c);
        c.endTurn();
      }
      for (var i = 0; i < 40 && c.match!.phase == Phase.wheel; i++) {
        await t.pump(const Duration(milliseconds: 400));
      }
      expect(c.match!.phase, Phase.play);
      c.match!.gameId = 'roosters';
      c.notifyListeners();
      await check();
      c.openResults();
      await check();
      for (var i = 0; i < players - 1; i++) {
        await t.tap(find.byKey(ValueKey('place-p$i')));
        await pump();
      }
      await t.tap(find.text('Выдать награды'));
      await check();
      expect(c.match!.phase, Phase.summary);
      c.leaveToMenu();
      await check();
      await t.tap(find.text('Правила'));
      await check();
      await t.tap(find.text('Понятно'));
      await t.pumpAndSettle();
      await t.tap(find.text('Новая игра'));
      await t.pumpAndSettle();
      await check();
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
