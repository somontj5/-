import 'dart:async';

import 'package:flutter/material.dart';

import '../data/explain.dart';
import '../data/lines.dart';
import '../logic/analysis.dart';
import '../logic/facts.dart';
import '../logic/gemini.dart';
import 'ai_screen.dart';
import 'analysis_panel.dart';
import 'board.dart';
import 'mark_style.dart';
import 'theme.dart';

/// Полный разбор партии: точность, график, значки и объяснение каждого хода.
class ReviewScreen extends StatefulWidget {
  final List<String> sans;
  final bool white; // с чьей стороны смотреть
  final String title;
  const ReviewScreen(
      {super.key,
      required this.sans,
      this.white = true,
      this.title = 'Разбор партии'});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  // Свой процесс движка, чтобы не мешать анализу идущей партии.
  final LiveAnalysis a = LiveAnalysis(engineId: 3, ms: 1500);
  late final List<String> sans = List.of(widget.sans);
  int at = 0; // сколько полуходов показано
  bool showBest = false;
  bool finished = false;

  final Gemini gemini = Gemini();
  final Map<String, String> ai = {}; // ход и класс → комментарий
  final Map<String, String> aiError = {};
  final Set<String> aiBusy = {};
  Timer? _aiTimer;
  String? _aiWanted;

  @override
  void initState() {
    super.initState();
    a.addListener(_wantAi);
    _run();
  }

  String _aiKey(MoveReview r) => '${r.ply}-${r.mark.name}';

  /// Комментарий к открытому ходу. С задержкой, чтобы не тратить запросы,
  /// пока ходы быстро листают.
  void _wantAi() {
    final r = at == 0 ? null : a.reviews[at - 1];
    final k = r == null ? null : _aiKey(r);
    if (k == _aiWanted) return;
    _aiWanted = k;
    _aiTimer?.cancel();
    if (r == null || !AiSettings.ready) return;
    _aiTimer = Timer(const Duration(milliseconds: 800), () => _ask(r));
  }

  Future<void> _ask(MoveReview r) async {
    final k = _aiKey(r);
    if (ai.containsKey(k) || aiBusy.contains(k) || !mounted) return;
    setState(() {
      aiBusy.add(k);
      aiError.remove(k);
    });
    try {
      final fens = fensFromSans(sans);
      final before = await a.az.eval(fens[r.ply], ms: a.ms);
      final after = await a.az.eval(fens[r.ply + 1], ms: a.ms);
      if (before == null || after == null || !mounted) return;
      // Угрозы: что будет, если одной из сторон пропустить ход.
      final p0 = passFen(fens[r.ply]), p1 = passFen(fens[r.ply + 1]);
      final passBefore = p0 == null ? null : await a.az.eval(p0, ms: 900);
      final passAfter = p1 == null ? null : await a.az.eval(p1, ms: 900);
      if (!mounted) return;
      final text = await aiComment(
          gemini,
          buildFacts(
              sans: sans,
              review: r,
              before: before,
              after: after,
              passBefore: passBefore,
              passAfter: passAfter));
      ai[k] = text;
    } on GeminiError catch (e) {
      aiError[k] = e.message;
    } catch (_) {
      aiError[k] = 'Не получилось составить комментарий';
    } finally {
      aiBusy.remove(k);
      if (mounted) setState(() {});
    }
  }

