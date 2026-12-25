import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:party_quest/games/arena.dart';
import 'package:party_quest/games/games.dart';

void main() {
  for (final g in allGames) {
    test('${g.name}: боты заканчивают игру, все получают место', () {
      for (var seed = 0; seed < 5; seed++) {
        final a = g.create([
          for (var i = 0; i < 4; i++) Fighter('$i', 0xFF000000 + i, bot: true)
        ], Random(seed));
        var frames = 0;
        while (!a.done && frames < 60 * 90) {
          a.update(1 / 60);
          if (frames++ % 60 == 0) {
            final rec = PictureRecorder();
            a.paint(Canvas(rec));
            rec.endRecording().dispose();
          }
        }
        expect(a.done, true);
        expect(a.ranking().toSet(), {0, 1, 2, 3});
      }
    });
  }
}
