class_name FloorGenerator
extends RefCounted

const FloorSolvabilityValidator := preload("res://scripts/run/floor_solvability_validator.gd")

const BOSS_FLOOR_INTERVAL := 4
const FINAL_FLOOR := 12
const ELITE_TARGET_MULTIPLIER := 1.35
const BOSS_TARGET_MULTIPLIER := 1.35
const BOSS_TARGET_STEP := 0.15
const BASE_TARGET := 340
# Relief around the first shops; later acts keep the established curve.
const EARLY_TARGET_RELIEF := [20, 30, 80, 0, 90, 60, 30]
const TARGET_PER_FLOOR := 70
const TARGET_QUADRATIC := 20
const BASE_CLEAR_GOLD := 6
const CLEAR_GOLD_PER_FLOOR := 1
const ELITE_CLEAR_GOLD_BONUS := 20
const ELITE_CLEAR_GOLD_PER_FLOOR := 2
const BASE_TURNS := 5
const TURN_STEP_FLOORS := 2
const MODIFIER_POOL_LATE := 4
const MAX_LAYOUT_ATTEMPTS := 256
const MIN_MODIFIERS := 1
const MAX_MODIFIERS := 2

const MODIFIER_PATHS: Array[String] = [
	"res://resources/floor_modifiers/free_rotation.tres",
	"res://resources/floor_modifiers/cascade_charge.tres",
	"res://resources/floor_modifiers/small_board.tres",
	"res://resources/floor_modifiers/goal_red_30.tres",
	"res://resources/floor_modifiers/goal_yellow_30.tres",
	"res://resources/floor_modifiers/goal_blue_30.tres",
	"res://resources/floor_modifiers/goal_green_30.tres",
	"res://resources/floor_modifiers/goal_purple_30.tres",
	"res://resources/floor_modifiers/goal_orange_30.tres",
	"res://resources/floor_modifiers/gravity_starts_right.tres",
	"res://resources/floor_modifiers/gravity_starts_up.tres",
	"res://resources/floor_modifiers/gravity_starts_left.tres",
	"res://resources/floor_modifiers/bane_red.tres",
	"res://resources/floor_modifiers/bane_yellow.tres",
	"res://resources/floor_modifiers/bane_blue.tres",
	"res://resources/floor_modifiers/bane_purple.tres",
	"res://resources/floor_modifiers/bane_green.tres",
	"res://resources/floor_modifiers/bane_orange.tres",
	"res://resources/floor_modifiers/immovable_red.tres",
	"res://resources/floor_modifiers/immovable_blue.tres",
	"res://resources/floor_modifiers/immovable_green.tres",
	"res://resources/floor_modifiers/immovable_yellow.tres",
	"res://resources/floor_modifiers/immovable_purple.tres",
	"res://resources/floor_modifiers/block_lever.tres",
	"res://resources/floor_modifiers/min_group_four.tres",
	"res://resources/floor_modifiers/blessing_turn.tres",
	"res://resources/floor_modifiers/curse_turn.tres",
	"res://resources/floor_modifiers/curse_frozen_start.tres",
]

static var _modifier_cache: Dictionary = {}

var _modifier_pool: Array[FloorModifier] = []
var _reward_table: RewardTable


func _init(reward_table: RewardTable = null) -> void:
	_reward_table = reward_table if reward_table != null else RewardTable.new()
	_load_modifier_pool()


