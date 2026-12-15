# Roguelike-структура: ядро петли (этап 1)

> **Актуально на v0.15.0:** осколки, побочные эффекты, скрытые мутации, журнал и события — legacy-системы, отключённые от активного цикла. Актуальные правила и цикл см. в `docs/gameplay.md`.


Документ описывает первый этап roguelike-дополнения: `RunState`, `RunManager`, `FloorGenerator`, `FloorData`, таблицу наград и модификаторы этажей. Мета-прогресс, реликвии и UI (`reward_screen`, `death_screen`, `run_hud`) идут следующими этапами и здесь только запроектированы в интерфейсах.

## 1. Два слоя состояния

| Слой | Где живёт | Что хранит | Сброс |
|---|---|---|---|
| Run State | `RunManager` (Autoload) → `RunState` | seed, этаж, HP/max HP, золото, колода (ID карт), реликвии (ID), заряды рычага | `start_run()` создаёт новый `RunState`; при `end_run()` ссылка на состояние очищается |
| Meta State | `MetaProgression` (Autoload, этап 2) | разблокировки, стартовые наборы, постоянные улучшения, статистика | никогда, только по воле игрока; единственный слой, пишущий на диск |

**Развязка `RunManager` и меты.** `end_run()` формирует `RunResult` (снимок состояния, золото, конвертированная мета-валюта, флаг победы) и испускает `run_ended(result)`. `RunManager` не ссылается на `MetaProgression` и не вызывает его: подписчик верхнего уровня (интеграционный слой/UI) вызывает `MetaProgression.apply_run_result(result)`. После применения `MetaProgression` дописывает в `result.unlocked_ids` новые разблокировки. Это позволяет тестировать конвертацию отдельно и исключает обратную зависимость; отсутствие `FileAccess` и упоминаний `meta_progression` в `scripts/run/` проверяется тестом.

Run State нигде не сохраняется на диск. `RunState.to_dict()` / `RunResult.final_state` — снимок в памяти для итогового экрана, а не файл сохранения.

## 2. `RunState` (`scripts/run/run_state.gd`)

| Поле | Тип | Начало забега |
|---|---|---|
| `run_seed` | `int` | переданный seed или случайный неотрицательный |
| `floor_number` | `int` | `1` |
| `floors_cleared` | `int` | `0` |
| `hp` / `max_hp` | `int` | `30 / 30` |
| `gold` | `int` | `0` |
| `gravity_charges` / `max_gravity_charges` | `int` | `3 / 3` |
| `deck` | `Array[StringName]` | стартовая колода: по умолчанию `red_orb`, `blue_ice`, `green_growth`; с v0.22 выбирается на экране новой партии (`RunSetupCatalog`: Базовая, Красный азарт, Ледяной контроль, Зелёный рост) |
| `relic_ids` | `Array[StringName]` | пусто |

Методы: `add_gold`, `spend_gold`, `heal`, `increase_max_hp`, `take_damage`, `is_dead`, `add_card`, `replace_card`, `add_relic`, `add_gravity_charges`, `increase_max_gravity_charges`, `to_dict`, `static from_dict`.

`to_dict()` использует ключ `"seed"` (в коде поле называется `run_seed`, чтобы не перекрывать встроенную функцию `seed()`), массивы ID сериализуются в `Array[String]`. `from_dict()` восстанавливает состояние с клампингом значений и пропуском пустых/некорректных ID; используется для снимков и тестов, не для диска.

## 3. `FloorData` (`scripts/run/floor_data.gd`)

Схема данных этажа и потребители:

| Поле | Тип | Как читают `board`/`main` и HUD |
|---|---|---|
| `seed_value` | `int` | seed забега; для отладки и логов |
| `floor_number` | `int` | `RunManager`/HUD: номер этажа |
| `floor_type` | `FloorData.FloorType` (`NORMAL`, `ELITE`, `BOSS`, `SHOP`, `EVENT`) | `RunManager` выбирает фазу (`FLOOR_ACTIVE`/`SHOP`/`EVENT`); UI выбирает экран этажа |
| `board_size` | `Vector2i` | `board`: размер `GridManager`/`BoardVisual` (8×8 или 7×7 по модификатору) |
| `layout` | `Array[PackedInt32Array]` | `board`: `FloorData.create_grid()` → `GridManager.from_rows(layout)`; визуал строит фишки по `GridManager` |
| `modifiers` | `Array[FloorModifier]` | `board`/логика читают `effect_type`, `effect_value`, `color`; HUD показывает `display_name`/`description` |
| `initial_gravity_direction` | `GravityController.Direction` | `board`: стартовое направление гравитации (`DOWN`, если модификатор не задаёт другое) |
| `reward_options` | `Array[RewardOffer]` | `reward_screen`: три карточки выбора; `RunManager.choose_reward(index)` применяет выбранную награду |

