import 'dart:async';

import 'package:chess/chess.dart' as ch;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../logic/analysis.dart';
import '../logic/coach.dart';
import '../logic/engine.dart' show moveFromSan;
import '../logic/facts.dart';
import '../logic/gemini.dart';
import 'ai_screen.dart';
import 'mark_style.dart';
import 'theme.dart';

/// Комментарии во время партии: оценка и реплики о двух последних ходах.
/// Текст по фактам движка есть всегда; с ключом Gemini его заменяет ИИ.
class CoachPanel extends StatefulWidget {
  final LiveAnalysis analysis;
  final List<String> sans;
  final int ply; // сколько полуходов сейчас на доске
  final String Function(bool white) who;

  /// За эту сторону играет человек: ещё не сделанный лучший ход ей не называем.
  final bool Function(bool white) human;
  const CoachPanel({
    super.key,
    required this.analysis,
    required this.sans,
    required this.ply,
    required this.who,
    required this.human,
  });

  @override
  State<CoachPanel> createState() => _CoachPanelState();
}

class _CoachPanelState extends State<CoachPanel> {
  Gemini? _gemini;
  final Map<String, String> _ai = {};
  final Set<String> _asked = {};
  final Map<String, String> _local = {}; // тексты по фактам движка
  Timer? _timer;
  String? _wanted;
  String? _aiError;

  String _key(MoveReview r) =>
      '${widget.sans.take(r.ply + 1).join(' ')}|${r.mark.name}';

  MoveReview? _review(int ply) =>
      ply >= 0 && ply < widget.sans.length ? widget.analysis.reviews[ply] : null;

  @override
  void initState() {
    super.initState();
    _wantAi();
  }

  @override
  void didUpdateWidget(CoachPanel old) {
    super.didUpdateWidget(old);
    _wantAi();
  }

  /// Ответ на ход [ply] уже сделан или это ход бота — его можно называть.
  bool _mayReveal(int ply) =>
      ply + 1 < widget.sans.length || !widget.human((ply + 1).isEven);

  /// ИИ спрашиваем о двух ходах на экране и не чаще, чем ходы листают.
  void _wantAi() {
    final list = [
      for (final p in [widget.ply - 2, widget.ply - 1])
        if (_review(p) case final r?) r
    ];
    final k = list.map(_key).join();
    if (k == _wanted) return;
    _wanted = k;
    _timer?.cancel();
    if (!AiSettings.ready || list.isEmpty) return;
    _timer = Timer(const Duration(milliseconds: 500), () {
      for (final r in list) {
        if (!_asked.contains(_key(r))) _ask(r, _key(r));
      }
    });
  }

  Future<void> _ask(MoveReview r, String k) async {
    final sans = widget.sans.take(r.ply + 1).toList();
    final fens = fensFromSans(sans);
    final before = widget.analysis.az.cache[fens[r.ply]];
    final after = widget.analysis.az.cache[fens[r.ply + 1]];
    if (before == null || after == null) return;
    _asked.add(k);
    try {
      final text = await aiComment(
        _gemini ??= Gemini(),
        buildFacts(sans: sans, review: r, before: before, after: after),
        extra: '\nЭто реплика во время партии: не больше 2 предложений.'
            '${_mayReveal(r.ply) ? '' : ' Не называй, каким ходом сейчас лучше ответить.'}',
      );
      _ai[k] = text;
      _aiError = null;
    } on GeminiError catch (e) {
      _aiError = e.message;
    } catch (_) {
      _aiError = 'ИИ не ответил';
    }
    if (mounted) setState(() {});
  }

  Future<void> _setup() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const AiScreen()));
    if (!mounted) return;
    setState(() {
      _asked.removeWhere((k) => !_ai.containsKey(k));
      _wanted = null;
      _aiError = null;
    });
    _wantAi();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _gemini?.close();
    super.dispose();
  }

  String _text(int ply) {
    final r = _review(ply);
    if (r == null) return 'Смотрю на ход…';
    final ai = _ai[_key(r)];
    if (ai != null) return ai;
    final reveal = _mayReveal(ply);
    final k = '${_key(r)}|$reveal';
    final done = _local[k];
    if (done != null) return done;
    final fens = fensFromSans(widget.sans.take(ply + 1).toList());
    final after = widget.analysis.az.cache[fens[ply + 1]];
    final pos = ch.Chess.fromFEN(fens[ply]);
    final move = moveFromSan(pos, widget.sans[ply]);
    if (after == null || move == null) return r.why;
    return _local[k] =
        liveText(
        pos: pos, move: move, review: r, after: after, showReply: reveal);
  }

  Widget _bubble(int ply, {required bool current}) {
    final r = _review(ply);
    final head = '${widget.who(ply.isEven)} ${widget.sans[ply]}'
        '${r != null && isBad(r.mark) ? ' · ${markWord(r.mark).toLowerCase()}' : ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 7),
      decoration: BoxDecoration(
        color: current ? Colors.white : const Color(0xFFD9D7D3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (r != null) ...[
                MarkBadge(mark: r.mark, size: 15),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(head,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: r != null && isBad(r.mark)
                            ? const Color(0xFFB3261E)
                            : const Color(0xFF5C5955))),
              ),
            ],
          ),
          Text(_text(ply),
              style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.25,
                  color: Color(0xFF262421),
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _evalBar() {
    final a = widget.analysis;
    final cp = a.evals[widget.ply] ?? a.whiteCp ?? 0;
    final share = winPct(cp) / 100;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 17,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF4B4846)),
            AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 300),
              alignment: Alignment.centerLeft,
              widthFactor: share,
              child: const ColoredBox(color: Color(0xFFF1F1F1)),
            ),
            Align(
              alignment:
                  share >= 0.2 ? Alignment.centerLeft : Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(evalText(cp),
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: share >= 0.2
                            ? const Color(0xFF262421)
                            : Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = widget.ply - 1;
    final off = widget.analysis.unavailable;
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _evalBar()),
            // Ключ Gemini можно вставить, не выходя из партии.
            SizedBox(
              width: 34,
              height: 24,
              child: IconButton(
                tooltip: 'Подключить ИИ',
                padding: EdgeInsets.zero,
                iconSize: 19,
                color: AiSettings.ready ? C.green : C.gold,
                icon: const Icon(Icons.auto_awesome),
                onPressed: _setup,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SvgPicture.asset('assets/coach.svg', width: 46, height: 46),
              const SizedBox(width: 6),
              Expanded(
                // Свежая реплика внизу и видна всегда; прошлую можно прокрутить.
                child: SingleChildScrollView(
                  key: ValueKey(widget.ply),
                  reverse: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (off)
                        const Text('Движок не запустился — комментариев не будет.',
                            style: TextStyle(color: C.sub))
                      else if (last < 0)
                        const Text('Жду первый ход.',
                            style: TextStyle(color: C.sub))
                      else ...[
                        if (last >= 1) _bubble(last - 1, current: false),
                        _bubble(last, current: true),
                        if (_aiError != null)
                          Text(_aiError!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontSize: 11, color: C.sub)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
