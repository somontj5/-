import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'state/app_controller.dart';
import 'theme.dart';
import 'ui/home_screen.dart';
import 'ui/match_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppController(prefs),
      child: const PartyQuestApp(),
    ),
  );
}

class PartyQuestApp extends StatelessWidget {
  const PartyQuestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '1234 Party Quest',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const _Root(),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final hasMatch = context
        .select<AppController, bool>((c) => c.match != null && !c.showHome);
    return hasMatch ? const MatchScreen() : const HomeScreen();
  }
}
