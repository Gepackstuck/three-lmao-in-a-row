# 3 in a Row

3D match-3 на Godot 4.8 (GDScript) с двумя ключевыми механиками:

- **Гравитационный рычаг** — поворот гравитации поля на 90° за заряд, пересыпание фишек и цепные реакции.
- **Deck-building** — каждая собранная тройка добавляет карту в колоду; между уровнями колоду можно чистить и улучшать, а внутри уровня карты срабатывают автоматически.

## Статус

Реализован Шаг 1 — ядро логики и юнит-тесты. Шаги 2–5 (3D-презентация, UI рычага, deck-building, интеграция) ожидают ревью.

- Дизайн-документ: [docs/design.md](docs/design.md)
- История изменений: [CHANGELOG.md](CHANGELOG.md)

## Структура

```
res://
├── project.godot
├── scripts/
│   └── core/
│       ├── grid_manager.gd            # сетка 8×8 на Vector2i, единственный источник истины
│       ├── match_three_logic.gd       # поиск матчей, каскады, гравитация, refill
│       ├── gravity_controller.gd      # направление гравитации, заряды, повороты, пересыпание
│       └── puzzle_state_validator.gd  # win / lose / soft-lock проверки
└── tests/
    ├── run_tests.gd                   # headless-раннер
    ├── test_case.gd                   # мини-фреймворк assert-проверок
    ├── board_fixture.gd               # текстовые раскладки поля для тестов
    └── test_*.gd                      # наборы тестов по модулям core/
```

## Запуск тестов

Нужен Godot 4.8 stable. Из корня проекта:

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd
```

Ожидаемый результат: `PASS` по каждому набору, в конце — `N checks, 0 failures` и код выхода `0`.
