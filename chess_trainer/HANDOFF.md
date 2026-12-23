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
5. [ ] (сделано: coach.dart, classifyMove, тест coach_test; осталось: review_screen, games.dart) Анализ партии умнее: лучший ход не может быть «неточностью», одинаковая глубина, объяснения «почему плохо»,
       полный разбор партии (точность, график, ходы со значками).
6. [ ] Навигация: всё по вкладкам (Учить / Задачи / Играть / Анализ / Прогресс).
7. [ ] flutter analyze + test, APK, превью.
После КАЖДОГО пункта: обновить этот файл, commit, push.

## План пунктов 5–6
5: `logic/coach.dart` (текст «почему»), правки `classifyMove` (лучший ход не бывает плохим, оценка из той же MultiPV,
   упущенный мат), `ui/review_screen.dart` (точность, график, значки, объяснения), `logic/games.dart` (история партий).
6: нижние вкладки Учить(Дебюты|Ловушки) / Задачи / Играть(Бот|Друг) / Анализ / Прогресс; в карточке линии вкладки «Ход» | «О линии».

## Заметки
- `tools/masters.py` качает статистику мастеров в `tools/masters.json` (~930 позиций, ~15 мин, возобновляемо; лог /tmp/masters.log). Нужен User-Agent, иначе 403.

## Команды
- `cd chess_trainer && flutter analyze && flutter test`
- Пуш: сначала инструмент setup_github_environment, затем `git push origin main`.
