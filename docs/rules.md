# «Взлом правил»: осколки правил (этап 1)

> **Актуально на v0.15.0:** осколки, побочные эффекты, скрытые мутации, журнал и события — legacy-системы, отключённые от активного цикла. Актуальные правила и цикл см. в `docs/gameplay.md`.


Документ описывает первый блок второго дополнения — осколки правил и пул взрывов. Побочные эффекты матчей, скрытые мутации колоды, журнал правил и визуальная интеграция идут следующими этапами.

## 1. Три слоя случайности

| Слой | Источник RNG | Seed | Где используется |
|---|---|---|---|
| 1. Поле | локальный `RandomNumberGenerator` в `FloorGenerator` | `hash([seed, floor_number])` | раскладка, модификаторы, тип этажа, стартовые награды |
| 2. Событие | `EventRNG` (обёртка над `RandomNumberGenerator`) | `hash([run_seed, floor_number, "event"])` | взрывы осколков; позже — побочные эффекты матчей и товары |
| 3. Правила | RNG отсутствует | — | будущие скрытые мутации колоды: детерминированная функция от состава колоды |

`EventRNG` (`scripts/run/event_rng.gd`) — отдельный поток для слоя 2: `randf()`, `randi_range()`, `pick_index()`, счётчик вызовов `get_roll_count()`. Внутренний `RandomNumberGenerator` доступен через `get_rng()` для `MatchThreeLogic` (refill/каскады при стабилизации поля после взрыва), поэтому все случайности взрыва идут из одного потока слоя 2 и не смешиваются с RNG генератора этажа. Глобальные `randi()` / `randf()` / `randi_range()` в коде осколков не используются.

## 2. Осколок правила (`scripts/rules/rule_shard_resource.gd`)

`RuleShardResource extends Resource`:

| Поле | Тип | Назначение |
|---|---|---|
| `id` | `StringName` | уникальный ID |
| `display_name`, `description` | `String` | текст для HUD/журнала |
| `shard_type` | `ShardType` | тип эффекта |
| `effect_value` | `int` | основной параметр (направление, цвет-источник, ряд, бонус, множитель, количество, цвет) |
| `secondary_value` | `int` | дополнительный параметр; используется `COLOR_TRANSFORM` как целевой цвет (для остальных типов `-1`) |
| `duration_turns` | `int` | базовое число ходов |
| `explosion_effect` | `ExplosionEffect` | взрыв при истечении; если `null`, менеджер выбирает случайный из пула |
| `rarity` | `int` | редкость `1–3` |

`secondary_value` добавлен к полям из ТЗ, потому что `COLOR_TRANSFORM` требует два цвета (A → B), а одного `effect_value` недостаточно.

Типы `ShardType`:

- `GRAVITY_OVERRIDE` — при активации гравитация принудительно ставится на направление `effect_value` (`GravityController.Direction`).
- `COLOR_TRANSFORM` — фишки цвета `effect_value` превращаются в `secondary_value` при активации и на каждом тике, пока осколок активен.
- `FREEZE_ROW` — ряд `effect_value` помечен как непадающий; отдаётся в `get_active_effects()["frozen_rows"]` для интеграции с гравитацией.
- `BONUS_CHARGE` — на каждом тике активного осколка (включая тик истечения) начисляет `effect_value` зарядов рычага (с клампингом по максимуму).
- `SCORE_MULTIPLIER` — множитель очков; активные множители перемножаются в `get_active_effects()["score_multiplier"]`.
- `SPAWN_PIECE` — при активации и на каждом тике спавнит `effect_value` фишек в случайные пустые клетки (если пустых нет — ничего не делает).
- `CLEAR_COLOR` — цвет `effect_value` для будущей интеграции с матчами; отдаётся в `get_active_effects()["clear_colors"]`.

## 3. Менеджер осколков (`scripts/rules/rule_shard_manager.gd`)

Конструктор: `RuleShardManager.new(grid, gravity, run_state, event_rng)` — зависимости могут быть `null` (для эффектов без соответствующих данных), `event_rng` по умолчанию `EventRNG.new(0, 1)`. При создании загружается пул взрывов из `resources/explosions/*.tres` (`explosion_pool`).

Состояние:

- `active_shards: Array[ActiveShard]` — `ActiveShard` содержит `shard`, `remaining_turns`, `initial_turns`.
- `available_shards: Array[RuleShardResource]` — доступные для активации осколки (выдаются за этаж/награду).
- `explosion_pool: Array[ExplosionEffect]`.

Методы:

| Метод | Поведение |
|---|---|
| `add_shard(shard) -> bool` | добавить осколок в `available_shards` |
| `activate_shard(shard) -> bool` | активировать один осколок (то же, что `stack_shards([shard])`) |
| `stack_shards(shards) -> bool` | атомарно проверить наличие всех осколков в `available_shards` и лимит `MAX_ACTIVE_SHARDS = 4`, списать их, добавить в активные с `remaining_turns = max(1, base_duration / N)` и сразу применить эффект каждого |
| `tick_turn() -> Array[ExplosionResult]` | начислить `BONUS_CHARGE`, повторно применить активные `COLOR_TRANSFORM`/`SPAWN_PIECE`, уменьшить таймеры, взорвать дошедшие до 0 и вернуть результаты взрывов |
| `get_active_effects() -> Dictionary` | активные эффекты для интеграции: `gravity_overrides`, `color_transforms` (`Vector2i(from, to)`), `frozen_rows`, `bonus_charge_per_turn`, `score_multiplier`, `spawn_pieces_per_turn`, `clear_colors` |

