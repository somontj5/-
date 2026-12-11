import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'board.dart';
import 'data.dart';
import 'theme.dart';

enum Stage { radicals, guided, test, phrases, done }

class SessionPage extends StatefulWidget {
  const SessionPage({super.key, required this.state, required this.chars});

  final AppState state;
  final List<Hanzi> chars;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  Stage stage = Stage.radicals;
  late final Map<String, String> gloss = widget.state.glossFor(widget.chars);

  // Обучение с подсказками
  int gi = 0;
  bool gDone = false;

  // Проверка
  int round = 1;
  int ti = 0;
  bool tHinted = false;
  bool tDone = false;
  int roundMistakes = 0;
  final List<Hanzi> failed = [];
  bool roundSummary = false;
  int totalRounds = 0;

  // Фразы
  List<PhraseTask> phrases = [];
  int pi = 0;
  List<int> built = []; // индексы плиток из bank
  bool? phraseOk;
  int phraseTries = 0;
  int phraseSolved = 0;
  bool phraseRevealed = false;

  String? message;
  bool messageOk = false;
  GlobalKey<WritingBoardState> boardKey = GlobalKey();

  List<Hanzi> get chars => widget.chars;
  AppState get st => widget.state;

  void _toGuided() => setState(() {
        stage = Stage.guided;
        gi = 0;
        gDone = false;
        message = null;
        boardKey = GlobalKey();
      });

  void _nextGuided() {
    if (gi + 1 >= chars.length) {
      _startRound(1);
    } else {
      setState(() {
        gi++;
        gDone = false;
        message = null;
        boardKey = GlobalKey();
      });
    }
  }

  void _startRound(int r) => setState(() {
        stage = Stage.test;
        round = r;
        ti = 0;
        tHinted = false;
        tDone = false;
        roundMistakes = 0;
        failed.clear();
        roundSummary = false;
        message = null;
        boardKey = GlobalKey();
      });

  void _nextTest() {
    if (ti + 1 >= chars.length) {
      setState(() => roundSummary = true);
    } else {
      setState(() {
        ti++;
        tHinted = false;
        tDone = false;
        message = null;
        boardKey = GlobalKey();
      });
    }
  }

  void _skip() {
    final h = chars[ti];
    if (!failed.contains(h)) failed.add(h);
    HapticFeedback.mediumImpact();
    _nextTest();
  }

  void _hint() {
    final h = chars[ti];
    if (!failed.contains(h)) failed.add(h);
    setState(() {
      tHinted = true;
      message = 'С подсказкой круг не засчитается — иероглиф вернётся в новом круге';
      messageOk = false;
    });
    boardKey.currentState?.playDemo();
  }

  void _toPhrases() {
    final list = st.pickPhrases(count: 5);
    setState(() {
      totalRounds = round;
      phrases = list;
      pi = 0;
      built = [];
      phraseOk = null;
      phraseTries = 0;
      phraseSolved = 0;
      phraseRevealed = false;
      stage = list.isEmpty ? Stage.done : Stage.phrases;
    });
    if (list.isEmpty) st.finishSession();
  }

  void _finishAll() {
    st.finishSession();
    setState(() => stage = Stage.done);
  }

