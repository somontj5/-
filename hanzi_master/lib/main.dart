import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'detail.dart';
import 'session.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const HanziApp());
}

class HanziApp extends StatelessWidget {
  const HanziApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HanZi Master',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const Loader(),
    );
  }
}

class Loader extends StatefulWidget {
  const Loader({super.key});

  @override
  State<Loader> createState() => _LoaderState();
}

class _LoaderState extends State<Loader> {
  late final Future<AppState> _f = AppState.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppState>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            body: Center(child: Text('Ошибка загрузки: ${snap.error}')),
          );
        }
        if (!snap.hasData) {
          return const Scaffold(
            body: Center(child: Seal(text: '字', size: 84)),
          );
        }
        return SelectPage(state: snap.data!);
      },
    );
  }
}

enum Filter { all, fresh, learning, known }

class SelectPage extends StatefulWidget {
  const SelectPage({super.key, required this.state});
  final AppState state;

  @override
  State<SelectPage> createState() => _SelectPageState();
}

class _SelectPageState extends State<SelectPage> {
  final _ctrl = TextEditingController();
  int _level = 0;
  Filter _filter = Filter.all;
  String _q = '';
  List<Word> _shown = [];

  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    _refilter();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _refilter() {
    final q = Word.normalizeRu(_q.trim());
    final qNoSpace = q.replaceAll(' ', '');
    _shown = s.words.where((w) {
      if (_level != 0 && w.level != _level) return false;
      final sel = s.selected.contains(w.id);
      final kn = s.known.contains(w.id);
      switch (_filter) {
        case Filter.all:
          break;
        case Filter.fresh:
          if (sel || kn) return false;
        case Filter.learning:
          if (!sel) return false;
        case Filter.known:
          if (!kn) return false;
      }
      if (q.isEmpty) return true;
      return w.search.contains(q) || w.search.contains(qNoSpace);
    }).toList();
    if (q.isNotEmpty) {
      int rank(Word w) {
        if (w.hanzi == q) return 0;
        if (w.ru.any((r) => Word.normalizeRu(r).startsWith(q))) return 1;
        return 2;
      }

      _shown.sort((a, b) => rank(a).compareTo(rank(b)));
    }
  }

  void _after(VoidCallback f) {
    f();
    setState(_refilter);
  }