Порядок в `tick_turn()`:

1. Эффекты активных осколков на начало тика: `BONUS_CHARGE` начисляет заряды, `COLOR_TRANSFORM` и `SPAWN_PIECE` применяются к полю. Если поле менялось — оно стабилизируется (гравитация → refill → каскады) и проверяется на наличие хода.
2. Все таймеры уменьшаются на 1. Осколки с `remaining_turns <= 0` убираются из `active_shards` (выжившие остаются).
3. Для каждого истёкшего осколка применяется взрыв; несколько взрывов за тик выполняются в порядке активации.

Заряды рычага: если передан `RunState`, единственным источником считается `RunState.gravity_charges`; иначе используется `GravityController.charges`. `RunState` и `GravityController` получили методы `drain_gravity_charges` / `add_charges` / `drain_charges` / `force_direction`.

## 4. Взрывы (`scripts/rules/explosion_effect.gd`, `explosion_result.gd`)

`ExplosionEffect extends Resource`: `id`, `display_name`, `description`, `explosion_type`, `weight`. Пул из 8 ресурсов в `resources/explosions/`:

| ID | Название | `ExplosionType` | Что делает (параметры — через `EventRNG`) |
|---|---|---|---|
| `color_swap` | Цветовой сдвиг | `COLOR_SWAP` | все фишки случайного присутствующего цвета → случайный другой цвет |
| `gravity_spin` | Кувырок гравитации | `GRAVITY_SPIN` | гравитация поворачивается на 90° по или против часовой |
| `line_clear` | Разлом | `LINE_CLEAR` | случайная строка или столбец очищается |
| `spawn_pieces` | Зарождение | `SPAWN_PIECES` | 2–3 новые фишки: сначала в случайные пустые клетки, при нехватке — в случайные занятые |
| `extend_shards` | Цепная реакция | `EXTEND_SHARDS` | всем выжившим активным осколкам +1 ход |
| `drain_charge` | Утечка заряда | `DRAIN_CHARGE` | −1 заряд рычага, если он есть (не ниже 0) |
| `upgrade_card` | Эволюция | `UPGRADE_CARD` | случайная улучшаемая карта колоды заменяется на усиленную (`RewardTable.upgraded_card_id`) |
| `shuffle_board` | Переполох | `SHUFFLE_BOARD` | поле заменяется новой играбельной раскладкой |

Гарантии взрыва:

- **Не убивает игрока:** менеджер не изменяет HP и не вызывает `apply_damage`.
- **Не вызывает soft-lock:** после взрыва, меняющего поле, выполняется стабилизация (компактизация в текущем направлении гравитации, refill, разрешение каскадов); затем `PuzzleStateValidator.has_valid_move()`. Если ходов нет, поле перемешивается в новую играбельную раскладку, а в `ExplosionResult` выставляются `soft_lock_prevented = true` и `board_shuffled = true`. Для взрывов, не меняющих поле, проверка также выполняется (мёртвое поле будет перемешано).
- `ExplosionResult`: `shard_id`, `explosion_id`, `explosion_name`, `description`, `explosion_type`, `applied`, `affected_cells`, `gravity_changed`, `charges_changed`, `cards_changed`, `turns_added`, `board_shuffled`, `soft_lock_prevented` — данные для всплывающего текста, тряски камеры и подсветки на этапе интеграции/UI.

## 5. Таблица осколков правил

Ресурсы в `resources/shards/*.tres` (9 штук, покрывают все 7 типов `ShardType`):

| ID | Название | Тип | Параметры | Ходов | Взрыв | Редкость |
|---|---|---|---|---|---|---|
| `shard_gravity_right` | Правый крен | `GRAVITY_OVERRIDE` | `RIGHT` | 2 | `gravity_spin` | 1 |
| `shard_gravity_left` | Левый крен | `GRAVITY_OVERRIDE` | `LEFT` | 2 | `gravity_spin` | 1 |
| `shard_color_bloom` | Цветочный перелив | `COLOR_TRANSFORM` | `RED → BLUE` | 3 | `color_swap` | 1 |
| `shard_frozen_row` | Мёрзлая линия | `FREEZE_ROW` | ряд `3` | 2 | `line_clear` | 2 |
| `shard_charge_flow` | Приток заряда | `BONUS_CHARGE` | `+1` | 3 | `extend_shards` | 2 |
| `shard_score_lens` | Двойная линза | `SCORE_MULTIPLIER` | `×2` | 2 | `upgrade_card` | 2 |
| `shard_piece_seed` | Семя фишки | `SPAWN_PIECE` | `1` | 2 | `spawn_pieces` | 1 |
| `shard_color_purge` | Жёлтая чистка | `CLEAR_COLOR` | `YELLOW` | 2 | `drain_charge` | 2 |
| `shard_score_prism` | Тройная призма | `SCORE_MULTIPLIER` | `×3` | 1 | `shuffle_board` | 3 |