func generate(
	seed_value: int,
	floor_number: int,
	run_state: RunState,
	forced_floor_type: int = -1
) -> FloorData:
	assert(floor_number >= 1, "Floor number must be positive.")
	assert(run_state != null, "Floor generation requires RunState.")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, floor_number])
	var data := FloorData.new()
	data.seed_value = seed_value
	data.floor_number = floor_number
	var generated_type := _pick_floor_type(rng, floor_number)
	if forced_floor_type >= 0:
		data.floor_type = _floor_type_from_int(forced_floor_type)
	else:
		data.floor_type = generated_type
	data.modifiers = _prepare_modifiers(
		_pick_modifiers(rng, floor_number, run_state, data.floor_type, seed_value),
		floor_number
	)
	data.board_size = _board_size_from_modifiers(data.modifiers)
	if data.floor_type == FloorData.FloorType.BOSS:
		var boss := BossCatalog.pick_for_floor(seed_value, floor_number, run_state)
		data.boss_id = boss.get("id", &"")
		data.boss_name = str(boss.get("name", boss_name_for_floor(floor_number)))
		data.boss_mechanic = boss.get("mechanic", &"")
		data.boss_description = str(boss.get("description", ""))
		data.boss_color = int(boss.get("color", -1))
		data.boss_param = int(boss.get("param", 0))
		if data.boss_mechanic == BossCatalog.MECHANIC_FREEZE_ROW:
			data.boss_param = clampi(data.boss_param, 0, maxi(data.board_size.y - 1, 0))
	data.layout = _generate_layout(rng, data.board_size)
	data.special_cells = _generate_special_cells(seed_value, floor_number, data.board_size)
	data.initial_gravity_direction = _initial_gravity_direction(data.modifiers)
	var base_target := base_target_for_floor(floor_number)
	var target_multiplier := 1.0
	if data.floor_type == FloorData.FloorType.ELITE:
		target_multiplier = ELITE_TARGET_MULTIPLIER
	elif data.floor_type == FloorData.FloorType.BOSS:
		target_multiplier = boss_target_multiplier(floor_number)
	data.target_score = int(round(base_target * target_multiplier / 10.0)) * 10
	if data.board_size.x < GridManager.DEFAULT_SIZE.x or data.board_size.y < GridManager.DEFAULT_SIZE.y:
		data.target_score = int(round(float(data.target_score) * 0.9 / 10.0)) * 10
	if data.has_modifier(FloorModifier.EffectType.MIN_GROUP_FOUR):
		data.target_score = int(round(float(data.target_score) * 0.9 / 10.0)) * 10
	if data.boss_mechanic == BossCatalog.MECHANIC_MIN_GROUP_FOUR:
		data.target_score = int(round(float(data.target_score) * 0.8 / 10.0)) * 10
	if data.has_modifier(FloorModifier.EffectType.BANE_COLOR) \
			or data.boss_mechanic == BossCatalog.MECHANIC_BAN_COLOR:
		data.target_score = int(round(float(data.target_score) * 0.9 / 10.0)) * 10
	if data.boss_mechanic == BossCatalog.MECHANIC_TURN_TAX:
		data.target_score = int(round(float(data.target_score) * 0.85 / 10.0)) * 10
	if data.boss_mechanic == BossCatalog.MECHANIC_FREEZE_ROW \
			or data.boss_mechanic == BossCatalog.MECHANIC_FREEZE_CELLS:
		data.target_score = int(round(float(data.target_score) * 0.95 / 10.0)) * 10
	data.turn_limit = turn_limit_for_floor(floor_number)
	if data.boss_mechanic == BossCatalog.MECHANIC_TURN_TAX and data.boss_param > 0:
		data.turn_limit = maxi(data.turn_limit - data.boss_param, 2)
	data.reward_options = _reward_table.generate_options(
		rng,
		floor_number,
		data.floor_type,
		run_state
	)
	return data


func ensure_solvable_floor(data: FloorData, run_state: RunState) -> void:
	if data == null or run_state == null:
		return
	if FloorSolvabilityValidator.is_passable(
		data,
		run_state,
		data.target_score,
		data.turn_limit,
		data.seed_value
	):
		return
	var original_layout := data.layout.duplicate(true)
	for attempt in 24:
		var repair_rng := RandomNumberGenerator.new()
		repair_rng.seed = hash([data.seed_value, data.floor_number, "solvable", attempt])
		var rows := _build_match_free_rows(repair_rng, data.board_size)
		var probe_grid := GridManager.new(data.board_size)
		probe_grid.from_rows(rows)
		if not MatchThreeLogic.find_matches(probe_grid).is_empty():
			continue
		if not PuzzleStateValidator.has_valid_move(probe_grid):
			continue
		data.layout = rows
		if FloorSolvabilityValidator.is_passable(
			data,
			run_state,
			data.target_score,
			data.turn_limit,
			data.seed_value
		):
			return
	data.layout = original_layout


