# 3 in a Row

3D match-3 на Godot 4.8 (GDScript) с двумя ключевыми механиками:

- **Гравитационный рычаг** — поворот гравитации поля на 90° за заряд: крайняя линия со стороны нового «низа» сдувается, фишки пересыпаются, сверху приходят новые и запускаются цепные реакции.
- **Deck-building** — каждая собранная группа из 3+ одинаковых фишек рядом (в ряд, углом, квадратом или любой связной формой) добавляет карту в колоду; между уровнями колоду можно чистить и улучшать, а внутри уровня карты срабатывают автоматически.

## Статус

Реализованы Шаги 1–3:

- Шаг 1 — ядро логики и юнит-тесты.
- Шаг 2 — 3D-презентация: фишки с уникальными силуэтами, ортографическая камера, ввод кликом/свайпом, анимации обмена, очистки, падения и спавна.
- Шаг 3 — HUD с индикатором направления и зарядами, кнопка поворота гравитации, наклон камеры, 3D-стрелка на краю поля.

Также реализованы:

- Первый этап roguelike-дополнения — ядро петли забега: `RunState`, `RunManager` (Autoload), `FloorGenerator`, `FloorData`, модификаторы этажей, таблица наград `1 из 3` с гарантией безопасного варианта и `RunResult`.
- Первый этап дополнения «Взлом правил» — осколки правил: `RuleShardResource`, `RuleShardManager` (активация, стек с сокращением таймера, тики, взрывы), `ExplosionEffect` (пул из 8 взрывов) и `EventRNG` — отдельный поток случайности слоя «Событие».
- Тёмный визуальный стиль «Кислотный балаган» v3: 3D-фишки с чернильным контуром, глянцем, глазами-выпучками, морганием и тенью-блобом; обсидиановая доска с золотом; живой анимированный фон с плавающими градиентами и меняющейся палитрой; тёмные читаемые панели HUD с крупным гладким шрифтом `horror_font`; CRT-постобработка, взрывы частиц, всплывающие надписи, тряска/zoom-punch камеры.
- Свайп-перетаскивание: выбранная фишка поднимается и следует за мышкой, сосед подскальзывает навстречу, целевая клетка подсвечивается; добавлены анимации дуги обмена, отскока падения, подпрыгивания выделения, моргания/дыхания фишек и пульсации очков.
- Баланс: лимит ходов ужесточён (`4 + (этаж - 1) / 2`), цель растёт (`140 + (этаж - 1) * 90`), урон за просрочку/таймаут — `3 + (этаж - 1) / 2`; «Свободный рычаг» даёт 2 бесплатных поворота на этаж; одновременно активно не более 4 осколков.

![Тёмный стиль «Кислотный балаган» v3](docs/screenshots/acid_style_v3.png)

- Полная roguelike-петля (Шаги 4–5 + дополнения): карты (13), `DeckManager` с синергиями, реликвии (8, `RelicEffects`), скрытые мутации колоды (8), побочные эффекты матчей (11) с отменой при soft-lock, мета-прогресс (`MetaProgression`, JSON с версией и миграцией), журнал правил, экраны награды/смерти/магазина/события, Undo через `UndoRedo`, процедурный SFX, таймер хода и урон за просрочку/таймаут.

- Мини-обучение механикам: 7 страниц при первом запуске забега, повторно открывается кнопкой «ОБУЧЕНИЕ (H)» или клавишей `H`; флаг `tutorial_seen` сохраняется в мете. Чек-лист ручного тестирования: [docs/test_plan.md](docs/test_plan.md).

Подробности цикла, урона и таймера: [docs/gameplay.md](docs/gameplay.md).

- Дизайн-документ: [docs/design.md](docs/design.md)
- Roguelike-ядро: [docs/roguelike.md](docs/roguelike.md)
- Осколки правил и взрывы: [docs/rules.md](docs/rules.md)
- Игровой цикл, урон и таймер: [docs/gameplay.md](docs/gameplay.md)
- Чек-лист тестирования: [docs/test_plan.md](docs/test_plan.md)
- Арт-дирекшн: [docs/art_direction.md](docs/art_direction.md)
- История изменений: [CHANGELOG.md](CHANGELOG.md)

## Управление

- Клик по фишке, затем по соседней — обмен; можно тянуть фишку мышкой/пальцем — она следует за курсором, а отпускание над соседом меняет фишки местами.
- Кнопка «ПОВЕРНУТЬ НА 90» в HUD — поворот гравитации по часовой стрелке (тратит один заряд): крайняя линия со стороны нового «низа» сдувается, фишки пересыпаются, новые спавнятся сверху и запускаются каскады.
- Осколки правил — кнопки в левой панели, «СТЕК ВСЕ» — активировать доступные осколки одним стеком (не более 4 активных одновременно).
- `J` или кнопка «ЖУРНАЛ (J)» — журнал правил (мутации, осколки, пул побочных эффектов).
- `H` или кнопка «ОБУЧЕНИЕ (H)» — мини-обучение механикам (7 страниц).
- `F11` — переключить полноэкранный/оконный режим.
- `Z` или кнопка «ОТМЕНА (Z)» — отменить последний ход.
- Этаж проходится по цели очков; у каждого хода есть таймер (15 сек) и лимит ходов — просрочка и таймаут снимают HP (`3 + (этаж - 1) / 2`).

## Запуск отдельного приложения (не внутри редактора Godot)

Если нажать F5 в редакторе Godot, игра открывается во встроенном окне редактора (`Игра`). Чтобы играть в отдельном приложении на весь экран, используй собранный билд:

