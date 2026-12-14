# 3 in a Row

3D match-3 на Godot 4.8 (GDScript) с двумя ключевыми механиками:

- **Гравитационный рычаг** — поворот гравитации поля на 90° за заряд: крайняя линия со стороны нового «низа» сдувается, фишки пересыпаются, сверху приходят новые и запускаются цепные реакции.
- **Deck-building** — каждая собранная тройка добавляет карту в колоду; между уровнями колоду можно чистить и улучшать, а внутри уровня карты срабатывают автоматически.

## Статус

Реализованы Шаги 1–3:

- Шаг 1 — ядро логики и юнит-тесты.
- Шаг 2 — 3D-презентация: фишки с уникальными силуэтами, ортографическая камера, ввод кликом/свайпом, анимации обмена, очистки, падения и спавна.
- Шаг 3 — HUD с индикатором направления и зарядами, кнопка поворота гравитации, наклон камеры, 3D-стрелка на краю поля.

Также реализованы:

- Первый этап roguelike-дополнения — ядро петли забега: `RunState`, `RunManager` (Autoload), `FloorGenerator`, `FloorData`, модификаторы этажей, таблица наград `1 из 3` с гарантией безопасного варианта и `RunResult`.
- Первый этап дополнения «Взлом правил» — осколки правил: `RuleShardResource`, `RuleShardManager` (активация, стек с сокращением таймера, тики, взрывы), `ExplosionEffect` (пул из 8 взрывов) и `EventRNG` — отдельный поток случайности слоя «Событие».
- Новый визуальный стиль «Кислотный балаган» (v1): 3D-фишки с чернильным контуром и глазами-выпучками, неоновая арена, вращающийся sky-шейдер, CRT-постобработка, взрывы квадратных частиц, всплывающие надписи, тряска/zoom-punch камеры и пиксельный HUD.

![Стиль «Кислотный балаган»](docs/screenshots/acid_style_v1.png)

Мета-прогресс, реликвии, побочные эффекты матчей, скрытые мутации, журнал правил и roguelike-UI — следующие этапы.

Шаги 4–5 основного промпта (deck-building, интеграция, Undo, звук) и интеграция `RunManager` с `main.tscn` впереди.

- Дизайн-документ: [docs/design.md](docs/design.md)
- Roguelike-ядро: [docs/roguelike.md](docs/roguelike.md)
- Осколки правил и взрывы: [docs/rules.md](docs/rules.md)
- Арт-дирекшн: [docs/art_direction.md](docs/art_direction.md)
- История изменений: [CHANGELOG.md](CHANGELOG.md)

## Управление

- Клик по фишке, затем по соседней — обмен; свайп от фишки к соседней — то же самое.
- Кнопка «Повернуть на 90°» в HUD — поворот гравитации по часовой стрелке (тратит один заряд): крайняя линия со стороны нового «низа» сдувается, фишки пересыпаются, новые спавнятся сверху и запускаются каскады.

## Запуск игры

```bash
godot --path . 
```

Или открыть проект в Godot 4.8 и нажать F5 — главная сцена `scenes/main.tscn`.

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
│   ├── main.gd                    # координатор шагов 2–3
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
│   │   └── shockwave_fx.gd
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
│   │   └── explosion_result.gd        # результат взрыва для UI/интеграции
│   └── meta/
│       └── run_result.gd              # итог забега для мета-прогресса
├── resources/
│   ├── floor_modifiers/               # .tres модификаторов этажа
│   ├── explosions/                    # .tres пула взрывов
│   └── shards/                        # .tres осколков правил
├── assets/
│   ├── shaders/                       # ink_toon_piece, ink_outline, acid_sky, acid_post
│   ├── fonts/                         # pixel_font (из «Помойки Survivors», WTFPL)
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
