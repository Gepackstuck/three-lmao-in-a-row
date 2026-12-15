# 3 in a Row

3D match-3 roguelike deckbuilder на Godot 4.8 (GDScript): собирай связные группы из 3+ одинаковых фишек, набирай очки в формуле `ЧИПЫ × МНОЖИТЕЛЬ`, собирай колоду из 51 карты и 24 реликвий, проходи 3 акта по 4 этажа и побеждай боссов. Между этажами — награда 1 из 3, магазин с чисткой колоды и выбор двери (обычный этаж, элита или пропуск за тег).

## Возможности

- **3D-поле и гравитационный рычаг:** уникальные силуэты 6 цветов, ортографическая камера, drag-and-drop и клики, вращение стола на 90° с пересыпанием и каскадами.
- **Роглайт-петля:** 12 этажей (боссы на 4/8/12 с именами и сигнатурными правилами), 7 стартовых колод, ставки A0–A7, бесконечный режим, дейли-забег по дате, локальный лидерборд, достижения, прогресс и коллекция карт/реликвий.
- **Билд и магазин:** 51 карта (масштабирование от цвета, каскады, синергии, сложные активации `4+`), 24 реликвии, награда 1 из 3, магазин с рероллом, покупкой и очисткой колоды (убрать карту / слить дубликаты).
- **Удобство:** автосохранение и продолжение забега, настройки звука/тряски/эффектов, подсказка хода (`R`), отмена хода (`Z`, 2 раза за этаж), обучение (`H`), пауза (`Esc`).
- **Подача:** живой 3D-стиль, частицы, тряска, комбо-баннеры, процедурная музыка по состояниям забега и ~90 вариативных SFX в духе Balatro.
- **Мета:** мастерская постоянных улучшений, титулы, испытание, коллекция и статистика использований карт/реликвий.

## Скриншоты

![Игровое поле](docs/screenshots/acid_style_v5.png)

![Наведение на фишку](docs/screenshots/piece_hover_v18.png)

![Перетаскивание фишки](docs/screenshots/piece_drag_v18.png)

## Запуск и управление

```bash
godot --path .
```

- Мышь/тач: клик по фишке и соседу или перетаскивание; обмен с матчем подтверждается `Space`/`Enter`/кнопкой, отменяется `Esc`/ПКМ.
- `Q` или кнопка рычага — повернуть стол на 90°; `R` — подсказка; `Z` — отмена; `H` — обучение; `M` — мастерская; `F11` — полный экран; `F2` — звук; `Esc` — меню/пауза.
- Геймпад: `A` подтвердить, `B` отмена, `X` рычаг, `Y` отмена хода, `LB` подсказка, `Back` обучение, `Start` меню.

## Тесты и симулятор баланса

```bash
godot --headless --path . --import
godot --headless --path . --script res://tests/run_tests.gd          # 20 330 проверок
godot --headless --path . --script res://tests/run_scene_smoke.gd    # 189 проверок
godot --headless --path . --script res://tests/balance_sim.gd -- --runs=2 --decks=base --stakes=0
```

`balance_sim.gd` поддерживает `--policy=normal|elite|skip|skip_gold|skip_turn|skip_upgrade|skip_cascade` (и суффикс `_early`) для сравнения маршрутов.

## Сборка standalone-приложений

```bash
godot --headless --path . --export-release "macOS" "builds/macOS/3 in a Row.app"
codesign --force --deep --sign - "builds/macOS/3 in a Row.app"
godot --headless --path . --export-release "Windows Desktop" "builds/windows/3 in a Row.exe"
```

Готовые сборки: `builds/macOS/3 in a Row.app`, `builds/3-in-a-row-macOS.zip`, `builds/windows/3 in a Row.exe`; установленная копия — `~/Applications/3 in a Row.app`. После изменений кода сборки нужно пересобирать.

## Документация

- [docs/plan.md](docs/plan.md) — дальнейший план развития
- [docs/gameplay.md](docs/gameplay.md) — игровой цикл, правила, баланс
- [docs/design.md](docs/design.md) — дизайн-документ
- [docs/roguelike.md](docs/roguelike.md) — roguelike-ядро
- [docs/art_direction.md](docs/art_direction.md) — визуальный стиль и звук
- [docs/test_plan.md](docs/test_plan.md) — чек-лист тестирования
- [CHANGELOG.md](CHANGELOG.md) — история изменений