## 6. Что пока не интегрировано (следующие этапы)

- Применение `frozen_rows`, `clear_colors`, `score_multiplier`, `gravity_overrides` в `GravityController`/`MatchThreeLogic`/подсчёте очков и блокировка ручного поворота при `GRAVITY_OVERRIDE`.
- `SideEffectResource` / `SideEffectManager` (слой 2) с отменой негативных эффектов при soft-lock.
- `DeckMutationResource` / `DeckMutationManager` (слой 3, без RNG, обнаружение, `discovered_mutations` в мете).
- `rule_journal.tscn` и визуальная обратная связь (HUD активных осколков с таймерами, вспышка активации, тряска камеры и всплывающий текст взрыва, подсветка изменённых клеток).
- Четвёртый тип награды «осколок правил» в `RewardTable` и выдача 1–2 осколков при переходе на этаж в `RunManager`.

## 7. Тесты этапа

- `tests/test_event_rng.gd` — детерминизм потока слоя 2, зависимость от seed/этажа, счётчик вызовов, границы `pick_index`.
- `tests/test_rule_shard_manager.gd` — полнота ресурсов (9 осколков, все 7 типов, 8 взрывов), активация и списание из `available_shards`, стек с уменьшением длительности и атомарностью, тики и истечение, все типы эффектов осколков, все 8 взрывов (включая случайный выбор из пула при `explosion_effect = null`), запрет soft-lock (в том числе на мёртвом поле) и сохранность HP.

## 8. Реализация этапов 2–4: побочные эффекты, мутации, журнал и интеграция

- **Побочные эффекты** (`scripts/rules/side_effect_resource.gd`, `side_effect_manager.gd`, `side_effect_result.gd`, 11 `.tres` в `resources/side_effects/`): `roll_side_effect(floor_number)` — взвешенный выбор через `EventRNG` с учётом `min_floor/max_floor` (1–3 только позитив/нейтрал, 4+ негатив, 7+ усиленный негатив с меньшим весом). `apply_side_effect(effect)` применяет эффект к стабильному полю/состоянию, при soft-lock откатывает снимок (сетка со статусами, направление гравитации, `RunState`, возврат очков), выбирает нейтральную замену и при необходимости перемешивает поле. Поддерживаются заморозка/блокировка клеток (статусы в `GridManager`), принудительный поворот гравитации, рокировка/спавн, заряды/карта/очки. Замороженные и заблокированные клетки — неподвижные препятствия для гравитации и обмена.
- **Скрытые мутации** (`deck_mutation_resource.gd`, `deck_mutation_manager.gd`, 8 `.tres` в `resources/mutations/`): детерминированный `recompute_active_mutations(deck)` / `recompute_from_ids(ids)` по количеству карт цвета; `get_active_effects()` и геттеры для гравитации/очков/заморозки/каскадов/спавна; `check_discovery(mutation, board_events)` и `record_observation(id, explicit)` (3 наблюдения или явное событие); `get_journal_entries()` скрывает необнаруженные под «???» с подсказкой. Мутации активны независимо от обнаружения.
- **Журнал** (`scenes/ui/rule_journal.tscn`, `rule_journal.gd`): активные осколки с таймерами, обнаруженные/необнаруженные мутации (имя/описание только для открытых), пул побочных эффектов с весами и диапазонами этажей без конкретных значений. Открывается кнопкой HUD или `J`.
- **Интеграция**:
  - `GravityController.rotate_gravity(bias_steps, free_rotation)` — смещение поворота от `GRAVITY_BIAS` и бесплатный поворот от реликвии «Свободный рычаг» (лимит `Main` — 1 поворот на этаж, реликвия/модификатор поднимают до 2 бесплатных, `RunState.free_rotations_remaining`); `main.gd` передаёт bias из `DeckMutationManager`.
  - `main.gd`: бонус очков `COLOR_SYNERGY`, заряд за каскад 2+ (`CASCADE_BONUS` + реликвия), спавн при матче (`SPAWN_ON_MATCH`), очистка цвета активным осколком `CLEAR_COLOR`, защита от заморозки (`FREEZE_RESISTANCE`), фиксация направления при `GRAVITY_OVERRIDE`.
  - Побочные эффекты вызываются на каждый матч после стабилизации каскада, чтобы проверка soft-lock работала на полном стабильном поле.
  - `RewardTable` добавляет четвёртый тип награды `SHARD` (не безопасный), `RunManager` выдаёт 1–2 осколка при входе на этаж и кладёт выбранный осколок в `RunState.shard_ids`.
  - Обнаружения и счётчики наблюдений переносятся в `RunResult` и `MetaProgression` (не в Run State).
- **Тесты:** `tests/test_side_effect_manager.gd`, `tests/test_deck_mutation_manager.gd`; проверки интеграции — `tests/run_scene_smoke.gd`.