static func boss_name_for_floor(floor_number: int) -> String:
	match floor_number:
		4:
			return "СКУПЩИК ЦВЕТА"
		8:
			return "ЛЕДЯНОЙ ДИРЕКТОР"
		12:
			return "КОРОЛЬ БАЛАГАНА"
	return "ХОЗЯИН ЭТАЖА %d" % floor_number


static func modifier_by_id(modifier_id: StringName) -> FloorModifier:
	if _modifier_cache.is_empty():
		for path in MODIFIER_PATHS:
			var resource: Resource = load(path)
			if resource is FloorModifier:
				var modifier: FloorModifier = resource
				_modifier_cache[modifier.id] = modifier
	if _modifier_cache.has(modifier_id):
		return _modifier_cache[modifier_id]
	return null


static func clear_gold_base(floor_number: int, floor_type: FloorData.FloorType) -> int:
	var gold := BASE_CLEAR_GOLD + floor_number * CLEAR_GOLD_PER_FLOOR
	if floor_type == FloorData.FloorType.ELITE:
		gold += elite_clear_gold_bonus(floor_number)
	return gold


static func elite_clear_gold_bonus(floor_number: int) -> int:
	return ELITE_CLEAR_GOLD_BONUS + floor_number * ELITE_CLEAR_GOLD_PER_FLOOR


static func base_target_for_floor(floor_number: int) -> float:
	var steps := maxi(floor_number - 1, 0)
	var relief: int = EARLY_TARGET_RELIEF[steps] if steps < EARLY_TARGET_RELIEF.size() else 0
	return float(BASE_TARGET - relief) + float(steps) * float(TARGET_PER_FLOOR) \
		+ float(steps * steps) * float(TARGET_QUADRATIC)


static func boss_target_multiplier(floor_number: int) -> float:
	# Later acts test the completed build; endless keeps the final-act premium.
	var act_index := clampi((floor_number - 1) / BOSS_FLOOR_INTERVAL, 0, 2)
	return BOSS_TARGET_MULTIPLIER + float(act_index) * BOSS_TARGET_STEP


static func next_shop_floor(floor_number: int) -> int:
	var current := maxi(floor_number, 1)
	var offset := posmod(current, BOSS_FLOOR_INTERVAL)
	if offset == 0 or offset == BOSS_FLOOR_INTERVAL - 1:
		return current
	return current + (BOSS_FLOOR_INTERVAL - 1 - offset)


static func turn_limit_for_floor(floor_number: int) -> int:
	var turns := BASE_TURNS + maxi(floor_number - 1, 0) / TURN_STEP_FLOORS
	if floor_number in [2, 3, 5] or floor_number >= 8:
		turns += 1
	return turns


static func color_goal_bonus(floor_number: int) -> int:
	return 40 + 20 * maxi(floor_number, 1)


static func _prepare_modifiers(
	modifiers: Array[FloorModifier],
	floor_number: int
) -> Array[FloorModifier]:
	var prepared: Array[FloorModifier] = []
	for modifier in modifiers:
		if modifier.effect_type != FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
			prepared.append(modifier)
			continue
		var copy: Resource = modifier.duplicate(true)
		if copy is FloorModifier:
			var goal: FloorModifier = copy
			goal.description = "Соберите %d %s фишек за этаж: +%d очков" % [
				goal.effect_value,
				_color_plural_name(goal.color),
				color_goal_bonus(floor_number),
			]
			prepared.append(goal)
		else:
			prepared.append(modifier)
	return prepared


static func _color_plural_name(color: int) -> String:
	match color:
		GridManager.PieceType.RED:
			return "красных"
		GridManager.PieceType.BLUE:
			return "синих"
		GridManager.PieceType.GREEN:
			return "зелёных"
		GridManager.PieceType.YELLOW:
			return "жёлтых"
		GridManager.PieceType.PURPLE:
			return "фиолетовых"
		GridManager.PieceType.ORANGE:
			return "оранжевых"
	return "цветных"


static func _floor_type_from_int(value: int) -> FloorData.FloorType:
	match value:
		1:
			return FloorData.FloorType.ELITE
		2:
			return FloorData.FloorType.BOSS
		3:
			return FloorData.FloorType.SHOP
		4:
			return FloorData.FloorType.EVENT
	return FloorData.FloorType.NORMAL


