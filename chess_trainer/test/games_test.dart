import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_trainer/logic/games.dart';

void main() {
  test('PGN с метками, комментариями, вариантами и 0-0 читается', () {
    final sans = parseGameText('''
[Event "Rated game"]
[Result "1-0"]

1. e4 {[%clk 0:03:00]} e5 2. Nf3 (2. f4 exf4 (2... d5)) Nc6 ; комментарий
3. Bc4!? Bc5 4. 0-0 \$1 Nf6 1-0''');
    expect(sans,
        ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'O-O', 'Nf6']);
  });

  test('непонятный ход и пустой текст — понятная ошибка', () {
    expect(() => parseGameText('1. e4 e5 2. Qxf7'), throwsFormatException);
    expect(() => parseGameText('  '), throwsFormatException);
  });

  test('история: партия обновляется, переживает перезапуск и не растёт без конца',
      () async {
    SharedPreferences.setMockInitialValues({});
    final a = GameStore();
    await a.load();
    a.save(const SavedGame(id: '1', title: 'A', sans: ['e4']));
    a.save(const SavedGame(id: '1', title: 'A', sans: ['e4', 'e5']));
    expect(a.games.single.sans.length, 2);
    for (var i = 0; i < GameStore.limit + 5; i++) {
      a.save(SavedGame(id: 'x$i', title: 'x', sans: const ['d4']));
    }
    expect(a.games.length, GameStore.limit);
    final b = GameStore();
    await b.load();
    expect(b.games.first.id, 'x${GameStore.limit + 4}');
    b.remove(b.games.first.id);
    expect(b.games.length, GameStore.limit - 1);
  });
}
