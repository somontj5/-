import 'package:flutter/material.dart';

import 'data.dart';
import 'theme.dart';

/// Подробности слова: полный перевод, состав по иероглифам и примеры.
/// [hideHanzi] — режим проверки: иероглифы не показываем, чтобы не подсказать.
Future<void> showWordSheet(
  BuildContext context,
  AppState st,
  Word w, {
  bool hideHanzi = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Ik.paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
    ),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) =>
          _WordSheet(st: st, w: w, hideHanzi: hideHanzi, controller: scroll),
    ),
  );
}

class _WordSheet extends StatefulWidget {
  const _WordSheet({
    required this.st,
    required this.w,
    required this.hideHanzi,
    required this.controller,
  });

  final AppState st;
  final Word w;
  final bool hideHanzi;
  final ScrollController controller;

  @override
  State<_WordSheet> createState() => _WordSheetState();
}

class _WordSheetState extends State<_WordSheet> {
  static const _step = 6;
  int _shown = _step;
  late final List<Sentence> _examples = widget.hideHanzi
      ? const []
      : widget.st.examplesFor(widget.w.hanzi);

  Widget _example(Sentence s) {
    final w = widget.w.hanzi;
    final spans = <TextSpan>[];
    var rest = s.zh;
    while (true) {
      final i = rest.indexOf(w);
      if (i < 0) {
        spans.add(TextSpan(text: rest));
        break;
      }
      if (i > 0) spans.add(TextSpan(text: rest.substring(0, i)));
      spans.add(
        TextSpan(
          text: w,
          style: const TextStyle(color: Ik.seal, fontWeight: FontWeight.bold),
        ),
      );
      rest = rest.substring(i + w.length);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 21, height: 1.3),
              children: spans,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            s.ru,
            style: const TextStyle(fontSize: 14.5, color: Ik.soft, height: 1.3),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.w;
    final st = widget.st;
    final hide = widget.hideHanzi;
    return ListView(
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Ik.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: hide
                  ? const Seal(text: '?', size: 56, filled: false)
                  : Text(
                      w.hanzi,
                      style: const TextStyle(fontSize: 46, height: 1.1),
                    ),
            ),
            Text(
              'HSK ${w.level}',
              style: const TextStyle(color: Ik.soft, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          w.pinyin,
          style: kPinyin.copyWith(
            fontSize: 22,
            color: Ik.seal,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        const Rule('Значение'),
        const SizedBox(height: 8),
        SelectableText(
          w.hasRu ? w.ru.join('; ') : w.en.join('; '),
          style: const TextStyle(fontSize: 18, height: 1.35),
        ),
        if (w.hasRu && w.en.isNotEmpty) ...[
          const SizedBox(height: 8),
          SelectableText(
            w.en.join('; '),
            style: const TextStyle(fontSize: 14, color: Ik.soft, height: 1.35),
          ),
        ],
        if (!hide) ...[
          const SizedBox(height: 18),
          const Rule('Состав'),
          const SizedBox(height: 8),
          for (final r in w.hanzi.runes)
            if (st.chars[String.fromCharCode(r)] != null)
              _charRow(st.chars[String.fromCharCode(r)]!),
          const SizedBox(height: 10),
          Rule('Примеры употребления (${_examples.length})'),
          const SizedBox(height: 10),
          if (_examples.isEmpty)
            const Text(
              'Для этого слова примеров во фразах не нашлось.',
              style: TextStyle(color: Ik.soft),
            )
          else ...[
            for (final s in _examples.take(_shown)) _example(s),
            if (_shown < _examples.length)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: () => setState(() => _shown += _step),
                  child: Text('Показать ещё (${_examples.length - _shown})'),
                ),
              ),
          ],
        ] else ...[
          const SizedBox(height: 18),
          const Text(
            'Идёт проверка: иероглифы и примеры скрыты, чтобы не подсказать. '
            'Они откроются, когда вы допишете слово.',
            style: TextStyle(color: Ik.soft, height: 1.35),
          ),
        ],
      ],
    );
  }

  Widget _charRow(Hanzi h) {
    final meaning = h.ru.isNotEmpty ? h.ru.join('; ') : h.en;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 50,
            child: Text(
              h.ch,
              style: const TextStyle(fontSize: 34, height: 1.1),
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
                  meaning,
                  style: const TextStyle(fontSize: 14.5, height: 1.3),
                ),
                Text(
                  'ключ ${h.radical} · ${h.strokeCount} черт'
                  '${h.components.length > 1 ? ' · состав: ${h.components.join(' + ')}' : ''}',
                  style: const TextStyle(fontSize: 12, color: Ik.soft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