func _load_modifier_pool() -> void:
	for path in MODIFIER_PATHS:
		var resource: Resource = load(path)
		if resource is FloorModifier:
			var modifier: FloorModifier = resource
			_modifier_pool.append(modifier)
		else:
			push_error("Failed to load floor modifier: %s" % path)


func _pick_floor_type(rng: RandomNumberGenerator, floor_number: int) -> FloorData.FloorType:
	if floor_number == 1:
		return FloorData.FloorType.NORMAL
	if floor_number % BOSS_FLOOR_INTERVAL == 0:
		return FloorData.FloorType.BOSS
	if rng.randf() < 0.25 and floor_number >= 3:
		return FloorData.FloorType.ELITE
	return FloorData.FloorType.NORMAL


func _pick_modifiers(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState,
	floor_type: FloorData.FloorType = FloorData.FloorType.NORMAL,
	seed_value: int = 0
) -> Array[FloorModifier]:
	var candidates: Array[FloorModifier] = []
	var act := (floor_number - 1) / 4 + 1
	var deck_colors := _deck_colors(run_state)
	var boss_mechanic: StringName = &""
	if floor_type == FloorData.FloorType.BOSS:
		boss_mechanic = BossCatalog.pick_for_floor(seed_value, floor_number, run_state).get("mechanic", &"")
	for modifier in _modifier_pool:
		if modifier.min_floor > floor_number or modifier.weight <= 0.0:
			continue
		if (act <= 2 or floor_type == FloorData.FloorType.NORMAL) and _is_rule_breaker(modifier):
			continue
		if _conflicts_with_boss(modifier, boss_mechanic):
			continue
		if not _modifier_matches_deck(modifier, deck_colors):
			continue
		candidates.append(modifier)
	var selected: Array[FloorModifier] = []
	if candidates.is_empty():
		return selected
	var target_count := MIN_MODIFIERS
	if floor_type == FloorData.FloorType.BOSS:
		target_count = MIN_MODIFIERS
	elif floor_type == FloorData.FloorType.ELITE and floor_number >= 3:
		target_count = MAX_MODIFIERS
	elif floor_number >= MODIFIER_POOL_LATE:
		target_count = MAX_MODIFIERS
	elif floor_number > 1:
		target_count = rng.randi_range(MIN_MODIFIERS, MAX_MODIFIERS)
	if floor_type == FloorData.FloorType.ELITE and floor_number >= 3:
		var curses: Array[FloorModifier] = []
		for modifier in candidates:
			if _is_curse_modifier(modifier) and _is_compatible_with_selected(modifier, selected):
				curses.append(modifier)
		if not curses.is_empty():
			selected.append(_pick_weighted_modifier(rng, curses))
	while selected.size() < target_count:
		var compatible: Array[FloorModifier] = []
		for modifier in candidates:
			if _is_compatible_with_selected(modifier, selected):
				compatible.append(modifier)
		if compatible.is_empty():
			break
		selected.append(_pick_weighted_modifier(rng, compatible))
	return selected


func _conflicts_with_boss(modifier: FloorModifier, mechanic: StringName) -> bool:
	if mechanic == &"":
		return false
	# Keep one main restriction, rather than randomly disabling both build tools.
	if _is_rule_breaker(modifier):
		return true
	if modifier.effect_type == FloorModifier.EffectType.TURN_MODIFIER \
			and modifier.effect_value < 0 and mechanic == BossCatalog.MECHANIC_TURN_TAX:
		return true
	if modifier.effect_type == FloorModifier.EffectType.START_FROZEN:
		return mechanic == BossCatalog.MECHANIC_FREEZE_ROW \
			or mechanic == BossCatalog.MECHANIC_FREEZE_CELLS
	return false


func _is_curse_modifier(modifier: FloorModifier) -> bool:
	if modifier == null:
		return false
	match modifier.effect_type:
		FloorModifier.EffectType.BANE_COLOR, FloorModifier.EffectType.BLOCK_LEVER, \
				FloorModifier.EffectType.MIN_GROUP_FOUR:
			return true
		FloorModifier.EffectType.TURN_MODIFIER:
			return modifier.effect_value < 0
	return false