- **macOS:** `~/Applications/3 in a Row.app` (уже скопирован, открывается из Launchpad/Finder двойным кликом) или `builds/macOS/3 in a Row.app`. Из терминала: `open "$HOME/Applications/3 in a Row.app"`.
- **Архив для переноса (macOS):** `builds/3-in-a-row-macOS.zip`.
- **Windows:** `builds/windows/3 in a Row.exe` (собран cross-export из `export_presets.cfg`).

Приложение запускается **в полноэкранном режиме** (`window/size/mode=3`). `F11` переключает полноэкранный/оконный режим, `Cmd+Q` / `Alt+F4` — выход. Сохранение меты лежит в `user://meta.save` (`~/Library/Application Support/Godot/app_userdata/3 in a Row/meta.save` на macOS).

### Пересобрать приложение

```bash
godot --headless --path . --export-release "macOS" "builds/macOS/3 in a Row.app"
codesign --force --deep --sign - "builds/macOS/3 in a Row.app"
godot --headless --path . --export-release "Windows Desktop" "builds/windows/3 in a Row.exe"
```

Пресеты экспорта лежат в `export_presets.cfg`; папка `builds/` в `.gitignore`.

## Запуск из редактора (для разработки)

```bash
godot --path .
```

Или открыть проект в Godot 4.8 и нажать F5 — главная сцена `scenes/main.tscn` откроется во встроенном окне редактора.

## Структура

```
res://
├── project.godot
├── scenes/
│   ├── main.tscn                  # корневая сцена: Board3D + CameraRig + BoardInput + HUD
│   ├── board_3d.tscn              # 3D-поле
│   ├── piece.tscn                 # фишка (MeshInstance3D + Area3D)
│   └── ui/
│       └── hud.tscn               # HUD: направление, заряды, кнопка рычага, toast
├── scripts/
│   ├── main.gd                    # координатор сцены и roguelike-петли
│   ├── core/
│   │   ├── grid_manager.gd
│   │   ├── match_three_logic.gd
│   │   ├── gravity_controller.gd
│   │   └── puzzle_state_validator.gd
│   ├── presentation/
│   │   ├── board_visual.gd
│   │   ├── piece_visual.gd
│   │   ├── camera_rig.gd
│   │   ├── screen_fx.gd               # CRT/вспышки/warp поверх 3D
│   │   ├── fx_director.gd             # частицы, кольца, всплывающий текст
│   │   ├── shockwave_fx.gd
│   │   └── sfx_director.gd            # процедурный SFX
│   ├── input/
│   │   └── board_input.gd
│   ├── ui/
│   │   ├── hud.gd
│   │   └── gravity_indicator.gd
│   ├── run/
│   │   ├── run_manager.gd             # Autoload: жизненный цикл забега
│   │   ├── run_state.gd               # состояние забега (только в памяти)
│   │   ├── floor_generator.gd         # детерминированная генерация этажа
│   │   ├── floor_data.gd              # данные этажа
│   │   ├── floor_modifier.gd          # Resource модификатора этажа
│   │   ├── reward_table.gd            # награды 1 из 3
│   │   ├── reward_offer.gd            # предложение награды
│   │   └── event_rng.gd               # RNG слоя «Событие»
│   ├── rules/
│   │   ├── rule_shard_resource.gd     # Resource осколка правил
│   │   ├── rule_shard_manager.gd      # активация, стек, тики, взрывы
│   │   ├── explosion_effect.gd        # Resource взрыва (8 типов)
│   │   ├── explosion_result.gd        # результат взрыва
│   │   ├── side_effect_resource.gd    # Resource побочного эффекта матча
│   │   ├── side_effect_manager.gd     # слой 2: выбор, применение, откат soft-lock
│   │   ├── side_effect_result.gd
│   │   ├── deck_mutation_resource.gd  # Resource скрытой мутации
│   │   └── deck_mutation_manager.gd   # слой 3: детерминированные мутации и открытия
│   ├── meta/
│   │   ├── run_result.gd              # итог забега для мета-прогресса
│   │   ├── meta_progression.gd        # Autoload: мета-прогресс, JSON, версия, миграция
│   │   ├── card_resource.gd           # Resource карты
│   │   ├── card_catalog.gd            # каталог 13 карт
│   │   ├── deck_manager.gd            # генерация карт, активации, синергии
│   │   ├── relic_resource.gd          # Resource реликвии
│   │   └── relic_effects.gd           # единая точка эффектов реликвий
│   └── ui/
│       ├── ui_style.gd
│       ├── reward_screen.gd
│       ├── death_screen.gd
│       ├── rule_journal.gd
│       ├── shop_screen.gd
│       ├── event_screen.gd
│       └── tutorial_screen.gd
├── resources/
│   ├── floor_modifiers/               # .tres модификаторов этажа
│   ├── explosions/                    # .tres пула взрывов
│   ├── shards/                        # .tres осколков правил
│   ├── cards/                         # .tres карт (13)
│   ├── relics/                        # .tres реликвий (8)
│   ├── side_effects/                  # .tres побочных эффектов (11)
│   └── mutations/                     # .tres мутаций (8)
├── assets/
│   ├── shaders/                       # ink_toon_piece, ink_outline, acid_sky, acid_post
│   ├── hd/fonts/                      # horror_font (из 3D-версии «Помойки Survivors», WTFPL)
│   └── ui/acid_theme.tres
└── tests/
    ├── run_tests.gd               # headless-раннер юнит-тестов
    ├── run_scene_smoke.gd         # headless smoke-тест главной сцены
    ├── test_case.gd
    ├── board_fixture.gd
    └── test_*.gd
```

## Запуск тестов

Нужен Godot 4.8 stable. Из корня проекта:

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/run_scene_smoke.gd
```

Ожидаемый результат: `PASS` по каждому набору, `0 failures` и код выхода `0`.
