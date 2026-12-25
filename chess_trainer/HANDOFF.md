# HANDOFF — Chess Trap Trainer

Если работу оборвало: читать этот файл, затем `git log --oneline | head`, затем продолжать с первого незакрытого пункта.

## Где что
- Приложение: `chess_trainer/` (репозиторий `somontj5/-`, ветка `main`).
- Корень репозитория — ДРУГИЕ приложения (party_quest, hanzi_master). Песочница затёрла в рабочей копии корневые
  `lib/main.dart`, `pubspec.yaml`, `pubspec.lock`, `web/index.html` — НЕ коммитить их. Коммитить только `git add chess_trainer`.
- Без force-push. Ответы пользователю — по-русски.

## Задачи пользователя (в этом порядке делаю)
1. [x] ГОТОВО (доска в ListenableBuilder, значки двух последних ходов, test/badge_test.dart). Значки оценки ходов опаздывали. Причина: `BoardView` в bot_game_screen/friend_screen не слушает `LiveAnalysis`.
2. [x] ГОТОВО (убран 1 путь 5.g3 и все «для просмотра»; цифры партий — lib/data/archive.dart, tools/fix_archive.py). Боковые пути (`data/extras.dart` kVariations) и «для просмотра» (kViews): проверить по базе мастеров Lichess
       (`https://explorer.lichess.ovh/masters?play=e2e4,e7e5` — открыт без токена), чего нет — убрать; «для просмотра» убрать совсем.
3. [x] ГОТОВО (повтор хода, подсказка, «Решение», test/puzzle_test.dart). Задачи: было — один неверный ход сразу заканчивает задачу — дать повторить ход, подсказку, «показать решение».
4. [x] ГОТОВО (904/904, источник tools/explain/*.txt → python3 tools/explain.py → assets/explain.txt; why.dart удалён). Убрать «Зачем это учить»; вместо неё написанное вручную объяснение к КАЖДОМУ ходу.
5. [x] ГОТОВО И В РЕПО (coach.dart, analysis.dart, games.dart, review_screen.dart, analysis_tab.dart).
6. [x] ГОТОВО И В РЕПО (5 вкладок, progress_tab.dart, вкладки в карточке линии). flutter test: 28/28.
7. [x] ГОТОВО: ловушка Вюрцбургера сверена с Википедией, trapmeta пуст, версия 1.7.0+9, README.
       flutter test: 31/31; APK release собран (build/app/outputs/flutter-apk/app-release.apk, подпись debug-ключом);
       анализ проверен настоящим Stockfish на компьютере (не на телефоне); веб-превью собрано, экраны вкладок посмотрены.

## Что можно улучшить дальше (не просили, не делалось)
- Проверить на настоящем Android.
- В уже проигранной позиции грубый ход помечается только «Неточность» (win% уже у нуля, как у Lichess).
- Два старых замечания flutter analyze в test/net_analysis_test.dart (лишние импорты).
- Свой release-ключ вместо debug.
После КАЖДОГО пункта и подпункта: обновить этот файл, commit, push. Проверять `git show --stat HEAD`, что код попал в коммит.

## План пунктов 5–6
5: `logic/coach.dart` (текст «почему»), правки `classifyMove` (лучший ход не бывает плохим, оценка из той же MultiPV,
   упущенный мат), `ui/review_screen.dart` (точность, график, значки, объяснения), `logic/games.dart` (история партий).
6: нижние вкладки Учить(Дебюты|Ловушки) / Задачи / Играть(Бот|Друг) / Анализ / Прогресс; в карточке линии вкладки «Ход» | «О линии».

## Заметки
- `tools/masters.py` качает статистику мастеров в `tools/masters.json` (~930 позиций, ~15 мин, возобновляемо; лог /tmp/masters.log). Нужен User-Agent, иначе 403.

## Команды
- `cd chess_trainer && flutter analyze && flutter test`
- Пуш: сначала инструмент setup_github_environment, затем `git push origin main`.

## 1.8.0
Переделан экран партии (ui/game_layout.dart, ui/play_tab.dart, logic/clock.dart). Убраны пояснительные тексты.
Анализ против Stockfish 16 depth 16 (64 хода, Stockfish 11 на компьютере): все 5 грубых ошибок найдены, 3–5 ложных; до chess.com не дотягивает.

## 1.9.0
Запрос: анализ и боты ближе к chess.com, случайный цвет, ходы назад в партии, комментарии ИИ (ключ в приложении).
Сделано: Stockfish 16 NNUE (tool/build_engine.sh), 10 уровней бота, случайный цвет, нажатие на ход в ленте
(кнопки ‹ › были с 1.8.0), комментарии ИИ в разборе (logic/facts.dart, logic/gemini.dart, ui/ai_screen.dart).
flutter analyze чисто, тесты 43/43, APK release 59.6 МБ (подпись debug-ключом).
Не проверено: на настоящем телефоне; с настоящим ключом Gemini (только ключи-пустышки и заглушки);
силу ботов и близость анализа к chess.com не измеряли. Оценка «40 из 64 ходов» из 1.8.0 относится к Stockfish 11.

## 1.10.0
Stockfish 19 (сеть nn-1a298aa575a0, не в git: `tool/build_engine.sh net`), сборка dotprod для arm64; бот «Макс» — 3 с на ход, до 6 потоков.
Игра по интернету по 6-значному коду (lib/logic/online.dart, MQTT: emqx, hivemq); режим «Один Wi-Fi» остался.
Свой ключ подписи — вне репозитория (android/key.properties). APK выкладывается в GitHub Releases.
Не проверено на настоящем телефоне.

## 1.11.0
Комментарии во время партии (ui/coach_panel.dart, coach.dart liveText), без похвал; лаги длинной партии убраны
(Replay в analysis.dart, разобранные ходы не переразбираются); движок arm собран с PGO.
Прежний ключ подписи не сохранился, у 1.11.0 новый: поверх 1.10.0 не ставится.
Не проверено на настоящем телефоне и с настоящим ключом Gemini.