func _is_compatible_with_selected(modifier: FloorModifier, selected: Array[FloorModifier]) -> bool:
	for chosen in selected:
		if chosen.id == modifier.id:
			return false
		if chosen.effect_type == FloorModifier.EffectType.START_GRAVITY_DIRECTION \
				and modifier.effect_type == FloorModifier.EffectType.START_GRAVITY_DIRECTION:
			return false
		if chosen.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL \
				and modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
			return false
		if chosen.effect_type == FloorModifier.EffectType.BOARD_SIZE \
				and modifier.effect_type == FloorModifier.EffectType.BOARD_SIZE:
			return false
		if chosen.effect_type == FloorModifier.EffectType.TURN_DAMAGE \
				and modifier.effect_type == FloorModifier.EffectType.TURN_DAMAGE:
			return false
		if chosen.effect_type == FloorModifier.EffectType.TURN_MODIFIER \
				and modifier.effect_type == FloorModifier.EffectType.TURN_MODIFIER:
			return false
		if chosen.effect_type == FloorModifier.EffectType.START_FROZEN \
				and modifier.effect_type == FloorModifier.EffectType.START_FROZEN:
			return false
		if _is_rule_breaker(chosen) and _is_rule_breaker(modifier):
			return false
		if _is_free_rotation_charge_pair(chosen, modifier):
			return false
	return true


func _deck_colors(run_state: RunState) -> Dictionary:
	var colors: Dictionary = {}
	if run_state == null:
		return colors
	for card_id in run_state.deck:
		var card := CardCatalog.get_card(card_id)
		if card != null and card.color != CardResource.ANY_COLOR:
			colors[card.color] = int(colors.get(card.color, 0)) + 1
	return colors


func _modifier_matches_deck(modifier: FloorModifier, deck_colors: Dictionary) -> bool:
	if modifier.effect_type == FloorModifier.EffectType.BANE_COLOR:
		if deck_colors.size() <= 1:
			return false
		return deck_colors.has(modifier.color) and _dominant_color(deck_colors) != modifier.color
	if modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL \
			or modifier.effect_type == FloorModifier.EffectType.IMMOVABLE_COLOR:
		return deck_colors.has(modifier.color)
	return true


static func _dominant_color(deck_colors: Dictionary) -> int:
	var best_color := -1
	var best_count := -1
	for color_key in deck_colors.keys():
		var count := int(deck_colors[color_key])
		if count > best_count:
			best_count = count
			best_color = int(color_key)
	return best_color


func _is_rule_breaker(modifier: FloorModifier) -> bool:
	if modifier == null:
		return false
	return modifier.effect_type == FloorModifier.EffectType.BANE_COLOR \
		or modifier.effect_type == FloorModifier.EffectType.BLOCK_LEVER \
		or modifier.effect_type == FloorModifier.EffectType.MIN_GROUP_FOUR


func _is_free_rotation_charge_pair(first: FloorModifier, second: FloorModifier) -> bool:
	var first_free := first.effect_type == FloorModifier.EffectType.FREE_ROTATION
	var second_free := second.effect_type == FloorModifier.EffectType.FREE_ROTATION
	var first_charge := first.effect_type == FloorModifier.EffectType.CASCADE_CHARGE_BONUS
	var second_charge := second.effect_type == FloorModifier.EffectType.CASCADE_CHARGE_BONUS
	return (first_free and second_charge) or (second_free and first_charge)


func _pick_weighted_modifier(
	rng: RandomNumberGenerator,
	candidates: Array[FloorModifier]
) -> FloorModifier:
	var total_weight := 0.0
	for modifier in candidates:
		total_weight += modifier.weight
	var roll := rng.randf() * total_weight
	var accumulated := 0.0
	for modifier in candidates:
		accumulated += modifier.weight
		if roll <= accumulated:
			return modifier
	return candidates[candidates.size() - 1]


func _board_size_from_modifiers(modifiers: Array[FloorModifier]) -> Vector2i:
	for modifier in modifiers:
		if modifier.effect_type == FloorModifier.EffectType.BOARD_SIZE and modifier.effect_value > 0:
			return Vector2i(modifier.effect_value, modifier.effect_value)
	return GridManager.DEFAULT_SIZE


