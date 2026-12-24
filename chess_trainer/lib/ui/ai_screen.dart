import 'package:flutter/material.dart';

import '../logic/gemini.dart';
import 'theme.dart';

/// Ключ Gemini и выбор модели.
class AiScreen extends StatefulWidget {
  const AiScreen({super.key});

  @override
  State<AiScreen> createState() => _AiScreenState();
}

class _AiScreenState extends State<AiScreen> {
  final key = TextEditingController(text: AiSettings.key);
  String model = AiSettings.model;
  bool busy = false, hidden = true, ok = false;
  String? status;

  @override
  void dispose() {
    key.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await AiSettings.save(key.text, model);
    if (!mounted) return;
    key.text = AiSettings.key;
    if (!AiSettings.ready) {
      setState(() => status = null);
      return;
    }
    setState(() {
      busy = true;
      status = null;
    });
    final g = Gemini();
    try {
      await g.generate('Отвечай одним словом.', 'Скажи: готов');
      ok = true;
      status = 'Ключ работает';
    } on GeminiError catch (e) {
      ok = false;
      status = e.message;
    } finally {
      g.close();
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Комментарии ИИ')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: key,
            obscureText: hidden,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'API-ключ Gemini',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => hidden = !hidden),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                  value: 'gemini-3.5-flash-lite',
                  label: Text('3.5 Flash Lite')),
              ButtonSegment(
                  value: 'gemini-3.1-flash-lite',
                  label: Text('3.1 Flash Lite')),
            ],
            selected: {model},
            onSelectionChanged: (s) => setState(() => model = s.first),
          ),
          const SizedBox(height: 16),
          ChunkyButton(
            icon: Icons.check,
            label: busy ? 'Проверяю…' : 'Сохранить и проверить',
            onPressed: busy ? null : _save,
          ),
          if (status != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: SelectableText(status!,
                  style: TextStyle(color: ok ? C.green : C.red)),
            ),
        ],
      ),
    );
  }
}
