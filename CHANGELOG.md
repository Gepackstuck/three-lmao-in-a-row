# Changelog

Все заметные изменения проекта документируются в этом файле.

Формат основан на [Keep a Changelog](https://keepachangelog.com/ru/1.1.0/), версионирование — по [SemVer](https://semver.org/lang/ru/).

## [Unreleased]

## [0.10.0] - 2026-12-14

### Changed
- Визуальный редизайн v2 в сторону тёмного Balatro-подобного стиля:
  - Шрифт HUD и всех экранов переведён с пиксельного `pixel_font` на гладкий чёткий `horror_font` из 3D-версии «Помойки Survivors» (WTFPL, кириллица, антиалиасинг); неиспользуемый `pixel_font` удалён из проекта.
  - `acid_sky.gdshader`: тёмный космический водоворот (чернильно-синий, пурпурно-малиновые и синие ленты, звёзды, тёмный центр).
  - `acid_post.gdshader`: мягче аберрация/скан-линии/зерно, тёмная виньетка, лёгкая цветокоррекция (насыщенность/контраст), CRT-бочка.
  - `ink_toon_piece.gdshader`: плавный глянцевый тун-шейдинг с бликом, rim-подсветкой и глянцевой кромкой вместо дизеринга; более глубокие цвета, блики в глазах, мягкая тень-блоб под фишками.
  - Доска: тёмная обсидиановая плита (unshaded), фиолетовая светящаяся подложка в швах, тёмно-синие тайлы, тонкие золотые рельсы, рубиновые углы, голубое кольцо выделения.
  - HUD и `UiStyle`: тёмные стеклянные панели с тонкими рамками и мягкой тенью, золотая основная кнопка, тёмные вторичные кнопки с золотым hover, приглушённые лавандовые подписи, золотые акценты; обновлены индикатор гравитации, RunPanel (крупные очки), панели осколков/реликвий, все модальные экраны (обучение, награда, смерть, журнал, лавка, событие).
- `docs/art_direction.md` дополнен разделом «Обновление v2»; скриншоты обновлены на `acid_style_v2.png`, `reward_screen_v2.png`, `tutorial_v2.png`.
- Версия проекта и экспортных пресетов — `0.10.0`; standalone-приложения пересобраны.

## [0.9.0] - 2026-12-14

### Added
- Отдельное приложение и полноэкранный запуск:
  - `export_presets.cfg` с пресетами «macOS» (universal, `.app`) и «Windows Desktop» (x86_64, `.exe`), папка `builds/` остаётся в `.gitignore`.
  - `project.godot`: `window/size/mode=3` (полноэкранный режим по умолчанию), явные viewport 1152×648, `config/version="0.9.0"`.
  - `F11` в `Main` переключает полноэкранный/оконный режим.
  - Собран и подписан ad-hoc `builds/macOS/3 in a Row.app` (и скопирован в `~/Applications/3 in a Row.app`), архивы `builds/3-in-a-row-macOS.zip`, `builds/windows/3 in a Row.exe`.
- `README.md`: раздел «Запуск отдельного приложения», инструкция пересборки; `docs/test_plan.md`: раздел 0 про отдельное приложение и fullscreen.

### Changed
- Объяснение, почему игра открывалась внутри Godot: F5 в редакторе запускает встроенное окно «Игра»; для отдельного приложения нужно запускать экспортированный `.app`.

## [0.8.0] - 2026-12-14

### Added
- Мини-обучение механикам (`scenes/ui/tutorial_screen.tscn`, `scripts/ui/tutorial_screen.gd`): 7 страниц с пошаговым объяснением цели забега, обмена/матчей, рычага, очков/ходов/таймера/HP, карт и реликвий, осколков/побочек/мутаций, наград/лавки/отмены; кнопки «НАЗАД», «ДАЛЕЕ»/«ПОНЯТНО, ИГРАТЬ!», «ПРОПУСТИТЬ».
- Автопоказ обучения на первом забеге; флаг `tutorial_seen` в `MetaProgression` (сохраняется в `meta.save`); повторное открытие кнопкой «ОБУЧЕНИЕ (H)» в HUD или клавишей `H`.
- `docs/test_plan.md` — чек-лист ручного тестирования по всем механикам, с ожидаемым поведением, местами изменения баланса и списком известных упрощений.
- Скриншот обучения `docs/screenshots/tutorial_v1.png`.

### Changed
- `README.md`, `docs/gameplay.md` — описаны обучение, клавиша `H` и ссылка на чек-лист.
- Тесты: 21 605 юнит-проверок и 101 smoke-проверка (добавлены проверки открытия/листания/закрытия обучения и сохранения `tutorial_seen`), 0 падений.

## [0.7.0] - 2026-12-14

### Added
- Полная roguelike-петля (Шаги 4–5 и дополнения):
  - Карты: `card_resource.gd`, `card_catalog.gd`, `deck_manager.gd`, 13 `.tres` в `resources/cards/` (включая базовую `yellow_spark`); генерация карты за матч, активации по цвету/тиру, эффекты до гравитации, синергия произведением, «Радужный мост».
  - Реликвии: `relic_resource.gd`, `relic_effects.gd`, 8 `.tres` в `resources/relics/`; единая точка эффектов через `EffectType`.
  - Мета-прогресс: Autoload `MetaProgression` (`meta_progression.gd`) — JSON `user://meta.save`, `version`, миграция v0→v1, `apply_run_result`, разблокировки карт, наблюдения мутаций, `buy_upgrade`, `get_starting_loadout`.
  - Побочные эффекты матчей: `side_effect_resource.gd`, `side_effect_result.gd`, `side_effect_manager.gd`, 11 `.tres`; взвешенный выбор по этажам через `EventRNG`, откат при soft-lock и нейтральная замена.
  - Скрытые мутации колоды: `deck_mutation_resource.gd`, `deck_mutation_manager.gd`, 8 `.tres`; детерминированный пересчёт, обнаружение по наблюдениям, скрытые записи в журнале.
  - Журнал правил `rule_journal.tscn` (кнопка HUD / `J`).
  - UI-экраны: `reward_screen.tscn` (типы CARD/RELIC/UPGRADE/GOLD/SHARD, безопасная награда), `death_screen.tscn`, `shop_screen.tscn` (сжечь/слить карты за золото), `event_screen.tscn`.
  - Интеграция в `main.gd`: запуск забега через `RunManager`, применение `FloorData` (размер/раскладка/стартовая гравитация), полный цикл хода с картами, побочными эффектами, мутациями, осколками, наградами и мета-конвертацией; `RewardTable` поддерживает `SHARD`; `RunManager` выдаёт осколки за этаж, начисляет очки/ходы, обрабатывает просрочку и таймер.
  - Таймер хода (`Main.turn_timer_seconds = 15.0`) с уроном при истечении; лимит ходов на этаж с уроном за просрочку (`2 + (floor - 1) / 4`).
  - Undo через встроенный `UndoRedo` (`Z` / кнопка) со снимками состояния забега, поля, гравитации и осколков.
  - Процедурный SFX `SfxDirector` (тоны для обмена, матча, каскада, рычага, взрыва, награды, урона, отмены).
  - Заморозка/блокировка клеток в `GridManager` (статусы, тики, копирование/снимки), неподвижные препятствия в `GravityController.compact_grid`, учёт в валидаторе, визуальные маркеры в `BoardVisual`.
  - `GravityController.rotate_gravity(bias_steps, free_rotation)` для мутаций и реликвии «Свободный рычаг»; `RunState` получил `shard_ids`, `unlocked_cards`, `cheat_death_used`, `remove_card`, `merge_cards`, `add_shard`, `remove_shard`, `restore_from_dict`.
- Тесты: `test_relics.gd`, `test_meta_progression.gd`, `test_side_effect_manager.gd`, `test_deck_mutation_manager.gd`, `test_cards_deck.gd`, новые проверки в существующих наборах; smoke-тест переписан под полный цикл (undo, таймер, рычаг, осколки, журнал, награда, смерть, мета, рестарт, экраны магазина/события). Итого 21 602 юнит-проверки и 92 smoke-проверки, 0 падений.
- Документация: `docs/gameplay.md` (цикл, урон, таймер), дополнены `docs/roguelike.md`, `docs/rules.md`, `docs/design.md`, `README.md`.

### Changed
- `project.godot`: добавлен Autoload `MetaProgression`.

## [0.6.0] - 2026-12-14

### Added
- Механика рычага «сдув крайней линии» (закрыт открытый вопрос):
  - `GravityController.get_bottom_edge_cells(grid)` — клетки крайней линии со стороны нового «низа» для всех четырёх направлений.
  - `GravityController.clear_bottom_edge(grid)` — очистка непустых клеток этой линии с возвратом списка.
  - `main.gd`: после поворота рычага линия сдувается с эффектами «СДУЛО!», затем фишки пересыпаются в новом направлении, пустые клетки у нового «верха» заполняются, запускаются каскады и проверка soft-lock.
- Визуал сдува: вспышка/конфетти/кольцо, всплывающая надпись «СДУЛО!», вспышка и аберрация.
- Юнит-тесты `GravityController` на крайние линии, очистку и полный цикл «сдув → компактизация → refill»; smoke-тест проверяет, что после рычага поле меняется.

### Changed
- `docs/design.md`, `README.md`, `docs/art_direction.md` — зафиксировано правило рычага.
- Тесты: 20 758 юнит-проверок, 50 smoke-проверок, 0 падений.

## [0.5.0] - 2026-12-14

### Added
- Визуальный стиль «Кислотный балаган» (v1) по референсам Balatro, Brotato, Cult of the Lamb и 3D-версии «Помойки Survivors»:
  - Шейдеры `assets/shaders/ink_toon_piece.gdshader` (тун-шейдинг с дизерингом, fresnel-чернила, `flash`/`glow`), `ink_outline.gdshader` (дрожащий инвертированный контур), `acid_sky.gdshader` (вращающийся фиолетово-розовый фон), `acid_post.gdshader` (CRT-бочка, скан-линии, виньетка, аберрация, вспышки, warp).
  - `PieceVisual` переведён на чернильно-тун-материалы, получил глаза-выпучки, кувырок в свапе, stretch-анимации падения и вспышку при очистке; `BoardVisual` — неоновая арена с светящейся базой, жёлтыми рельсами, розовыми углами, голубым пульсирующим кольцом выделения и усиленной стрелкой.
  - `ScreenFx` и `FxDirector` (+ `ShockwaveFx`): вспышки, хроматическая аберрация, warp-волны, квадратные частицы-конфетти, расширяющиеся кольца, всплывающие надписи «ЧПОК!», «ЖИРНО!», «ЛЕГЕНДА!», «МИМО!», баннеры «РЫЧАГ!», «КАСКАД xN», «ПЕРЕМЕШАЛИ!».
  - `CameraRig`: усиленный наклон 8°, zoom-punch, усиленная тряска; кадр сдвинут, чтобы HUD не перекрывал доску.
  - HUD переведён на пиксельный шрифт `assets/fonts/pixel_font.fnt` (из «Помойки Survivors», WTFPL): толстые цветные рамки со срезанными углами, жёсткие тени, кислотно-жёлтая кнопка, новый индикатор направления; тексты обновлены под шрифт (только заглавные, без отсутствующих глифов).
- `docs/art_direction.md` — палитра, шейдеры, событийные эффекты, ограничения; `docs/screenshots/acid_style_v1.png`.

### Changed
- `project.godot`: тема `assets/ui/acid_theme.tres`; `scenes/main.tscn`: sky-фон, свечение, узлы `ScreenFx` и `FxDirector`.
- `docs/design.md` и `README.md` дополнены новым арт-направлением.

## [0.4.0] - 2026-12-14

### Added
- Ядро механики «Осколки правил» (этап 1 дополнения №2):
  - `scripts/run/event_rng.gd` — `EventRNG` для слоя случайности «Событие» с явным seed `hash([run_seed, floor_number, "event"])`.
  - `scripts/rules/rule_shard_resource.gd`, `resources/shards/*.tres` — 9 осколков, покрывающих все 7 типов `ShardType`.
  - `scripts/rules/rule_shard_manager.gd` — `active_shards`/`available_shards`/`explosion_pool`, `add_shard`, `activate_shard`, `stack_shards` (длительность `max(1, base / N)`), `tick_turn`, `get_active_effects`.
  - `scripts/rules/explosion_effect.gd`, `resources/explosions/*.tres` — пул из 8 взрывов; `explosion_result.gd` — результат взрыва с изменениями поля, зарядов, карт и флагами предотвращения soft-lock.
  - Взрывы используют только `EventRNG`, стабилизируют поле после изменений и при отсутствии ходов перемешивают его в новую играбельную раскладку; HP не изменяется.
  - В `GravityController` добавлены `force_direction`, `add_charges`, `drain_charges`; в `RunState` — `drain_gravity_charges`; в `RewardTable` — общий `upgraded_card_id`.
- Тесты: `test_event_rng.gd`, `test_rule_shard_manager.gd` (375 проверок). Всего 20 724 проверки в юнит-тестах и 49 в smoke-тесте, 0 падений.
- Документация `docs/rules.md`: три слоя случайности, поля и семантика осколков, таблица 9 осколков, пул 8 взрывов, гарантии взрывов.

### Changed
- `README.md` — статус, структура и ссылки на документацию по осколкам правил.

## [0.3.0] - 2026-12-14

### Added
- Ядро roguelike-петли (этап 1 дополнения):
  - `scripts/run/run_state.gd` — состояние забега (seed, этаж, HP, золото, колода, реликвии, заряды рычага), операции и сериализация в `Dictionary` без записи на диск.
  - `scripts/meta/run_result.gd` — итог забега, конвертация золота в мета-валюту, снимок состояния.
  - `scripts/run/floor_generator.gd`, `floor_data.gd`, `floor_modifier.gd`, `resources/floor_modifiers/*.tres` — детерминированная генерация этажа от `hash([seed, floor])`: тип этажа, 1–2 совместимых модификатора, раскладка без стартовых матчей с проверкой `PuzzleStateValidator.has_valid_move`, стартовая гравитация, награды.
  - `scripts/run/reward_table.gd`, `reward_offer.gd` — 3 уникальные награды на выбор, минимум одна безопасная (золото/HP), отдельные веса для босса, фильтрация полученных реликвий и улучшение карты из колоды.
  - `scripts/run/run_manager.gd` — Autoload с `RunPhase`, сигналами `run_started`, `floor_started`, `floor_cleared`, `run_ended`, `hp_changed`, методами `start_run`, `advance_floor`, `complete_floor`, `choose_reward`, `apply_reward`, `apply_damage`, `end_run`.
- Тесты: `test_run_state.gd`, `test_run_result.gd`, `test_reward_table.gd`, `test_floor_generator.gd`, `test_run_manager.gd`. Всего 20 250 проверок в юнит-тестах и 49 в smoke-тесте, 0 падений.
- Документация `docs/roguelike.md`: слои состояния, схема `FloorData`, правила генерации, модификаторы, награды, lifecycle `RunManager`.

### Changed
- `PuzzleStateValidator.has_available_move()` переименован в `has_valid_move()` — единая проверка наличия хода для рантайма и генератора этажей.
- В `project.godot` зарегистрирован Autoload `RunManager`.

## [0.2.0] - 2026-12-14

### Added
- 3D-презентация (Шаг 2):
  - `scenes/piece.tscn`, `scripts/presentation/piece_visual.gd` — шесть уникальных низкополигональных форм, материалы `StandardMaterial3D` с `emission`/`rim`, анимации движения, спавна и очистки через `Tween` с `kill()` предыдущего.
  - `scenes/board_3d.tscn`, `scripts/presentation/board_visual.gd` — плитка-шахматка, синхронизация логики с фишками, кольцо выделения, 3D-стрелка гравитации, анимации обмена, очистки, падения и спавна.
  - `scripts/presentation/camera_rig.gd` — ортографическая камера `(0, 8, -8)`, наклон камеры при повороте гравитации, тряска на каскадах.
  - `scripts/input/board_input.gd` — raycast из камеры, выбор клеток кликом и свайпом, блокировка ввода на время разрешения хода.
- HUD и Gravity Lever (Шаг 3):
  - `scenes/ui/hud.tscn`, `scripts/ui/hud.gd`, `scripts/ui/gravity_indicator.gd` — индикатор направления гравитации, счётчик зарядов, кнопка поворота на 90°, блокировка кнопки во время каскада и при нуле зарядов, toast-уведомления.
- Запускаемая главная сцена `scenes/main.tscn` и координатор `scripts/main.gd`: генерация стабильного поля с доступным ходом, обмен фишек, каскадное разрешение с пошаговыми анимациями, авто-перемешивание при soft-lock.
- `MatchThreeLogic.resolve_step()` — пошаговое разрешение каскада для анимаций; `resolve_cascades()` переведён на него.
- Тесты: `tests/test_board_visual.gd` (геометрия и оси), `tests/run_scene_smoke.gd` (headless-проверка главной сцены, поворотов рычага, HUD и обмена). Итого 317 юнит-проверок и 49 smoke-проверок, 0 падений.
- Дизайн-документ дополнен реализацией Шагов 2–3 и открытым вопросом о механике рычага на полном поле.

### Changed
- `README.md` — статус, управление, структура и команды запуска игры и тестов.

## [0.1.0] - 2026-12-14

### Added
- Инициализирован проект Godot 4.8 (`project.godot`) и репозиторий `three-lmao-in-a-row`.
- Ядро логики (Шаг 1):
  - `scripts/core/grid_manager.gd` — сетка 8×8 на `Vector2i`, типы фишек, `swap`, `copy`, сигналы изменений.
  - `scripts/core/gravity_controller.gd` — направления гравитации, заряды рычага, поворот на 90°, пересыпание в 4 направлениях с сохранением порядка фишек.
  - `scripts/core/match_three_logic.gd` — поиск горизонтальных/вертикальных матчей 3+, классификация `L`/`T`/крест и тиров, очистка, refill, каскадное разрешение с хуком между очисткой и гравитацией.
  - `scripts/core/puzzle_state_validator.gd` — победа, поражение, soft-lock и поиск доступного хода.
- Юнит-тесты без внешних зависимостей (`tests/`): поиск матчей, каскады, гравитация во всех направлениях, поворот рычага, soft-lock, проверки состояния. 235 проверок, 0 падений.
- Дизайн-документ `docs/design.md`: варианты 3D-стиля и обоснование выбора, список карт и пример `.tres`, архитектурные решения ядра.
- `README.md`, `.gitignore`.