Методы: `create_grid() -> GridManager`, `get_modifier_ids() -> Array[StringName]`, `has_modifier(effect_type) -> bool`, `get_modifier(effect_type) -> FloorModifier`.

## 4. Генерация этажа (`scripts/run/floor_generator.gd`)

`generate(seed_value, floor_number, run_state) -> FloorData`:

1. `rng := RandomNumberGenerator.new(); rng.seed = hash([seed_value, floor_number])` — только явный seed, без глобальных `randi()`/`randf()`.
2. `floor_type`: этаж 1 — `NORMAL`; каждый 5-й этаж — `BOSS`; остальные — взвешенный выбор `NORMAL/ELITE/SHOP/EVENT` (веса зависят от номера этажа).
3. `modifiers`: 1–2 штуки из пула `resources/floor_modifiers/*.tres` (вес, `min_floor`, правила совместимости).
4. `board_size`: 8×8 или 7×7 при модификаторе `BOARD_SIZE`.
5. `layout`: построчная генерация без готовых матчей (запрет третьего одинакового цвета в строке/столбце) + проверка `PuzzleStateValidator.has_valid_move(grid)`; при отсутствии хода — повтор с тем же потоком RNG. Это тот же метод, что использует рантайм в `is_soft_locked()`.
6. `initial_gravity_direction`: из модификатора `START_GRAVITY_DIRECTION`, иначе `DOWN`.
7. `target_score`: `round10((200 + (floor-1)*46 + (floor-1)^2*11) * type_multiplier)`, где `ELITE=1.12`, `BOSS=1.15`; `turn_limit = 5 + (floor_number - 1) / 2`; финальный этаж `FINAL_FLOOR = 12` — босс. Цветовые цели и табу (`goal_*`, `bane_*`) фильтруются по цветам карт в колоде игрока, табу не выбирается на доминирующий цвет; «Красный лёд» доступен со 2-го этажа.
8. `reward_options`: `RewardTable.generate_options(rng, floor_number, floor_type, run_state)` — 3 предложения, минимум одно безопасное (золото или HP).

Порядок вызовов RNG фиксирован, поэтому одинаковые `seed_value` + `floor_number` + стартовое состояние дают идентичную раскладку, модификаторы, тип этажа и награды. Раскладка и модификаторы зависят только от seed и этажа; награды дополнительно фильтруются по текущему `RunState` (уже полученные реликвии не предлагаются, улучшение карты берётся из колоды).

### Пул модификаторов этажа

`FloorModifier` (`scripts/run/floor_modifier.gd`) — `Resource` с полями `id`, `display_name`, `description`, `effect_type`, `effect_value`, `color`, `weight`, `min_floor`.

| ID | Название | `EffectType` | Параметры | Правило |
|---|---|---|---|---|
| `free_rotation` | Свободный рычаг | `FREE_ROTATION` | — | +1 поворот рычага на этаже (итого 2), заряды не тратятся |
| `immovable_red` | Красный лёд | `IMMOVABLE_COLOR` | `color = RED` | стартовые красные фишки вморожены (`freeze_cell(..., 999)`), пока их не соберут |
| `cascade_charge` | Зарядный каскад | `CASCADE_CHARGE_BONUS` | `+1` | каждый каскад глубиной 2+ даёт +1 заряд рычага |
| `small_board` | Тесная сетка | `BOARD_SIZE` | `7` | поле 7×7 |
| `goal_red_30` | Красная цель | `COLOR_COLLECTION_GOAL` | `12`, `RED` | собрать 12 красных фишек: бонус 40 + 20·этаж |
| `goal_yellow_30` | Жёлтая цель | `COLOR_COLLECTION_GOAL` | `12`, `YELLOW` | собрать 12 жёлтых фишек: бонус 40 + 20·этаж |
| `gravity_starts_right` | Крен вправо | `START_GRAVITY_DIRECTION` | `RIGHT` | стол стартует повёрнутым на 90° по часовой |
| `gravity_starts_up` | Крен вверх | `START_GRAVITY_DIRECTION` | `UP` | стол стартует перевёрнутым на 180° |
| `gravity_starts_left` | Крен влево | `START_GRAVITY_DIRECTION` | `LEFT` | стол стартует повёрнутым на 90° против часовой |
| `toxic_floor` | Гниль | `TURN_DAMAGE` | `1` | каждый завершённый ход без победы на этаже снимает 1 HP (с 4-го этажа) |