  Future<void> _setup() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AiScreen()));
    if (!mounted) return;
    setState(() {
      aiError.clear();
      _aiWanted = null;
    });
    _wantAi();
  }

  Future<void> _run() async {
    if (finished) setState(() => finished = false);
    if (a.on) {
      await a.update(sans);
    } else {
      await a.setOn(true, sans);
    }
    if (mounted) setState(() => finished = true);
  }

  @override
  void dispose() {
    _aiTimer?.cancel();
    gemini.close();
    a.removeListener(_wantAi);
    a.shutdown();
    a.dispose();
    super.dispose();
  }

  void _go(int i) {
    setState(() {
      at = i.clamp(0, sans.length);
      showBest = false;
    });
    _wantAi();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), actions: [
        IconButton(
          tooltip: 'Комментарии ИИ',
          icon: const Icon(Icons.auto_awesome),
          onPressed: _setup,
        ),
      ]),
      body: ListenableBuilder(
        listenable: a,
        builder: (context, _) {
          final r = at == 0 ? null : a.reviews[at - 1];
          // «Лучший ход» показываем на позиции до сделанного хода.
          final best = showBest && r?.bestUci != null;
          final shown = best ? at - 1 : at;
          final eval = a.evals[shown];
          final n = sans.length;
          return GameBody(children: [
            if (a.unavailable)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: MessagePanel(
                    text: 'Анализ недоступен на этом устройстве',
                    color: C.red),
              )
            else if (a.reviews.length < n) ...[
              LinearProgressIndicator(
                  value: a.starting ? null : a.reviews.length / n),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(
                    child: Text('Разобрано ходов: ${a.reviews.length} из $n',
                        style: const TextStyle(color: C.sub, fontSize: 12.5)),
                  ),
                  if (finished)
                    TextButton(
                        onPressed: _run, child: const Text('Продолжить разбор')),
                ]),
              ),
            ],
            EvalBar(whiteShare: eval == null ? 0.5 : winPct(eval) / 100),
            const SizedBox(height: 6),
            BoardView(
              game: gameAt(sans, shown),
              flipped: !widget.white,
              lastMove: lastMoveAt(sans, shown),
              arrow: best
                  ? [r!.bestUci!.substring(0, 2), r.bestUci!.substring(2, 4)]
                  : null,
              badges: best ? const {} : a.badgesAt(at, lastMoveAt(sans, at)),
              onTap: (_) {},
            ),
            const SizedBox(height: 8),
            HistoryBar(
                total: n,
                viewPly: at == n ? null : at,
                onView: (v) => _go(v ?? n)),
            const SizedBox(height: 8),
            _moveCard(r),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _side(true)),
              const SizedBox(width: 8),
              Expanded(child: _side(false)),
            ]),
            const SizedBox(height: 10),
            EvalGraph(
                evals: a.evals,
                marks: {
                  for (final m in a.reviews.values)
                    if (isBad(m.mark)) m.ply + 1: m.mark
                },
                length: n,
                at: at,
                onTap: _go),
            const SizedBox(height: 10),
            Wrap(spacing: 4, runSpacing: 2, children: [
              for (var i = 0; i < n; i++) _chip(i),
            ]),
          ]);
        },
      ),
    );
  }

  Widget _chip(int i) {
    final m = a.reviews[i]?.mark;
    final bad = m != null && isBad(m);
    return ChoiceChip(
      label: Text(
          '${plyLabel(i, sans[i])}${m == null ? '' : markSign(m)}',
          style: TextStyle(color: bad && at != i + 1 ? markColor(m) : null)),
      selected: at == i + 1,
      onSelected: (_) => _go(i + 1),
    );
  }

  Widget _moveCard(MoveReview? r) {
    final known = at == 0 ? null : Explain.of(sans, at - 1);
    final why = r?.why ?? known;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration:
          BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (at == 0)
          const Text('Начальная позиция',
              style: TextStyle(fontWeight: FontWeight.w800))
        else ...[
          Row(children: [
            if (r != null) ...[
              MarkBadge(mark: r.mark, size: 22),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                  r == null
                      ? plyLabel(at - 1, sans[at - 1])
                      : '${markWord(r.mark)}: ${r.label}',
                  style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: r == null ? C.text : markColor(r.mark))),
            ),
          ]),
          if (r != null && ai[_aiKey(r)] != null) ...[
            const SizedBox(height: 6),
            Text(ai[_aiKey(r)]!,
                style: const TextStyle(fontSize: 14.5, height: 1.4)),
          ] else if (why != null && why.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(why, style: const TextStyle(fontSize: 14.5, height: 1.35)),
          ] else if (!a.unavailable) ...[
            const SizedBox(height: 4),
            const Text('Оцениваю ход…', style: TextStyle(color: C.sub)),
          ],
          if (r != null) ..._aiStatus(r),
          if (r != null && r.bestUci != null && r.bestSan != null &&
              normSan(r.bestSan!) != normSan(r.san)) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: Icon(showBest ? Icons.undo : Icons.lightbulb_outline, size: 18),
              label: Text(showBest
                  ? 'Вернуться к сделанному ходу'
                  : 'Показать лучший ход: ${r.bestSan}'),
              onPressed: () => setState(() => showBest = !showBest),
            ),
          ],
        ],
      ]),
    );
  }

  List<Widget> _aiStatus(MoveReview r) {
    final k = _aiKey(r);
    if (ai.containsKey(k)) return const [];
    if (!AiSettings.ready) {
      return [
        TextButton.icon(
          onPressed: _setup,
          icon: const Icon(Icons.auto_awesome, size: 18),
          label: const Text('Комментарии ИИ'),
        ),
      ];
    }
    if (aiBusy.contains(k)) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(minHeight: 2),
        ),
      ];
    }
    return [
      if (aiError[k] != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(aiError[k]!,
              style: const TextStyle(color: C.red, fontSize: 12.5)),
        ),
      TextButton.icon(
        onPressed: () => _ask(r),
        icon: const Icon(Icons.auto_awesome, size: 18),
        label: Text(aiError[k] == null ? 'Объяснить ход' : 'Повторить'),
      ),
    ];
  }

  Widget _side(bool white) {
    final acc = a.accuracy(white);
    int count(Mark m) => a.reviews.values
        .where((r) => r.ply.isEven == white && r.mark == m)
        .length;
    const rows = [
      (Mark.brilliant, 'блестящих'),
      (Mark.great, 'отличных'),
      (Mark.best, 'лучших'),
      (Mark.excellent, 'очень хороших'),
      (Mark.good, 'хороших'),
      (Mark.book, 'по теории'),
      (Mark.inaccuracy, 'неточностей'),
      (Mark.mistake, 'ошибок'),
      (Mark.miss, 'упущено'),
      (Mark.blunder, 'зевков'),
    ];
    return Container(
      padding: const EdgeInsets.all(10),
      decoration:
          BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(white ? 'Белые' : 'Чёрные',
            style: const TextStyle(color: C.sub, fontSize: 12.5)),
        Text(acc == null ? '—' : '${acc.round()}%',
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
        const Text('точность', style: TextStyle(color: C.sub, fontSize: 11.5)),
        const SizedBox(height: 4),
        for (final (m, word) in rows)
          if (count(m) > 0)
            Text('$word: ${count(m)}',
                style: TextStyle(
                    color: markColor(m),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// График шансов белых по ходу партии; касание переносит к этому ходу.
class EvalGraph extends StatelessWidget {
  final Map<int, int> evals; // номер позиции → оценка за белых
  final Map<int, Mark> marks; // номер позиции → ошибка, сделанная к ней
  final int length; // полуходов в партии
  final int at;
  final void Function(int) onTap;
  const EvalGraph(
      {super.key,
      required this.evals,
      required this.marks,
      required this.length,
      required this.at,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          if (length > 0) {
            onTap((d.localPosition.dx / box.maxWidth * length).round());
          }
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CustomPaint(
            size: Size(box.maxWidth, 80),
            painter: _GraphPainter(Map.of(evals), marks, length, at),
          ),
        ),
      );
    });
  }
}

class _GraphPainter extends CustomPainter {
  final Map<int, int> evals;
  final Map<int, Mark> marks;
  final int length, at;
  _GraphPainter(this.evals, this.marks, this.length, this.at);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF3A3835));
    if (length == 0) return;
    double x(int i) => size.width * i / length;
    double y(int cp) => size.height * (1 - winPct(cp) / 100);
    final keys = evals.keys.toList()..sort();
    if (keys.isNotEmpty) {
      final path = Path()..moveTo(x(keys.first), size.height);
      for (final k in keys) {
        path.lineTo(x(k), y(evals[k]!));
      }
      path
        ..lineTo(x(keys.last), size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFFE8E6E1));
    }
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2),
        Paint()..color = const Color(0x88888888));
    canvas.drawLine(Offset(x(at), 0), Offset(x(at), size.height),
        Paint()
          ..color = C.green
          ..strokeWidth = 2);
    for (final e in marks.entries) {
      final cp = evals[e.key];
      if (cp == null) continue;
      canvas.drawCircle(
          Offset(x(e.key), y(cp).clamp(4.0, size.height - 4)),
          3.5,
          Paint()..color = markColor(e.value));
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter o) => true;
}
