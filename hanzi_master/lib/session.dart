import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'board.dart';
import 'data.dart';
import 'detail.dart';
import 'theme.dart';

enum Stage { radicals, guided, test, phrases, done }

class SessionPage extends StatefulWidget {
  const SessionPage({
    super.key,
    required this.state,
    required this.chars,
    this.startAtPhrases = false,
  });

  final AppState state;
  final List<Hanzi> chars;

  /// Только для тестов: сразу открыть этап фраз.
  final bool startAtPhrases;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  Stage stage = Stage.radicals;
  late final Map<String, String> gloss = widget.state.glossFor(widget.chars);

  /// Единицы обучения — слова целиком (电影 — одно слово, а не 电 и 影).
  late final List<Word> words = widget.state.practiceWords();

  /// Какой по счёту иероглиф текущего слова пишем.
  int wc = 0;

  // Обучение с подсказками
  int gi = 0;
  bool gDone = false;

  // Проверка
  int round = 1;
  int ti = 0;
  bool tHinted = false;
  bool tDone = false;
  int roundMistakes = 0;
  final List<Word> failed = [];
  bool roundSummary = false;
  int totalRounds = 0;

  // Фразы: иероглифы пишутся от руки по одному, по порядку.
  List<PhraseTask> phrases = [];
  int pi = 0;
  int pc = 0; // какой по счёту иероглиф фразы пишем сейчас
  final List<String> written = [];
  bool bankShown = false; // подсказка 1: набор возможных иероглифов
  bool charHint = false; // подсказка 2: текущий иероглиф
  bool phraseHinted = false;
  bool phraseDone = false;
  bool phraseGaveUp = false;
  int phraseMistakes = 0;
  int phraseSolved = 0;

  String? message;
  bool messageOk = false;
  GlobalKey<WritingBoardState> boardKey = GlobalKey();

  List<Hanzi> get chars => widget.chars;
  AppState get st => widget.state;

  @override
  void initState() {
    super.initState();
    if (widget.startAtPhrases) {
      final list = st.pickPhrases(count: 5);
      phrases = list;
      stage = list.isEmpty ? Stage.done : Stage.phrases;
    }
  }

  void _toGuided() => setState(() {
    stage = Stage.guided;
    gi = 0;
    wc = 0;
    gDone = false;
    message = null;
    boardKey = GlobalKey();
  });