  Future<void> _confirmKnownAll() async {
    final n = _shown.where((w) => !s.known.contains(w.id)).length;
    if (n == 0) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Отметить как «знаю»?'),
        content: Text(
          'Слов в текущем списке: $n. Они не будут предлагаться для письма, '
          'но станут материалом для повторения во фразах.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Отметить'),
          ),
        ],
      ),
    );
    if (ok == true) _after(() => s.markKnown(_shown));
  }

  void _start() {
    final list = s.practiceChars();
    if (list.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SessionPage(state: s, chars: list),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final nChars = s.practiceChars().length;
        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                _header(),
                _search(),
                _levels(),
                _filters(),
                const Divider(height: 1),
                Expanded(
                  child: _shown.isEmpty
                      ? const Center(
                          child: Text(
                            'Ничего не найдено',
                            style: TextStyle(color: Ik.soft),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _shown.length,
                          separatorBuilder: (_, __) => const Divider(
                            height: 1,
                            indent: 16,
                            endIndent: 16,
                          ),
                          itemBuilder: (context, i) => _row(_shown[i]),
                        ),
                ),
                _bottom(nChars),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Row(
        children: [
          const Seal(text: '汉', size: 40),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Иероглифы HSK',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),
                Text(
                  'выберите слова и учите письмом',
                  style: TextStyle(fontSize: 12.5, color: Ik.soft),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              switch (v) {
                case 'sel':
                  _after(() => s.selectAll(_shown));
                case 'known':
                  _confirmKnownAll();
                case 'none':
                  _after(s.clearSelection);
                case 'reset':
                  _after(s.resetKnown);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'sel',
                child: Text('Учить все найденные (${_shown.length})'),
              ),
              const PopupMenuItem(
                value: 'known',
                child: Text('Все найденные — «знаю»'),
              ),
              const PopupMenuItem(
                value: 'none',
                child: Text('Снять выбор «учить»'),
              ),
              const PopupMenuItem(
                value: 'reset',
                child: Text('Очистить список «знаю»'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _search() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: TextField(
        controller: _ctrl,
        onChanged: (v) => setState(() {
          _q = v;
          _refilter();
        }),
        style: const TextStyle(fontSize: 16),
        decoration: InputDecoration(
          hintText: 'Поиск: по-русски, пиньинь или иероглиф',
          hintStyle: const TextStyle(color: Ik.soft, fontSize: 14.5),
          prefixIcon: const Icon(Icons.search, color: Ik.soft, size: 20),
          suffixIcon: _q.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 18, color: Ik.soft),
                  onPressed: () => setState(() {
                    _ctrl.clear();
                    _q = '';
                    _refilter();
                  }),
                ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          enabledBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: Ik.ink, width: 1),
          ),
          focusedBorder: const UnderlineInputBorder(
            borderSide: BorderSide(color: Ik.seal, width: 1.6),
          ),
        ),
      ),
    );
  }

  Widget _levels() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        children: [
          for (var l = 0; l <= 6; l++)
            InkWell(
              onTap: () => setState(() {
                _level = l;
                _refilter();
              }),
              child: Container(
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: _level == l ? Ik.seal : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                child: Text(
                  l == 0 ? 'Все' : 'HSK $l',
                  style: TextStyle(
                    fontWeight: _level == l
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: _level == l ? Ik.seal : Ik.soft,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filters() {
    const names = {
      Filter.all: 'Все',
      Filter.fresh: 'Новые',
      Filter.learning: 'Учу',
      Filter.known: 'Знаю',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
      child: Row(
        children: [
          for (final f in Filter.values)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: GestureDetector(
                onTap: () => setState(() {
                  _filter = f;
                  _refilter();
                }),
                child: Text(
                  names[f]!,
                  style: TextStyle(
                    fontSize: 14,
                    decoration: _filter == f ? TextDecoration.underline : null,
                    decorationColor: Ik.seal,
                    decorationThickness: 2,
                    fontWeight: _filter == f
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: _filter == f ? Ik.ink : Ik.soft,
                  ),
                ),
              ),
            ),
          const Spacer(),
          Text(
            '${_shown.length}',
            style: const TextStyle(color: Ik.soft, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _row(Word w) {
    final sel = s.selected.contains(w.id);
    final kn = s.known.contains(w.id);
    return Container(
      color: sel ? Ik.seal.withValues(alpha: 0.07) : Colors.transparent,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _after(() => s.toggle(w)),
              onLongPress: () => showWordSheet(context, s, w),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        w.hanzi,
                        style: TextStyle(
                          fontSize: w.hanzi.length > 3 ? 22 : 30,
                          height: 1.1,
                          color: kn ? Ik.soft : Ik.ink,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: w.pinyin,
                                  style: kPinyin.copyWith(
                                    color: Ik.seal,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                TextSpan(
                                  text: '   HSK ${w.level}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Ik.soft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            w.gloss,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          InkWell(
            onTap: () => showWordSheet(context, s, w),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              child: Icon(Icons.info_outline, size: 22, color: Ik.soft),
            ),
          ),
          _mark(
            label: 'учу',
            on: sel,
            color: Ik.seal,
            onTap: () => _after(() => s.toggle(w)),
          ),
          _mark(
            label: 'знаю',
            on: kn,
            color: Ik.moss,
            onTap: () => _after(() => s.toggleKnown(w)),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _mark({
    required String label,
    required bool on,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: on ? color : Colors.transparent,
                border: Border.all(color: on ? color : Ik.soft, width: 1.4),
                borderRadius: BorderRadius.circular(2),
              ),
              child: on
                  ? const Icon(Icons.check, size: 18, color: Color(0xFFFFF1DC))
                  : null,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 10.5, color: on ? color : Ik.soft),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottom(int nChars) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Ik.card,
        border: Border(top: BorderSide(color: Ik.ink, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Учу слов: ${s.selected.length}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'иероглифов: $nChars  ·  знаю слов: ${s.known.length}',
                  style: const TextStyle(color: Ik.soft, fontSize: 12.5),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: nChars == 0 ? null : _start,
            child: const Text('Начать'),
          ),
        ],
      ),
    );
  }
}