Совместимость: не более одного модификатора каждого семейства (`START_GRAVITY_DIRECTION`, `COLOR_COLLECTION_GOAL`, `BOARD_SIZE`), `FREE_ROTATION` не сочетается с `CASCADE_CHARGE_BONUS` (бонус зарядов бесполезен). Базовый лимит рычага — 1 поворот на этаж; `FREE_ROTATION` и реликвия `free_lever` поднимают его до 2 и делают повороты бесплатными, но не выше.

## 5. Награды (`scripts/run/reward_table.gd`, `reward_offer.gd`)

`RewardOffer`: `type` (`CARD`, `RELIC`, `UPGRADE`, `GOLD`), `id`, `display_name`, `description`, `value`, `rarity` (`COMMON`, `UNCOMMON`, `RARE`), `payload` (например, `from`/`to` для улучшения карты), `is_safe()`, `to_dict()`.

`RewardTable.generate_options(rng, floor_number, floor_type, run_state)`:

- всегда возвращает ровно 3 предложения с уникальными ID;
- первым выбирается безопасное предложение (золото, `heal` или `max_hp`) — гарантия «минимум одна безопасная награда»;
- второй слот — карта или усиление карты (обязательный билд-выбор), третий — реликвия/осколок/улучшение; для `BOSS` третий слот гарантированно реликвия (если есть доступные);
- `generate_shop_options()` выдаёт 3 покупаемых товара (карта/реликвия/улучшение карты), цена `offer_price()` растёт с этажом и редкостью;
- учитываются `min_floor`, редкость (`COMMON/UNCOMMON/RARE` с ростом веса редких на этажах выше), уже имеющиеся реликвии и наличие улучшаемой карты в колоде;
- золото растёт с этажом; на боссе — по отдельной формуле.

ID и описания реликвий в `RewardTable` сейчас провизорные (совпадают с планируемой таблицей реликвий); на этапе 2 они будут синхронизированы с `resources/relics/*.tres` и `relic_effects.gd`.

## 6. `RunManager` (`scripts/run/run_manager.gd`, Autoload)

`enum RunPhase { IDLE, FLOOR_ACTIVE, FLOOR_CLEARED, REWARD_PICK, SHOP, EVENT, RUN_OVER }`

Сигналы: `run_started(run_state)`, `floor_started(floor_data)`, `floor_cleared(floor_number)`, `run_ended(result)`, `hp_changed(current, maximum)`.

| Метод | Поведение |
|---|---|
| `start_run(seed = -1)` | seed < 0 → случайный; создаёт чистый `RunState` (HP 30, золото 0, стартовая колода, 3 заряда, этаж 1), испускает `run_started`, `hp_changed`, затем `advance_floor()` для этажа 1 |
| `advance_floor()` | допустим в `IDLE` (первый этаж) или в `REWARD_PICK` после выбора награды; увеличивает `floor_number` (кроме первого этажа), генерирует `FloorData`, выставляет фазу по типу этажа, испускает `floor_started` |
| `get_route_options()` | после пройденного этажа возвращает `RouteOption` для следующего: обычный этаж, элита, пропуск с тегом; на боссе — одна дверь «БОСС АКТА» |
| `advance_through_route(option)` | переход по выбранной двери: фиксирует тип этажа (`NORMAL`/`ELITE`/`BOSS`) или прыгает через этаж при `SKIP`; тег пропуска применяется в `Main` |
| `complete_floor()` | только в активной фазе этажа; увеличивает `floors_cleared`, испускает `floor_cleared`; на финальном этаже (`max_floors = 12`, `FINAL_FLOOR = 12`) вызывает `end_run(true)`, иначе переводит в `REWARD_PICK` |
| `choose_reward(index)` | только в `REWARD_PICK` и один раз; применяет `reward_options[index]` через `apply_reward` |
| `apply_reward(offer)` | применяет награду к `RunState`: золото, карта, реликвия, `heal`, `max_hp`, `gravity_charge`, `upgrade_card` (замена карты из `payload`) |
| `apply_damage(amount)` | уменьшает HP, испускает `hp_changed`; при HP ≤ 0 вызывает `end_run(false)` |
| `end_run(victory)` | формирует `RunResult`, очищает Run State, переводит в `RUN_OVER`, испускает `run_ended(result)` |

Финальный этаж завершает забег победой сразу после `complete_floor()` (экран награды для него не открывается). В `RunPhase` также есть `SHOP`/`EVENT`: в эти фазы менеджер переходит для этажей типа `SHOP`/`EVENT`; их завершение идёт через `complete_floor()`.

## 7. `RunResult` (`scripts/meta/run_result.gd`)