  void _nextGuided() {
    if (gi + 1 >= words.length) {
      _startRound(1);
    } else {
      setState(() {
        gi++;
        wc = 0;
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
    wc = 0;
    tHinted = false;
    tDone = false;
    roundMistakes = 0;
    failed.clear();
    roundSummary = false;
    message = null;
    boardKey = GlobalKey();
  });

  void _nextTest() {
    if (ti + 1 >= words.length) {
      setState(() => roundSummary = true);
    } else {
      setState(() {
        ti++;
        wc = 0;
        tHinted = false;
        tDone = false;
        message = null;
        boardKey = GlobalKey();
      });
    }
  }

  void _skip() {
    final h = words[ti];
    if (!failed.contains(h)) failed.add(h);
    HapticFeedback.mediumImpact();
    _nextTest();
  }

  void _hint() {
    final h = words[ti];
    if (!failed.contains(h)) failed.add(h);
    setState(() {
      tHinted = true;
      message =
          'С подсказкой круг не засчитается — иероглиф вернётся в новом круге';
      messageOk = false;
    });
    boardKey.currentState?.playDemo();
  }

  void _resetPhrase() {
    pc = 0;
    written.clear();
    bankShown = false;
    charHint = false;
    phraseHinted = false;
    phraseDone = false;
    phraseGaveUp = false;
    phraseMistakes = 0;
    message = null;
    boardKey = GlobalKey();
  }

  void _toPhrases() {
    final list = st.pickPhrases(count: 5);
    setState(() {
      totalRounds = round;
      phrases = list;
      pi = 0;
      phraseSolved = 0;
      _resetPhrase();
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
        _resetPhrase();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (stage) {
      Stage.radicals => 'Разбор по ключам',
      Stage.guided => 'С подсказками  ${gi + 1} / ${words.length}',
      Stage.test =>
        roundSummary
            ? 'Итоги круга $round'
            : 'Круг $round  ·  ${ti + 1} / ${words.length}',
      Stage.phrases => 'Фраза  ${pi + 1} / ${phrases.length}',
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
                child: const Text('Остаться'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Выйти'),
              ),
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
            child: Divider(height: 1, color: Ik.ink),
          ),
        ),
        body: SafeArea(
          child: switch (stage) {
            Stage.radicals => _radicals(),
            Stage.guided => _writing(words[gi], guided: true),
            Stage.test =>
              roundSummary ? _summary() : _writing(words[ti], guided: false),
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
            'Слов: ${words.length}, иероглифов: ${chars.length}, ключей: ${keys.length}.\n'
            'Нажмите на иероглиф — откроется слово с полным описанием и примерами.',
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
                          child: Text(
                            st.radicals[r] ?? r,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final h in list)
                      InkWell(
                        onTap: () => _openChar(h),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 58, top: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 44,
                                child: Text(
                                  h.ch,
                                  style: const TextStyle(
                                    fontSize: 28,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      h.pinyinText,
                                      style: kPinyin.copyWith(
                                        color: Ik.seal,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      gloss[h.ch] ?? '',
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                    if (h.components.length > 1)
                                      Text(
                                        'состав: ${h.components.join(' + ')}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Ik.soft,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Text(
                                '${h.strokeCount} черт',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Ik.soft,
                                ),
                              ),
                            ],
                          ),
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

  void _openChar(Hanzi h) {
    Word? w;
    for (final x in words) {
      if (x.hanzi.contains(h.ch)) {
        w = x;
        break;
      }
    }
    w ??= st.byHanzi[h.ch];
    if (w != null) showWordSheet(context, st, w);
  }

  /// Ячейки слова: уже написанные иероглифы видны, остальные скрыты —
  /// пока не нажата подсказка. Перевод относится ко всему слову.
  Widget _info(Word w, {required bool reveal, required bool done}) {
    final cs = w.hanzi.runes.map(String.fromCharCode).toList();
    final size = cs.length <= 2 ? 50.0 : 38.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var i = 0; i < cs.length; i++)
                _slot(
                  cs[i],
                  size,
                  shown: done || i < wc || reveal,
                  current: !done && i == wc,
                  written: done || i < wc,
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: () =>
                  showWordSheet(context, st, w, hideHanzi: !(reveal || done)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    w.pinyin,
                    style: kPinyin.copyWith(
                      fontSize: 20,
                      color: Ik.seal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    w.gloss,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, height: 1.25),
                  ),
                  const Text(
                    'Подробнее ›',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Ik.seal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(
    String ch,
    double size, {
    required bool shown,
    required bool current,
    required bool written,
  }) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: written ? Ik.card : Colors.transparent,
        border: Border.all(
          color: current ? Ik.seal : (written ? Ik.moss : Ik.line),
          width: current ? 2 : 1.4,
        ),
        borderRadius: BorderRadius.circular(2),
      ),
      child: shown
          ? Text(
              ch,
              style: TextStyle(
                fontSize: size * 0.68,
                height: 1.05,
                color: written ? Ik.ink : Ik.soft.withValues(alpha: 0.55),
              ),
            )
          : Text(
              '?',
              style: TextStyle(fontSize: size * 0.5, color: Ik.soft),
            ),
    );
  }

  void _charWritten(Word w, {required bool guided}) {
    final n = w.hanzi.runes.length;
    setState(() {
      wc++;
      message = null;
      if (wc >= n) {
        if (guided) {
          gDone = true;
        } else {
          tDone = true;
        }
        message = 'Верно';
        messageOk = true;
      } else {
        boardKey = GlobalKey();
      }
    });
    if (wc < n) HapticFeedback.selectionClick();
  }

  Widget _writing(Word w, {required bool guided}) {
    final done = guided ? gDone : tDone;
    final showGuide = guided || tHinted;
    final cs = w.hanzi.runes.map(String.fromCharCode).toList();
    final h = st.chars[cs[done ? cs.length - 1 : wc]]!;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            children: [
              const SizedBox(height: 6),
              _info(w, reveal: showGuide, done: done),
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
                onComplete: () => _charWritten(w, guided: guided),
              ),
              SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    message ??
                        (guided
                            ? 'Ведите черту от зелёной точки по стрелке'
                            : (cs.length > 1
                                  ? 'Пишите иероглифы слова по очереди: '
                                        '${wc + 1} из ${cs.length}'
                                  : 'Напишите иероглиф по памяти')),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: message == null
                          ? Ik.soft
                          : (messageOk ? Ik.moss : Ik.seal),
                      fontWeight: message == null
                          ? FontWeight.normal
                          : FontWeight.bold,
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
              wc = 0;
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
            child: Text(gi + 1 >= words.length ? 'К проверке' : 'Далее'),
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
          child: Text(ti + 1 >= words.length ? 'Завершить круг' : 'Далее'),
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
          Center(
            child: Seal(text: ok ? '成' : '再', size: 76, filled: ok),
          ),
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
          Text(
            'Неверных черт за круг: $roundMistakes',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Ik.soft),
          ),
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
                    for (final w in failed)
                      InkWell(
                        onTap: () => showWordSheet(context, st, w),
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 64),
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Ik.card,
                            border: Border.all(color: Ik.line),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                w.hanzi,
                                style: const TextStyle(fontSize: 30),
                              ),
                              Text(
                                w.pinyin,
                                style: kPinyin.copyWith(
                                  fontSize: 12,
                                  color: Ik.seal,
                                ),
                              ),
                            ],
                          ),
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

  PhraseTask get _task => phrases[pi];

  void _phraseHint() {
    setState(() {
      phraseHinted = true;
      if (!bankShown) {
        bankShown = true;
      } else {
        charHint = true;
        message = 'Подсказка: контур иероглифа и следующая черта';
        messageOk = false;
      }
    });
    if (charHint) boardKey.currentState?.playDemo();
  }

  void _phraseCharDone() {
    final ch = _task.sentence.chars[pc];
    setState(() {
      written.add(ch);
      if (written.length >= _task.sentence.chars.length) {
        phraseDone = true;
        if (!phraseHinted && phraseMistakes == 0) phraseSolved++;
        message = null;
      } else {
        pc++;
        charHint = false;
        message = null;
        boardKey = GlobalKey();
      }
    });
    HapticFeedback.selectionClick();
  }

  void _giveUpPhrase() {
    setState(() {
      phraseGaveUp = true;
      phraseDone = true;
      phraseHinted = true;
      message = null;
    });
  }

  String get _phraseHintLabel {
    if (!bankShown) return 'Подсказка';
    if (!charHint) return 'Подсказка: этот иероглиф';
    return 'Подсказка использована';
  }

  Widget _phrase() {
    final t = _task;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Rule('Напишите по-китайски'),
              const SizedBox(height: 10),
              Text(
                t.sentence.ru,
                style: const TextStyle(fontSize: 22, height: 1.3),
              ),
              const SizedBox(height: 16),
              if (written.isNotEmpty || phraseDone) _writtenLine(t),
              if (!phraseDone) ...[
                if (bankShown) _bank(t),
                const SizedBox(height: 4),
                WritingBoard(
                  key: boardKey,
                  hanzi: st.chars[t.sentence.chars[pc]]!,
                  ghost: charHint,
                  guide: charHint,
                  onStroke: () => setState(() => message = null),
                  onMistake: (r) => setState(() {
                    message = r;
                    messageOk = false;
                    phraseMistakes++;
                    HapticFeedback.lightImpact();
                  }),
                  onComplete: _phraseCharDone,
                ),
                SizedBox(
                  height: 40,
                  child: Center(
                    child: Text(
                      message ?? 'Пишите иероглифы фразы по порядку, по одному',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: message == null ? Ik.soft : Ik.seal,
                        fontWeight: message == null
                            ? FontWeight.normal
                            : FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: charHint ? null : _phraseHint,
                        child: Text(
                          _phraseHintLabel,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: charHint ? _giveUpPhrase : null,
                        child: const Text('Показать ответ'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Знаков в фразе не показываем. Сначала подсказка открывает '
                  'набор иероглифов, повторная — текущий иероглиф.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: Ik.soft),
                ),
              ] else ...[
                const SizedBox(height: 14),
                _answerBreakdown(t),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _nextPhrase,
                  child: Text(
                    pi + 1 >= phrases.length ? 'Завершить' : 'Дальше',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _writtenLine(PhraseTask t) {
    final chars = phraseGaveUp ? t.sentence.chars : written;
    final ok = phraseDone && !phraseGaveUp;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: ok ? Ik.moss.withValues(alpha: 0.09) : Ik.card,
        border: Border.all(color: ok ? Ik.moss : Ik.line, width: 1.3),
      ),
      child: Wrap(
        spacing: 2,
        children: [
          for (final c in chars)
            Text(
              c,
              style: TextStyle(
                fontSize: 34,
                height: 1.25,
                color: ok ? Ik.moss : Ik.ink,
              ),
            ),
        ],
      ),
    );
  }

  /// Подсказка 1: возможные иероглифы (фразы и лишние), порядок перемешан.
  Widget _bank(PhraseTask t) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Ik.paperDeep.withValues(alpha: 0.5),
        border: Border.all(color: Ik.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Возможные иероглифы (есть лишние, порядок не тот)',
            style: TextStyle(fontSize: 12, color: Ik.soft),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final c in t.bank)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Ik.card,
                    border: Border.all(color: Ik.ink, width: 1),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        c,
                        style: const TextStyle(fontSize: 26, height: 1.15),
                      ),
                      Text(
                        st.chars[c]?.pinyin.first ?? '',
                        style: kPinyin.copyWith(fontSize: 10.5, color: Ik.soft),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _answerBreakdown(PhraseTask t) {
    final uniq = t.sentence.chars.toSet();
    return Container(
      padding: const EdgeInsets.all(12),
      color: Ik.card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            phraseGaveUp ? 'Ответ' : 'Верно',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: phraseGaveUp ? Ik.seal : Ik.moss,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t.sentence.zh,
            style: const TextStyle(fontSize: 22, height: 1.3),
          ),
          const SizedBox(height: 8),
          for (final c in uniq)
            if (st.chars[c] != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: c, style: const TextStyle(fontSize: 18)),
                      TextSpan(
                        text: '  ${st.chars[c]!.pinyinText}',
                        style: kPinyin.copyWith(color: Ik.seal, fontSize: 13),
                      ),
                      TextSpan(
                        text: '  ${st.charGloss(st.chars[c]!)}',
                        style: const TextStyle(fontSize: 13, color: Ik.soft),
                      ),
                    ],
                  ),
                ),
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
          const Text(
            'Занятие окончено',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            'Слов написано без подсказок: ${words.length} (иероглифов: ${chars.length}). '
            'Кругов: $totalRounds.'
            '${phrases.isEmpty ? '\nФраз только из ваших иероглифов («учу» и «знаю») не нашлось. Отметьте больше слов как «знаю» или «учу», тогда появятся фразы.' : '\nФраз написано без подсказок и ошибок: $phraseSolved из ${phrases.length}.'}\n'
            'Слова добавлены в список «знаю» — они будут встречаться во фразах как повторение.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15.5, height: 1.4),
          ),
          const SizedBox(height: 22),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: [
              for (final w in words.take(30))
                Text(w.hanzi, style: const TextStyle(fontSize: 27)),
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
