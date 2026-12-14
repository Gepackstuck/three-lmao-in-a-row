# 3 in a Row

3D match-3 на Godot 4.8 (GDScript) с двумя ключевыми механиками:

- **Гравитационный рычаг** — поворот гравитации поля на 90° за заряд, пересыпание фишек и цепные реакции.
- **Deck-building** — каждая собранная тройка добавляет карту в колоду; между уровнями колоду можно чистить и улучшать, а внутри уровня карты срабатывают автоматически.

## Статус

Реализованы Шаги 1–3:

- Шаг 1 — ядро логики и юнит-тесты.
- Шаг 2 — 3D-презентация: фишки с уникальными силуэтами, ортографическая камера, ввод кликом/свайпом, анимации обмена, очистки, падения и спавна.
- Шаг 3 — HUD с индикатором направления и зарядами, кнопка поворота гравитации, наклон камеры, 3D-стрелка на краю поля.

Шаги 4–5 (deck-building, уровни, Undo, звук) впереди. Открытый вопрос по механике рычага на полном поле описан в [docs/design.md](docs/design.md).

- Дизайн-документ: [docs/design.md](docs/design.md)
- История изменений: [CHANGELOG.md](CHANGELOG.md)

## Управление

- Клик по фишке, затем по соседней — обмен; свайп от фишки к соседней — то же самое.
- Кнопка «Повернуть на 90°» в HUD — поворот гравитации по часовой стрелке (тратит один заряд).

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
│   │   └── camera_rig.gd
│   ├── input/
│   │   └── board_input.gd
│   └── ui/
│       ├── hud.gd
│       └── gravity_indicator.gd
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