Поля: `run_seed`, `victory`, `floors_cleared`, `final_gold`, `meta_currency_gained`, `unlocked_ids: Array[StringName]`, `final_state: Dictionary` (снимок `RunState.to_dict()`).

Формула мета-валюты: `max(final_gold, 0) + floors_cleared * 5 + (victory ? 25 : 0)`. `unlocked_ids` заполняется на этапе 2 в `MetaProgression.apply_run_result(result)`.

## 8. Тесты этапа

- `tests/test_run_state.gd` — начальные значения, операции, клампинг, сериализация/десериализация и независимость копий.
- `tests/test_run_result.gd` — формула мета-валюты и снимок состояния.
- `tests/test_reward_table.gd` — всегда 3 награды с уникальными ID и безопасным вариантом, детерминизм, босс-стол, фильтрация полученных реликвий и улучшение карты из колоды.
- `tests/test_floor_generator.gd` — детерминизм, валидность раскладок (нет матчей, есть ход через общий `PuzzleStateValidator.has_valid_move`), состав и совместимость модификаторов, типы этажей, награды.
- `tests/test_run_manager.gd` — сигналы и старт забега, одинаковый первый этаж при одинаковом seed, полный цикл этапа и награды, все типы наград, урон/смерть/`RunResult`, победа после финального этажа, сброс состояния новым забегом, запрет записей на диск и ссылок на мету в `scripts/run/`.

## 9. Реализация этапов 2–3 (мета, реликвии, UI, интеграция)

- **`scripts/meta/meta_progression.gd`** (Autoload `MetaProgression`): JSON `user://meta.save`, `version` + `_migrate` (v0→v1), `apply_run_result(result)`, `buy_upgrade`, `get_starting_loadout`. Хранит `meta_currency`, статистику, `unlocked_cards/shards/side_effects`, `discovered_mutations`, `mutation_observations`, `upgrades`. Разблокировка карт — по `best_floor` (`CARD_UNLOCK_FLOORS`), разблокированные карты фильтруют пул карт в наградах (через `RunState.unlocked_cards` из loadout). `apply_run_result` дописывает новые ID в `result.unlocked_ids`.
- **`scripts/meta/relic_resource.gd` + `relic_effects.gd` + `resources/relics/*.tres`**: 8 реликвий (`charge_core`, `gold_magnet`, `stone_heart`, `echo_cascade`, `free_lever`, `red_lens`, `second_wind`, `rainbow_prism`), все эффекты — через `RelicResource.EffectType` и единый `RelicEffects` (`apply_acquire`, `has_free_rotation`, `boosted_gold`, `is_color_doubled`, `is_rainbow_bridge_doubled`, `cascade_charge_bonus`, `try_cheat_death`).
- **`scripts/meta/card_resource.gd`, `card_catalog.gd`, `deck_manager.gd`, `resources/cards/*.tres`**: 13 карт (добавлена базовая `yellow_spark` для тройки жёлтых). `DeckManager.resolve_match_group` добавляет карту за матч, активирует подходящие карты колоды, применяет эффекты до гравитации, считает очки и синергию (произведение цветовых бонусов).
- **`RunManager`**: добавлены `add_score`, `finish_turn` (лимит ходов и урон за просрочку), `apply_timeout_damage`, `target_score`/`turn_limit`/`floor_score`/`turns_used`, `unlocked_cards`/`shard_ids`/`cheat_death_used` в `RunState`, выдача 1–2 осколков при входе на этаж, награда-осколок (`RewardOffer.Type.SHARD`), бонус золота от реликвии, спасение «Вторым дыханием», `capture_snapshot`/`restore_snapshot` для Undo.
- **UI**: расширен `hud.tscn`/`hud.gd` (RunPanel: HP, золото, этаж, очки/цель, ходы/лимит, таймер; панель осколков и активных таймеров; панель реликвий, кнопки журнала и отмены); добавлены `reward_screen.tscn`, `death_screen.tscn`, `rule_journal.tscn`, `shop_screen.tscn`, `event_screen.tscn`.
- **`main.gd`**: полная интеграция — запуск забега, применение `FloorData` (размер поля, раскладка, стартовое направление гравитации), карты, побочные эффекты, мутации, осколки, магазин/событие, награды, смерть/победа, мета-конвертация, таймер хода, Undo через `UndoRedo`, SFX; `MetaProgression.apply_run_result` вызывается из обработчика `run_ended` (не из `RunManager`).
- **Таймер и урон**: `Main.turn_timer_seconds = 15.0`; таймер тикает только в активной фазе этажа и не во время анимаций/модальных экранов. Таймаут и ходы сверх лимита наносят `4 + floor_number` урона. Подробнее — `docs/gameplay.md`.
