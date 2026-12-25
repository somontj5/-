/// Комментарии Gemini. Модель ничего не анализирует сама: получает факты из
/// [MoveFacts], а ответ проверяется на выдуманные ходы.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'facts.dart';

/// Ключ и модель, сохранённые на устройстве.
class AiSettings {
  static const models = ['gemini-3.5-flash-lite', 'gemini-3.1-flash-lite'];
  static String key = '';
  static String model = 'gemini-3.5-flash-lite';
  static bool get ready => key.isNotEmpty;

  /// Ключ может начинаться с «AQ.», «AIza» или чего угодно: убираем только
  /// пробелы, кавычки и невидимые символы, попавшие при вставке.
  static String clean(String s) {
    var t = s.trim();
    final eq = t.indexOf('=');
    // Вставили строку вида GEMINI_API_KEY=...
    if (eq > 0 && RegExp(r'^[A-Z_ ]+$').hasMatch(t.substring(0, eq))) {
      t = t.substring(eq + 1);
    }
    return t.replaceAll(RegExp('[^\\x21-\\x7E]|["\'`]'), '');
  }

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    key = p.getString('gemini_key') ?? '';
    final m = p.getString('gemini_model');
    if (m != null && models.contains(m)) model = m;
  }

  static Future<void> save(String k, String m) async {
    key = clean(k);
    model = m;
    final p = await SharedPreferences.getInstance();
    await p.setString('gemini_key', key);
    await p.setString('gemini_model', model);
  }
}

class GeminiError implements Exception {
  final String message;
  const GeminiError(this.message);
  @override
  String toString() => message;
}

class Gemini {
  Gemini([http.Client? client]) : _http = client ?? http.Client();
  final http.Client _http;
  static const _base = 'https://generativelanguage.googleapis.com/v1beta';

  void close() => _http.close();

  Future<String> generate(String system, String prompt) async {
    final queue = [
      AiSettings.model,
      ...AiSettings.models.where((m) => m != AiSettings.model)
    ];
    final tried = <String>{};
    var listed = false;
    GeminiError last = const GeminiError('Gemini не ответил');
    while (queue.isNotEmpty) {
      final model = queue.removeAt(0);
      if (!tried.add(model)) continue;
      var res = await _post(model, system, prompt, thinking: true);
      // Модель не принимает настройку «размышления» — повторяем без неё.
      if (res.statusCode == 400 && !_isKeyError(res)) {
        res = await _post(model, system, prompt, thinking: false);
      }
      if (res.statusCode == 200) return _text(res);
      final msg = _message(res);
      if (_isKeyError(res)) {
        throw GeminiError('Google не принял ключ (${res.statusCode}): $msg'
            '${res.statusCode == 401 ? '\nНовый ключ начинает работать примерно через минуту.' : ''}');
      }
      last = res.statusCode == 429
          ? const GeminiError('Лимит запросов исчерпан, подождите немного')
          : GeminiError('Ошибка Gemini ${res.statusCode}: $msg');
      // Названия моделей поменялись — спрашиваем у Google, какие есть.
      if (res.statusCode == 404 && !listed && queue.isEmpty) {
        listed = true;
        queue.addAll(await _lite());
      }
    }
    throw last;
  }

  Future<http.Response> _post(String model, String system, String prompt,
          {required bool thinking}) =>
      _send(() => _http.post(
            Uri.parse('$_base/models/$model:generateContent'),
            headers: {
              'x-goog-api-key': AiSettings.key,
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'systemInstruction': {
                'parts': [
                  {'text': system}
                ]
              },
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {'text': prompt}
                  ]
                }
              ],
              if (thinking)
                'generationConfig': {
                  'thinkingConfig': {'thinkingLevel': 'medium'}
                },
            }),
          ));

  Future<http.Response> _send(Future<http.Response> Function() f) async {
    try {
      return await f().timeout(const Duration(seconds: 40));
    } on TimeoutException {
      throw const GeminiError('Gemini отвечает слишком долго');
    } catch (_) {
      throw const GeminiError('Нет связи с Gemini. Проверьте интернет.');
    }
  }

  Future<List<String>> _lite() async {
    final r = await _send(() => _http.get(
        Uri.parse('$_base/models?pageSize=1000'),
        headers: {'x-goog-api-key': AiSettings.key}));
    if (r.statusCode != 200) return const [];
    try {
      final list = (jsonDecode(utf8.decode(r.bodyBytes))['models'] as List)
          .map((m) => (m['name'] as String).replaceFirst('models/', ''))
          .where((n) =>
              n.contains('flash-lite') &&
              !n.contains('image') &&
              !n.contains('tts'))
          .toList()
        ..sort();
      return list.reversed.toList();
    } catch (_) {
      return const [];
    }
  }

  static bool _isKeyError(http.Response r) =>
      r.statusCode == 401 ||
      r.statusCode == 403 ||
      (r.statusCode == 400 &&
          (r.body.contains('API_KEY') || r.body.contains('API key')));

  static String _message(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes))['error']['message'] as String;
    } catch (_) {
      return r.reasonPhrase ?? '';
    }
  }

  static String _text(http.Response r) {
    try {
      final j = jsonDecode(utf8.decode(r.bodyBytes));
      final parts = j['candidates'][0]['content']['parts'] as List;
      final t = [
        for (final p in parts)
          if (p['thought'] != true) p['text'] as String? ?? ''
      ].join().trim();
      if (t.isNotEmpty) return t;
    } catch (_) {}
    throw const GeminiError('Gemini вернул пустой ответ');
  }
}

