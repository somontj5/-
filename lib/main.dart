import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sfx.dart';
import 'state/app_controller.dart';
import 'theme.dart';
import 'ui/home_screen.dart';
import 'ui/match_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final prefs = await SharedPreferences.getInstance();
  await Sfx.init(prefs);
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppController(prefs),
      child: const PartyApp(),
    ),
  );
}

class PartyApp extends StatelessWidget {
  const PartyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: '1234 Стикмен Пати',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const _Root(),
      );
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final playing = context
        .select<AppController, bool>((c) => c.match != null && !c.showHome);
    return playing ? const MatchScreen() : const HomeScreen();
  }
}