func _initial_gravity_direction(modifiers: Array[FloorModifier]) -> GravityController.Direction:
	for modifier in modifiers:
		if modifier.effect_type == FloorModifier.EffectType.START_GRAVITY_DIRECTION:
			return _direction_from_value(modifier.effect_value)
	return GravityController.Direction.DOWN


func _direction_from_value(value: int) -> GravityController.Direction:
	match value:
		1:
			return GravityController.Direction.RIGHT
		2:
			return GravityController.Direction.UP
		3:
			return GravityController.Direction.LEFT
	return GravityController.Direction.DOWN


func _generate_special_cells(
	seed_value: int,
	floor_number: int,
	size: Vector2i
) -> Array[Dictionary]:
	var cell_rng := RandomNumberGenerator.new()
	cell_rng.seed = hash([seed_value, floor_number, "special_cells"])
	var counts: Array[Dictionary] = []
	counts.append({"kind": &"gold", "count": clampi(1 + floor_number / 4, 1, 3)})
	counts.append({
		"kind": &"bomb",
		"count": 1 if floor_number >= 3 and cell_rng.randf() < 0.5 else 0,
	})
	counts.append({
		"kind": &"rainbow",
		"count": 1 if floor_number >= 4 and cell_rng.randf() < 0.4 else 0,
	})
	counts.append({
		"kind": &"glass",
		"count": 1 if floor_number >= 2 and cell_rng.randf() < 0.5 else 0,
	})
	var candidates: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			candidates.append(Vector2i(x, y))
	var result: Array[Dictionary] = []
	for entry in counts:
		var remaining := int(entry.get("count", 0))
		for index in remaining:
			if candidates.is_empty():
				break
			var pick := cell_rng.randi_range(0, candidates.size() - 1)
			var cell := candidates[pick]
			candidates.remove_at(pick)
			result.append({
				"x": cell.x,
				"y": cell.y,
				"kind": str(entry.get("kind", "")),
			})
	return result


func _generate_layout(rng: RandomNumberGenerator, size: Vector2i) -> Array[PackedInt32Array]:
	for attempt in MAX_LAYOUT_ATTEMPTS:
		var rows := _build_match_free_rows(rng, size)
		var grid := GridManager.new(size)
		grid.from_rows(rows)
		if MatchThreeLogic.find_matches(grid).is_empty() and PuzzleStateValidator.has_valid_move(grid):
			return rows
	push_error("Failed to generate a playable layout for size %s." % size)
	return _build_match_free_rows(rng, size)


func _build_match_free_rows(rng: RandomNumberGenerator, size: Vector2i) -> Array[PackedInt32Array]:
	var rows: Array[PackedInt32Array] = []
	for y in size.y:
		var row := PackedInt32Array()
		row.resize(size.x)
		row.fill(GridManager.EMPTY)
		rows.append(row)
		for x in size.x:
			var allowed: Array[int] = []
			for piece_type in GridManager.PIECE_TYPES:
				if _placed_cluster_size(rows, size, Vector2i(x, y), piece_type) < MatchThreeLogic.MIN_MATCH_LENGTH:
					allowed.append(piece_type)
			if allowed.is_empty():
				allowed = GridManager.PIECE_TYPES.duplicate()
			var allowed_index := rng.randi_range(0, allowed.size() - 1)
			rows[y][x] = allowed[allowed_index]
	return rows


func _placed_cluster_size(
	rows: Array[PackedInt32Array],
	size: Vector2i,
	start: Vector2i,
	piece_type: int
) -> int:
	var visited: Dictionary = {start: true}
	var stack: Array[Vector2i] = [start]
	var count := 0
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		count += 1
		if count >= MatchThreeLogic.MIN_MATCH_LENGTH:
			return count
		for offset in MatchThreeLogic.NEIGHBOR_OFFSETS:
			var neighbor := cell + offset
			if neighbor.x < 0 or neighbor.x >= size.x or neighbor.y < 0 or neighbor.y > start.y:
				continue
			if neighbor.y == start.y and neighbor.x >= start.x:
				continue
			if visited.has(neighbor):
				continue
			if rows[neighbor.y][neighbor.x] != piece_type:
				continue
			visited[neighbor] = true
			stack.append(neighbor)
	return count