/// Что в ответе не подтверждается фактами (пусто — всё в порядке).
List<String> unsupported(String reply, MoveFacts f) {
  final bad = <String>[];
  final move = RegExp(
      r'(?<![A-Za-z])(?:[O0]-[O0](?:-[O0])?|[KQRBN][a-h]?[1-8]?x?[a-h][1-8](?:=[QRBN])?|[a-h]x[a-h][1-8](?:=[QRBN])?|[a-h][18]=[QRBN])');
  var rest = reply;
  for (final m in move.allMatches(reply)) {
    final s = m.group(0)!;
    if (!f.moves.contains(sanKey(s))) bad.add(s);
    rest = rest.replaceFirst(s, ' ');
  }
  for (final m in RegExp(r'[a-h][1-8]').allMatches(rest)) {
    if (!f.text.contains(m.group(0)!)) bad.add(m.group(0)!);
  }
  // Русская запись ходов («Кf3») обошла бы проверку.
  for (final m in RegExp(r'(?:Кр|[КФЛС])x?[a-h]?x?[a-h][1-8]').allMatches(reply)) {
    bad.add(m.group(0)!);
  }
  if (!f.mate &&
      RegExp(r'(^|[^а-яё])мат(а|у|ом|е)?($|[^а-яё])')
          .hasMatch(reply.toLowerCase())) {
    bad.add('мат');
  }
  return bad;
}

const coachPrompt = '''
Ты шахматный тренер и объясняешь ход любителю по-русски.
Тебе дают факты, посчитанные шахматным движком. Сам позицию не анализируй.

Правила:
- Используй только факты. Не придумывай ходы, угрозы, планы и клетки, которых в них нет.
- Ходы называй ровно так, как они записаны в фактах (Nf3, Bxf7+, O-O).
- Объясни ПРИЧИНУ оценки: что именно произойдёт дальше и к чему это приведёт. Называй конкретные ходы из линии и на каком по счёту ходу случается главное.
- Если есть раздел «ЧТО ГРОЗИЛО» или «ЧЕМ ГРОЗИТ ХОД», объясни его словами «если бы не этот ход…».
- Если ход плохой: что в нём не так, чем накажут и чем лучший ход лучше.
- Если ход хороший: что он даёт и почему альтернатива слабее.
- Если материал не меняется, говори о том, что видно из пояснений к ходам (развитие, центр, шах, нападение), без выдумок.
- Не хвали и не подбадривай: никаких «отличный ход», «молодец», «хорошее решение». Начинай сразу с сути: что под ударом, чего ждать, что делать дальше.
- 2–4 коротких предложения, простым языком, без вступлений, списков и разметки. Проценты и слово «движок» не повторяй без нужды.
''';

/// Убирает пустую похвалу в начале ответа, если модель всё же её добавила.
String dropPraise(String s) {
  final t = s.replaceFirst(
      RegExp(r'^\s*((это\s+)?(очень\s+)?(отличн|прекрасн|замечательн|великолепн|хорош|сильн|блестящ|превосходн)[а-яё]*\s+(ход|решение|выбор)|молодец|браво|отлично|прекрасно)\s*[!.]\s*',
          caseSensitive: false, unicode: true),
      '');
  return t.isEmpty ? s : t;
}

/// Комментарий к ходу. Ответ с выдуманными ходами отбрасывается.
Future<String> aiComment(Gemini g, MoveFacts f, {String extra = ''}) async {
  var prompt = f.text;
  for (var i = 0; i < 2; i++) {
    final r = (await g.generate('$coachPrompt$extra', prompt)).replaceAll('**', '').trim();
    final bad = unsupported(r, f);
    if (bad.isEmpty) return dropPraise(r);
    prompt = '${f.text}\nПредыдущий ответ отклонён: в фактах нет '
        '${bad.join(', ')}. Напиши заново, строго по фактам.';
  }
  throw const GeminiError('ИИ придумал лишнее, ответ отброшен');
}
