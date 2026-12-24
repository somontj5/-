import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:chess_trainer/logic/analysis.dart';
import 'package:chess_trainer/logic/engine.dart';
import 'package:chess_trainer/logic/facts.dart';
import 'package:chess_trainer/logic/gemini.dart';
import 'package:chess_trainer/logic/uci.dart';

MoveFacts facts() => buildFacts(
      sans: ['e4', 'e5', 'Nf3', 'Nc6', 'Nd4'],
      review: const MoveReview(4, 'Nd4', Mark.blunder, 40, 'Bb5', 'd4'),
      before: const PosEval(30, 'f1b5', [EngLine(30, 'f1b5', 'f1b5 a7a6')]),
      after: const PosEval(300, 'e5d4', [EngLine(300, 'e5d4', 'e5d4 c2c3')]),
      passBefore: const PosEval(400, 'c6d4', [EngLine(400, 'c6d4', 'c6d4 d1h5')]),
    );

http.Response ok(String t) => http.Response.bytes(
    utf8.encode(jsonEncode({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': 'думаю', 'thought': true},
              {'text': t}
            ]
          }
        }
      ]
    })),
    200);

void main() {
  setUp(() {
    AiSettings.key = 'AQ.test';
    AiSettings.model = AiSettings.models.first;
  });

  test('факты содержат линии, лучший ход и угрозу', () {
    final f = facts();
    expect(f.text, contains('exd4'));
    expect(f.text, contains('ЛУЧШИЙ ХОД БЫЛ Bb5'));
    expect(f.text, contains('ЧТО ГРОЗИЛО'));
    expect(f.text, contains('Изменение материала у белых в этой линии (пешка = 1): -'));
    expect(f.moves, containsAll(['Nd4', 'exd4', 'Bb5']));
    expect(f.mate, isFalse);
  });

  test('выдуманные ходы, клетки и мат отклоняются', () {
    final f = facts();
    expect(unsupported('После Nd4 чёрные бьют exd4, а Bb5 был лучше.', f), isEmpty);
    expect(unsupported('Грозит Qxf7.', f), contains('Qxf7'));
    expect(unsupported('Слабое поле h8 и a3.', f), contains('a3'));
    expect(unsupported('Иначе вам поставят мат.', f), contains('мат'));
    expect(unsupported('Потеря материала.', f), isEmpty);
    expect(unsupported('Лучше Сb5.', f), isNotEmpty);
  });

  test('ключ любого вида: чистим только мусор вставки', () {
    expect(AiSettings.clean('  "AQ.Ab8x_-y" \n'), 'AQ.Ab8x_-y');
    expect(AiSettings.clean('GEMINI_API_KEY=AIzaSy\u200Babc'), 'AIzaSyabc');
  });

  test('ключ уходит в заголовке, при 404 берётся другая модель', () async {
    final urls = <String>[];
    final g = Gemini(MockClient((r) async {
      urls.add(r.url.path);
      expect(r.headers['x-goog-api-key'], 'AQ.test');
      expect(r.url.query, isEmpty);
      return r.url.path.contains('3.5')
          ? http.Response('{"error":{"message":"no"}}', 404)
          : ok('Ход exd4 выигрывает коня.');
    }));
    expect(await aiComment(g, facts()), 'Ход exd4 выигрывает коня.');
    expect(urls.last, contains('gemini-3.1-flash-lite:generateContent'));
  });

  test('обе модели пропали — берём из списка Google', () async {
    final g = Gemini(MockClient((r) async {
      if (r.method == 'GET') {
        return http.Response(
            '{"models":[{"name":"models/gemini-9-flash-lite"}]}', 200);
      }
      return r.url.path.contains('gemini-9')
          ? ok('готов')
          : http.Response('{}', 404);
    }));
    expect(await g.generate('s', 'p'), 'готов');
  });

  test('неверный ключ — понятная ошибка; выдумка — повтор и отказ', () async {
    final bad = Gemini(MockClient((_) async => http.Response(
        '{"error":{"message":"API key not valid"}}', 400)));
    await expectLater(bad.generate('s', 'p'),
        throwsA(predicate((e) => '$e'.contains('не принял ключ'))));
    var calls = 0;
    final liar = Gemini(MockClient((_) async {
      calls++;
      return ok('Грозит Qxf7.');
    }));
    await expectLater(aiComment(liar, facts()), throwsA(isA<GeminiError>()));
    expect(calls, 2);
  });

  test('слабый бот ошибается чаще сильного', () {
    const lines = [
      EngLine(50, 'a', 'a'),
      EngLine(-100, 'b', 'b'),
      EngLine(-600, 'c', 'c'),
    ];
    int best(BotLevel l) {
      final rnd = Random(1);
      return List.generate(400, (_) => pickHuman(lines, ['a', 'b', 'c', 'd'], l, rnd))
          .where((m) => m == 'a')
          .length;
    }

    expect(best(BotLevel.all[0]), lessThan(best(BotLevel.all[3])));
    expect(best(BotLevel.all[3]), greaterThan(200));
    expect(BotLevel.of(1700).uciElo, 1800);
    expect(BotLevel.of(3200).uciElo, isNull);
  });
}