  void _nextPhrase() {
    if (pi + 1 >= phrases.length) {
      _finishAll();
    } else {
      setState(() {
        pi++;
        built = [];
        phraseOk = null;
        phraseTries = 0;
        phraseRevealed = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (stage) {
      Stage.radicals => 'Разбор по ключам',
      Stage.guided => 'С подсказками  ${gi + 1} / ${chars.length}',
      Stage.test => roundSummary
          ? 'Итоги круга $round'
          : 'Круг $round  ·  ${ti + 1} / ${chars.length}',
      Stage.phrases => 'Составьте фразу  ${pi + 1} / ${phrases.length}',
      Stage.done => 'Готово',
    };
    return PopScope(
      canPop: stage == Stage.radicals || stage == Stage.done,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Выйти из занятия?'),
            content: const Text('Прогресс этого занятия не сохранится.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Остаться')),
              TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Выйти')),
            ],
          ),
        );
        if (leave == true && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: Ik.ink)),
        ),
        body: SafeArea(
          child: switch (stage) {
            Stage.radicals => _radicals(),
            Stage.guided => _writing(chars[gi], guided: true),
            Stage.test =>
              roundSummary ? _summary() : _writing(chars[ti], guided: false),
            Stage.phrases => _phrase(),
            Stage.done => _finished(),
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- ключи

  Widget _radicals() {
    final groups = <String, List<Hanzi>>{};
    for (final h in chars) {
      groups.putIfAbsent(h.radical, () => []).add(h);
    }
    final keys = groups.keys.toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            'Ключ — смысловая часть иероглифа. Знание ключей помогает угадывать '
            'значение и запоминать написание.\n'
            'Иероглифов: ${chars.length}, ключей: ${keys.length}.',
            style: const TextStyle(color: Ik.soft, height: 1.35),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.separated(
            itemCount: keys.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final r = keys[i];
              final list = groups[r]!;
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Seal(text: r, size: 46),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(st.radicals[r] ?? r,
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final h in list)
                      Padding(
                        padding: const EdgeInsets.only(left: 58, top: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 44,
                              child: Text(h.ch,
                                  style: const TextStyle(fontSize: 28, height: 1.1)),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(h.pinyinText,
                                      style: kPinyin.copyWith(
                                          color: Ik.seal,
                                          fontWeight: FontWeight.w600)),
                                  Text(gloss[h.ch] ?? '',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 14)),
                                  if (h.components.length > 1)
                                    Text('состав: ${h.components.join(' + ')}',
                                        style: const TextStyle(
                                            fontSize: 12, color: Ik.soft)),
                                ],
                              ),
                            ),
                            Text('${h.strokeCount} черт',
                                style: const TextStyle(
                                    fontSize: 11.5, color: Ik.soft)),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: Ik.card,
            border: Border(top: BorderSide(color: Ik.ink)),
          ),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _toGuided,
              child: const Text('Перейти к письму'),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- письмо

  Widget _info(Hanzi h, {required bool showChar}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: showChar
                ? Text(h.ch,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 50, height: 1))
                : const Seal(text: '?', size: 52, filled: false),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.pinyinText,
                    style: kPinyin.copyWith(
                        fontSize: 21,
                        color: Ik.seal,
                        fontWeight: FontWeight.bold)),
                Text(gloss[h.ch] ?? '',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15)),
                Text(
                  'ключ ${h.radical} · ${h.strokeCount} черт',
                  style: const TextStyle(fontSize: 12, color: Ik.soft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _writing(Hanzi h, {required bool guided}) {
    final done = guided ? gDone : tDone;
    final showGuide = guided || tHinted;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: [
              const SizedBox(height: 6),
              _info(h, showChar: guided || tHinted || done),
              WritingBoard(
                key: boardKey,
                hanzi: h,
                ghost: showGuide || done,
                guide: showGuide,
                onStroke: () => setState(() => message = null),
                onMistake: (r) => setState(() {
                  message = r;
                  messageOk = false;
                  if (!guided) roundMistakes++;
                  HapticFeedback.lightImpact();
                }),
                onComplete: () {
                  setState(() {
                    if (guided) {
                      gDone = true;
                    } else {
                      tDone = true;
                    }
                    message = 'Верно';
                    messageOk = true;
                  });
                },
              ),
              SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    message ??
                        (guided
                            ? 'Ведите черту от зелёной точки по стрелке'
                            : 'Напишите иероглиф по памяти'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: message == null
                          ? Ik.soft
                          : (messageOk ? Ik.moss : Ik.seal),
                      fontWeight:
                          message == null ? FontWeight.normal : FontWeight.bold,
                    ),
                  ),
                ),
              ),
              if (guided) _guidedButtons(done) else _testButtons(done),
            ],
          ),
        ),
      ),
    );
  }

  Widget _guidedButtons(bool done) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: done ? null : () => boardKey.currentState?.playDemo(),
            child: const Text('Показать'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            onPressed: () => setState(() {
              gDone = false;
              message = null;
              boardKey = GlobalKey();
            }),
            child: const Text('Заново'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            onPressed: done ? _nextGuided : null,
            child: Text(gi + 1 >= chars.length ? 'К проверке' : 'Далее'),
          ),
        ),
      ],
    );
  }

  Widget _testButtons(bool done) {
    if (done) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _nextTest,
          child: Text(ti + 1 >= chars.length ? 'Завершить круг' : 'Далее'),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: tHinted ? null : _hint,
            child: const Text('Подсказка'),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton(
            onPressed: _skip,
            child: const Text('Пропустить'),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- итоги круга

  Widget _summary() {
    final ok = failed.isEmpty;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(child: Seal(text: ok ? '成' : '再', size: 76, filled: ok)),
          const SizedBox(height: 16),
          Text(
            ok
                ? 'Круг пройден чисто: все иероглифы написаны без пропусков и подсказок.'
                : 'Круг не засчитан. Нужно написать все иероглифы подряд, '
                    'без пропусков и подсказок. Начнём круг заново.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, height: 1.35),
          ),
          const SizedBox(height: 8),
          Text('Неверных черт за круг: $roundMistakes',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Ik.soft)),
          const SizedBox(height: 14),
          if (!ok) ...[
            const Rule('Пропущены или с подсказкой'),
            const SizedBox(height: 10),
            Expanded(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final h in failed)
                      Container(
                        width: 64,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: Ik.card,
                          border: Border.all(color: Ik.line),
                        ),
                        child: Column(
                          children: [
                            Text(h.ch, style: const TextStyle(fontSize: 32)),
                            Text(h.pinyin.first,
                                style: kPinyin.copyWith(
                                    fontSize: 12, color: Ik.seal)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ] else
            const Spacer(),
          FilledButton(
            onPressed: ok ? _toPhrases : () => _startRound(round + 1),
            child: Text(ok ? 'Дальше: составить фразу' : 'Круг ${round + 1}'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- фразы

  void _tapBank(int i) {
    if (phraseOk == true || phraseRevealed) return;
    setState(() {
      if (built.contains(i)) {
        built.remove(i);
      } else {
        built.add(i);
      }
      phraseOk = null;
    });
  }

  void _checkPhrase() {
    final t = phrases[pi];
    final answer = built.map((i) => t.bank[i]).join('|');
    final right = t.sentence.tokens.join('|');
    setState(() {
      phraseTries++;
      if (answer == right) {
        phraseOk = true;
        if (phraseTries == 1) phraseSolved++;
        HapticFeedback.selectionClick();
      } else {
        phraseOk = false;
        HapticFeedback.lightImpact();
      }
    });
  }

  void _reveal() {
    final t = phrases[pi];
    // расставляем плитки в правильном порядке
    final used = <int>{};
    final order = <int>[];
    for (final tok in t.sentence.tokens) {
      for (var i = 0; i < t.bank.length; i++) {
        if (!used.contains(i) && t.bank[i] == tok) {
          used.add(i);
          order.add(i);
          break;
        }
      }
    }
    setState(() {
      built = order;
      phraseRevealed = true;
      phraseOk = true;
    });
  }

  Widget _tile(String text, {required VoidCallback? onTap, bool used = false, Color? color}) {
    final w = st.byHanzi[text];
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: used ? Colors.transparent : Ik.card,
          border: Border.all(
              color: used ? Ik.line : (color ?? Ik.ink), width: 1.2),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text,
                style: TextStyle(
                    fontSize: 26,
                    height: 1.15,
                    color: used ? Colors.transparent : (color ?? Ik.ink))),
            if (w != null)
              Text(w.pinyin,
                  style: kPinyin.copyWith(
                      fontSize: 10.5,
                      color: used ? Colors.transparent : Ik.soft)),
          ],
        ),
      ),
    );
  }

  Widget _phrase() {
    final t = phrases[pi];
    final ok = phraseOk == true;
    final bad = phraseOk == false;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Rule('Переведите на китайский'),
              const SizedBox(height: 10),
              Text(t.sentence.ru,
                  style: const TextStyle(fontSize: 22, height: 1.3)),
              const SizedBox(height: 18),
              const Rule('Ваша фраза'),
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(minHeight: 86),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: ok
                      ? Ik.moss.withValues(alpha: 0.09)
                      : bad
                          ? Ik.seal.withValues(alpha: 0.07)
                          : Ik.card,
                  border: Border.all(
                      color: ok ? Ik.moss : (bad ? Ik.seal : Ik.line),
                      width: 1.3),
                ),
                child: built.isEmpty
                    ? const Text('Нажимайте на слова ниже по порядку',
                        style: TextStyle(color: Ik.soft))
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final i in built)
                            _tile(t.bank[i],
                                color: ok ? Ik.moss : (bad ? Ik.seal : null),
                                onTap: () => _tapBank(i)),
                        ],
                      ),
              ),
              const SizedBox(height: 18),
              const Rule('Слова'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < t.bank.length; i++)
                    _tile(t.bank[i],
                        used: built.contains(i),
                        onTap: built.contains(i) ? null : () => _tapBank(i)),
                ],
              ),
              const SizedBox(height: 14),
              if (t.unknown.isNotEmpty)
                Text(
                  'Новое слово не из вашего списка: ${t.unknown.map((u) {
                    final w = st.byHanzi[u];
                    return w == null ? u : '$u (${w.pinyin} — ${w.gloss})';
                  }).join('; ')}',
                  style: const TextStyle(fontSize: 12.5, color: Ik.soft),
                ),
              const SizedBox(height: 4),
              if (ok) ...[
                _answerBreakdown(t),
                const SizedBox(height: 12),
              ],
              if (bad)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text('Порядок слов не совпал. Попробуйте ещё раз.',
                      style: TextStyle(
                          color: Ik.seal, fontWeight: FontWeight.bold)),
                ),
              if (ok)
                FilledButton(
                  onPressed: _nextPhrase,
                  child: Text(pi + 1 >= phrases.length ? 'Завершить' : 'Дальше'),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: phraseTries >= 1 ? _reveal : _skipPhrase,
                        child: Text(phraseTries >= 1 ? 'Показать ответ' : 'Пропустить'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: built.isEmpty ? null : _checkPhrase,
                        child: const Text('Проверить'),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _skipPhrase() => _nextPhrase();

  Widget _answerBreakdown(PhraseTask t) {
    final fresh = st.selected;
    return Container(
      padding: const EdgeInsets.all(12),
      color: Ik.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t.sentence.zh, style: const TextStyle(fontSize: 22, height: 1.3)),
          const SizedBox(height: 8),
          for (final tok in t.sentence.tokens.toSet())
            if (st.byHanzi[tok] != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text.rich(TextSpan(children: [
                  TextSpan(
                      text: tok,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: fresh.contains(st.byHanzi[tok]!.id)
                              ? FontWeight.bold
                              : FontWeight.normal)),
                  TextSpan(
                      text: '  ${st.byHanzi[tok]!.pinyin}',
                      style: kPinyin.copyWith(color: Ik.seal, fontSize: 13)),
                  TextSpan(
                      text: '  ${st.byHanzi[tok]!.gloss}',
                      style: const TextStyle(fontSize: 13, color: Ik.soft)),
                ])),
              ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- конец

  Widget _finished() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: Seal(text: '完', size: 84)),
          const SizedBox(height: 18),
          const Text('Занятие окончено',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(
            'Иероглифов написано без подсказок: ${chars.length}. '
            'Кругов: $totalRounds.'
            '${phrases.isEmpty ? '\nПодходящих фраз для этих слов не нашлось.' : '\nФраз собрано с первой попытки: $phraseSolved из ${phrases.length}.'}\n'
            'Слова добавлены в список «знаю» — они будут встречаться во фразах как повторение.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15.5, height: 1.4),
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: [
              for (final h in chars.take(36))
                Text(h.ch, style: const TextStyle(fontSize: 27)),
            ],
          ),
          const SizedBox(height: 26),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('К списку слов'),
          ),
        ],
      ),
    );
  }
}
