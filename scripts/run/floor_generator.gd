class_name FloorGenerator
extends RefCounted

const BOSS_FLOOR_INTERVAL := 4
const FINAL_FLOOR := 12
const ELITE_TARGET_MULTIPLIER := 1.12
const BOSS_TARGET_MULTIPLIER := 1.2
const BASE_TARGET := 240
const TARGET_PER_FLOOR := 125
const TARGET_QUADRATIC := 44
const BASE_TURNS := 3
const TURN_STEP_FLOORS := 2
const MODIFIER_POOL_LATE := 4
const MAX_LAYOUT_ATTEMPTS := 256
const MIN_MODIFIERS := 1
const MAX_MODIFIERS := 2

const MODIFIER_PATHS: Array[String] = [
	"res://resources/floor_modifiers/free_rotation.tres",
	"res://resources/floor_modifiers/immovable_red.tres",
	"res://resources/floor_modifiers/cascade_charge.tres",
	"res://resources/floor_modifiers/small_board.tres",
	"res://resources/floor_modifiers/goal_red_30.tres",
	"res://resources/floor_modifiers/goal_yellow_30.tres",
	"res://resources/floor_modifiers/gravity_starts_right.tres",
	"res://resources/floor_modifiers/gravity_starts_up.tres",
	"res://resources/floor_modifiers/gravity_starts_left.tres",
	"res://resources/floor_modifiers/bane_red.tres",
	"res://resources/floor_modifiers/bane_yellow.tres",
	"res://resources/floor_modifiers/bane_blue.tres",
	"res://resources/floor_modifiers/bane_purple.tres",
	"res://resources/floor_modifiers/block_lever.tres",
	"res://resources/floor_modifiers/min_group_four.tres",
]

var _modifier_pool: Array[FloorModifier] = []
var _reward_table: RewardTable


func _init(reward_table: RewardTable = null) -> void:
	_reward_table = reward_table if reward_table != null else RewardTable.new()
	_load_modifier_pool()


func generate(seed_value: int, floor_number: int, run_state: RunState) -> FloorData:
	assert(floor_number >= 1, "Floor number must be positive.")
	assert(run_state != null, "Floor generation requires RunState.")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, floor_number])
	var data := FloorData.new()
	data.seed_value = seed_value
	data.floor_number = floor_number
	data.floor_type = _pick_floor_type(rng, floor_number)
	data.modifiers = _pick_modifiers(rng, floor_number)
	data.board_size = _board_size_from_modifiers(data.modifiers)
	data.layout = _generate_layout(rng, data.board_size)
	data.initial_gravity_direction = _initial_gravity_direction(data.modifiers)
	var base_target := base_target_for_floor(floor_number)
	var target_multiplier := 1.0
	if data.floor_type == FloorData.FloorType.ELITE:
		target_multiplier = ELITE_TARGET_MULTIPLIER
	elif data.floor_type == FloorData.FloorType.BOSS:
		target_multiplier = BOSS_TARGET_MULTIPLIER
	data.target_score = int(round(base_target * target_multiplier / 10.0)) * 10
	data.turn_limit = turn_limit_for_floor(floor_number)
	data.reward_options = _reward_table.generate_options(
		rng,
		floor_number,
		data.floor_type,
		run_state
	)
	return data


static func base_target_for_floor(floor_number: int) -> float:
	var steps := maxi(floor_number - 1, 0)
	return float(BASE_TARGET) + float(steps) * float(TARGET_PER_FLOOR) \
		+ float(steps * steps) * float(TARGET_QUADRATIC)


static func turn_limit_for_floor(floor_number: int) -> int:
	return BASE_TURNS + maxi(floor_number - 1, 0) / TURN_STEP_FLOORS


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
	if rng.randf() < 0.25:
		return FloorData.FloorType.ELITE
	return FloorData.FloorType.NORMAL


func _pick_modifiers(rng: RandomNumberGenerator, floor_number: int) -> Array[FloorModifier]:
	var candidates: Array[FloorModifier] = []
	var act := (floor_number - 1) / 4 + 1
	for modifier in _modifier_pool:
		if modifier.min_floor > floor_number or modifier.weight <= 0.0:
			continue
		if act == 1 and _is_rule_breaker(modifier):
			continue
		candidates.append(modifier)
	var selected: Array[FloorModifier] = []
	if candidates.is_empty():
		return selected
	var target_count := MIN_MODIFIERS
	if floor_number >= MODIFIER_POOL_LATE:
		target_count = MAX_MODIFIERS
	elif floor_number > 1:
		target_count = rng.randi_range(MIN_MODIFIERS, MAX_MODIFIERS)
	for pick_index in target_count:
		var compatible: Array[FloorModifier] = []
		for modifier in candidates:
			if _is_compatible_with_selected(modifier, selected):
				compatible.append(modifier)
		if compatible.is_empty():
			break
		selected.append(_pick_weighted_modifier(rng, compatible))
	return selected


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
		if _is_rule_breaker(chosen) and _is_rule_breaker(modifier):
			return false
		if _is_free_rotation_charge_pair(chosen, modifier):
			return false
	return true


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
