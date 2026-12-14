class_name RuleShardManager
extends RefCounted

const DEFAULT_EXPLOSION_PATHS: Array[String] = [
	"res://resources/explosions/color_swap.tres",
	"res://resources/explosions/gravity_spin.tres",
	"res://resources/explosions/line_clear.tres",
	"res://resources/explosions/spawn_pieces.tres",
	"res://resources/explosions/extend_shards.tres",
	"res://resources/explosions/drain_charge.tres",
	"res://resources/explosions/upgrade_card.tres",
	"res://resources/explosions/shuffle_board.tres",
]

const DEFAULT_SHARD_PATHS: Array[String] = [
	"res://resources/shards/shard_gravity_right.tres",
	"res://resources/shards/shard_gravity_left.tres",
	"res://resources/shards/shard_color_bloom.tres",
	"res://resources/shards/shard_frozen_row.tres",
	"res://resources/shards/shard_charge_flow.tres",
	"res://resources/shards/shard_score_lens.tres",
	"res://resources/shards/shard_piece_seed.tres",
	"res://resources/shards/shard_color_purge.tres",
	"res://resources/shards/shard_score_prism.tres",
]

const MAX_LAYOUT_ATTEMPTS := 128
const MAX_ACTIVE_SHARDS := 4

class ActiveShard extends RefCounted:
	var shard: RuleShardResource
	var remaining_turns: int
	var initial_turns: int

	func _init(p_shard: RuleShardResource, p_turns: int) -> void:
		shard = p_shard
		remaining_turns = p_turns
		initial_turns = p_turns

var active_shards: Array[ActiveShard] = []
var available_shards: Array[RuleShardResource] = []
var explosion_pool: Array[ExplosionEffect] = []

var _grid: GridManager
var _gravity: GravityController
var _run_state: RunState
var _event_rng: EventRNG
var _logic: MatchThreeLogic


func _init(
	grid: GridManager = null,
	gravity: GravityController = null,
	run_state: RunState = null,
	event_rng: EventRNG = null
) -> void:
	_grid = grid
	_gravity = gravity
	_run_state = run_state
	_event_rng = event_rng if event_rng != null else EventRNG.new(0, 1)
	_logic = MatchThreeLogic.new(_event_rng.get_rng())
	_load_explosion_pool()


func add_shard(shard: RuleShardResource) -> bool:
	if shard == null:
		return false
	available_shards.append(shard)
	return true


func activate_shard(shard: RuleShardResource) -> bool:
	var shards: Array[RuleShardResource] = [shard]
	return stack_shards(shards)


func stack_shards(shards: Array[RuleShardResource]) -> bool:
	if shards.is_empty():
		return false
	if active_shards.size() + shards.size() > MAX_ACTIVE_SHARDS:
		return false
	for shard in shards:
		if shard == null or shard.duration_turns <= 0:
			return false
	var used_indices: Array[int] = []
	for shard in shards:
		var available_index := _find_available_index(shard, used_indices)
		if available_index < 0:
			return false
		used_indices.append(available_index)
	var sorted_indices := used_indices.duplicate()
	sorted_indices.sort()
	for position in range(sorted_indices.size() - 1, -1, -1):
		available_shards.remove_at(sorted_indices[position])
	var stack_size := shards.size()
	for shard in shards:
		var turns := maxi(1, shard.duration_turns / stack_size)
		active_shards.append(ActiveShard.new(shard, turns))
		_apply_activation_effect(shard)
	return true


func tick_turn() -> Array[ExplosionResult]:
	var results: Array[ExplosionResult] = []
	if active_shards.is_empty():
		return results
	var board_mutated := false
	for active in active_shards:
		var shard := active.shard
		match shard.shard_type:
			RuleShardResource.ShardType.BONUS_CHARGE:
				_grant_charges(maxi(shard.effect_value, 0))
			RuleShardResource.ShardType.COLOR_TRANSFORM:
				if not _transform_color(shard.effect_value, shard.secondary_value).is_empty():
					board_mutated = true
			RuleShardResource.ShardType.SPAWN_PIECE:
				if _spawn_in_empty_cells(maxi(shard.effect_value, 1)) > 0:
					board_mutated = true
	if board_mutated:
		_stabilize_board()
		_ensure_playable_board()
	var surviving: Array[ActiveShard] = []
	var expiring: Array[ActiveShard] = []
	for active in active_shards:
		active.remaining_turns -= 1
		if active.remaining_turns <= 0:
			expiring.append(active)
		else:
			surviving.append(active)
	active_shards = surviving
	for active in expiring:
		results.append(_explode(active.shard))
	return results


func get_active_effects() -> Dictionary:
	var gravity_overrides: Array[int] = []
	var color_transforms: Array[Vector2i] = []
	var frozen_rows: Array[int] = []
	var clear_colors: Array[int] = []
	var bonus_charge_per_turn := 0
	var score_multiplier := 1
	var spawn_pieces_per_turn := 0
	for active in active_shards:
		var shard := active.shard
		match shard.shard_type:
			RuleShardResource.ShardType.GRAVITY_OVERRIDE:
				gravity_overrides.append(shard.effect_value)
			RuleShardResource.ShardType.COLOR_TRANSFORM:
				color_transforms.append(Vector2i(shard.effect_value, shard.secondary_value))
			RuleShardResource.ShardType.FREEZE_ROW:
				frozen_rows.append(shard.effect_value)
			RuleShardResource.ShardType.BONUS_CHARGE:
				bonus_charge_per_turn += maxi(shard.effect_value, 0)
			RuleShardResource.ShardType.SCORE_MULTIPLIER:
				if shard.effect_value > 0:
					score_multiplier *= shard.effect_value
			RuleShardResource.ShardType.SPAWN_PIECE:
				spawn_pieces_per_turn += maxi(shard.effect_value, 1)
			RuleShardResource.ShardType.CLEAR_COLOR:
				clear_colors.append(shard.effect_value)
	return {
		"gravity_overrides": gravity_overrides,
		"color_transforms": color_transforms,
		"frozen_rows": frozen_rows,
		"bonus_charge_per_turn": bonus_charge_per_turn,
		"score_multiplier": score_multiplier,
		"spawn_pieces_per_turn": spawn_pieces_per_turn,
		"clear_colors": clear_colors,
	}


func snapshot_state() -> Dictionary:
	var available_ids: Array[StringName] = []
	for shard in available_shards:
		if shard != null:
			available_ids.append(shard.id)
	var active_data: Array[Dictionary] = []
	for active in active_shards:
		active_data.append({
			"id": active.shard.id,
			"remaining": active.remaining_turns,
			"initial": active.initial_turns,
		})
	return {"available": available_ids, "active": active_data}


func restore_state(data: Dictionary) -> bool:
	var catalog := _build_shard_catalog()
	available_shards = []
	active_shards = []
	var available_value: Variant = data.get("available", [])
	if available_value is Array:
		var available_data: Array = available_value
		for entry in available_data:
			var shard_id := StringName(str(entry))
			if catalog.has(shard_id):
				var shard: RuleShardResource = catalog[shard_id]
				available_shards.append(shard)
	var active_value: Variant = data.get("active", [])
	if active_value is Array:
		var active_data: Array = active_value
		for entry in active_data:
			if not entry is Dictionary:
				continue
			var active_entry: Dictionary = entry
			var shard_id := StringName(str(active_entry.get("id", "")))
			if not catalog.has(shard_id):
				continue
			var shard: RuleShardResource = catalog[shard_id]
			var active := ActiveShard.new(shard, maxi(int(active_entry.get("remaining", 1)), 1))
			active.initial_turns = maxi(int(active_entry.get("initial", active.remaining_turns)), 1)
			active_shards.append(active)
	return true


func _build_shard_catalog() -> Dictionary:
	var catalog: Dictionary = {}
	for path in DEFAULT_SHARD_PATHS:
		var resource: Resource = load(path)
		if resource is RuleShardResource:
			var shard: RuleShardResource = resource
			catalog[shard.id] = shard
	return catalog


func _load_explosion_pool() -> void:
	for path in DEFAULT_EXPLOSION_PATHS:
		var resource: Resource = load(path)
		if resource is ExplosionEffect:
			var effect: ExplosionEffect = resource
			explosion_pool.append(effect)
		else:
			push_error("Failed to load explosion effect: %s" % path)


func _find_available_index(shard: RuleShardResource, used_indices: Array[int]) -> int:
	for index in available_shards.size():
		if used_indices.has(index):
			continue
		var candidate := available_shards[index]
		if candidate == shard or (candidate != null and candidate.id == shard.id):
			return index
	return -1


func _apply_activation_effect(shard: RuleShardResource) -> void:
	match shard.shard_type:
		RuleShardResource.ShardType.GRAVITY_OVERRIDE:
			_force_gravity(_direction_from_value(shard.effect_value))
		RuleShardResource.ShardType.COLOR_TRANSFORM:
			_transform_color(shard.effect_value, shard.secondary_value)
		RuleShardResource.ShardType.SPAWN_PIECE:
			_spawn_in_empty_cells(maxi(shard.effect_value, 1))


func _explode(shard: RuleShardResource) -> ExplosionResult:
	var result := ExplosionResult.new()
	result.shard_id = shard.id
	var effect := shard.explosion_effect
	if effect == null:
		effect = _pick_random_explosion()
	if effect == null:
		result.explosion_name = "Пустой взрыв"
		result.description = "Пул взрывов пуст."
		return result
	result.explosion_id = effect.id
	result.explosion_name = effect.display_name
	result.description = effect.description
	result.explosion_type = effect.explosion_type
	result.applied = true
	var board_mutated := _apply_explosion(effect, result)
	if _grid != null:
		if board_mutated:
			_stabilize_board()
		if _ensure_playable_board():
			result.soft_lock_prevented = true
			result.board_shuffled = true
	return result


func _apply_explosion(effect: ExplosionEffect, result: ExplosionResult) -> bool:
	match effect.explosion_type:
		ExplosionEffect.ExplosionType.COLOR_SWAP:
			return _explosion_color_swap(result)
		ExplosionEffect.ExplosionType.GRAVITY_SPIN:
			_explosion_gravity_spin(result)
		ExplosionEffect.ExplosionType.LINE_CLEAR:
			return _explosion_line_clear(result)
		ExplosionEffect.ExplosionType.SPAWN_PIECES:
			return _explosion_spawn_pieces(result)
		ExplosionEffect.ExplosionType.EXTEND_SHARDS:
			_explosion_extend_shards(result)
		ExplosionEffect.ExplosionType.DRAIN_CHARGE:
			_explosion_drain_charge(result)
		ExplosionEffect.ExplosionType.UPGRADE_CARD:
			_explosion_upgrade_card(result)
		ExplosionEffect.ExplosionType.SHUFFLE_BOARD:
			return _explosion_shuffle_board(result)
	return false


func _explosion_color_swap(result: ExplosionResult) -> bool:
	if _grid == null:
		return false
	var present_colors: Array[int] = []
	for piece_type in GridManager.PIECE_TYPES:
		if _has_color(piece_type):
			present_colors.append(piece_type)
	if present_colors.is_empty():
		return false
	var source_index := _event_rng.pick_index(present_colors.size())
	var source_color := present_colors[source_index]
	var target_colors: Array[int] = []
	for piece_type in GridManager.PIECE_TYPES:
		if piece_type != source_color:
			target_colors.append(piece_type)
	var target_index := _event_rng.pick_index(target_colors.size())
	var target_color := target_colors[target_index]
	var changed := _transform_color(source_color, target_color)
	result.affected_cells.append_array(changed)
	return not changed.is_empty()


func _explosion_gravity_spin(result: ExplosionResult) -> void:
	if _gravity == null:
		return
	var step := -1
	if _event_rng.randi_range(0, 1) == 0:
		step = 1
	var next_direction := _shift_direction(_gravity.current_dir, step)
	if next_direction == _gravity.current_dir:
		return
	_gravity.force_direction(next_direction)
	result.gravity_changed = true


func _explosion_line_clear(result: ExplosionResult) -> bool:
	if _grid == null:
		return false
	var cells: Array[Vector2i] = []
	if _event_rng.randi_range(0, 1) == 0:
		var row := _event_rng.randi_range(0, _grid.height - 1)
		for x in _grid.width:
			cells.append(Vector2i(x, row))
	else:
		var column := _event_rng.randi_range(0, _grid.width - 1)
		for y in _grid.height:
			cells.append(Vector2i(column, y))
	for cell in cells:
		_grid.set_piece(cell, GridManager.EMPTY)
	result.affected_cells.append_array(cells)
	return not cells.is_empty()


func _explosion_spawn_pieces(result: ExplosionResult) -> bool:
	if _grid == null:
		return false
	var count := _event_rng.randi_range(2, 3)
	var spawned := _spawn_in_random_cells(count)
	result.affected_cells.append_array(spawned)
	return not spawned.is_empty()


func _explosion_extend_shards(result: ExplosionResult) -> void:
	for active in active_shards:
		active.remaining_turns += 1
	result.turns_added = 1


func _explosion_drain_charge(result: ExplosionResult) -> void:
	result.charges_changed = -_drain_charge(1)


func _explosion_upgrade_card(result: ExplosionResult) -> void:
	if _run_state == null:
		return
	var eligible_indices: Array[int] = []
	for index in _run_state.deck.size():
		if RewardTable.upgraded_card_id(_run_state.deck[index]) != &"":
			eligible_indices.append(index)
	if eligible_indices.is_empty():
		return
	var pick := _event_rng.pick_index(eligible_indices.size())
	var deck_index := eligible_indices[pick]
	_run_state.deck[deck_index] = RewardTable.upgraded_card_id(_run_state.deck[deck_index])
	result.cards_changed = 1


func _explosion_shuffle_board(result: ExplosionResult) -> bool:
	if _grid == null:
		return false
	var replacement := _generate_playable_grid(Vector2i(_grid.width, _grid.height))
	if replacement == null:
		return false
	_grid.from_rows(replacement.to_rows())
	result.board_shuffled = true
	return true


func _transform_color(source_color: int, target_color: int) -> Array[Vector2i]:
	var changed: Array[Vector2i] = []
	if _grid == null or source_color == target_color:
		return changed
	if not GridManager.PIECE_TYPES.has(source_color) or not GridManager.PIECE_TYPES.has(target_color):
		return changed
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			if _grid.get_piece(cell) == source_color:
				_grid.set_piece(cell, target_color)
				changed.append(cell)
	return changed


func _has_color(piece_type: int) -> bool:
	for y in _grid.height:
		for x in _grid.width:
			if _grid.get_piece(Vector2i(x, y)) == piece_type:
				return true
	return false


func _spawn_in_empty_cells(count: int) -> int:
	if _grid == null or count <= 0:
		return 0
	var empty_cells := _grid.get_empty_cells()
	var spawned := 0
	for spawn_index in count:
		if empty_cells.is_empty():
			break
		var pick := _event_rng.randi_range(0, empty_cells.size() - 1)
		var cell := empty_cells[pick]
		empty_cells.remove_at(pick)
		var type_index := _event_rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)
		_grid.set_piece(cell, GridManager.PIECE_TYPES[type_index])
		spawned += 1
	return spawned


func _spawn_in_random_cells(count: int) -> Array[Vector2i]:
	var spawned: Array[Vector2i] = []
	if _grid == null or count <= 0:
		return spawned
	var targets: Array[Vector2i] = []
	var empty_cells := _grid.get_empty_cells()
	while targets.size() < count and not empty_cells.is_empty():
		var pick := _event_rng.randi_range(0, empty_cells.size() - 1)
		targets.append(empty_cells[pick])
		empty_cells.remove_at(pick)
	if targets.size() < count:
		var occupied: Array[Vector2i] = []
		for y in _grid.height:
			for x in _grid.width:
				var cell := Vector2i(x, y)
				if not _grid.is_empty(cell) and not targets.has(cell):
					occupied.append(cell)
		while targets.size() < count and not occupied.is_empty():
			var pick := _event_rng.randi_range(0, occupied.size() - 1)
			targets.append(occupied[pick])
			occupied.remove_at(pick)
	for target in targets:
		var type_index := _event_rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)
		_grid.set_piece(target, GridManager.PIECE_TYPES[type_index])
		spawned.append(target)
	return spawned


func _stabilize_board() -> void:
	if _grid == null:
		return
	var gravity_vector := _gravity_vector()
	if not _grid.get_empty_cells().is_empty():
		GravityController.compact_grid(_grid, gravity_vector)
		_logic.refill(_grid)
	_logic.resolve_cascades(_grid, gravity_vector)


func _ensure_playable_board() -> bool:
	if _grid == null:
		return false
	if PuzzleStateValidator.has_valid_move(_grid):
		return false
	var replacement := _generate_playable_grid(Vector2i(_grid.width, _grid.height))
	if replacement == null:
		push_error("Failed to generate a playable board after shard explosion.")
		return false
	_grid.from_rows(replacement.to_rows())
	return true


func _generate_playable_grid(size: Vector2i) -> GridManager:
	var gravity_vector := GravityController.vector_for_direction(GravityController.Direction.DOWN)
	for attempt in MAX_LAYOUT_ATTEMPTS:
		var candidate := GridManager.new(size)
		_logic.refill(candidate)
		_logic.resolve_cascades(candidate, gravity_vector)
		if PuzzleStateValidator.has_valid_move(candidate):
			return candidate
	return null


func _gravity_vector() -> Vector2i:
	if _gravity != null:
		return _gravity.get_gravity_vector()
	return GravityController.vector_for_direction(GravityController.Direction.DOWN)


func _force_gravity(direction: GravityController.Direction) -> void:
	if _gravity != null:
		_gravity.force_direction(direction)


func _grant_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	if _run_state != null:
		return _run_state.add_gravity_charges(amount)
	if _gravity != null:
		return _gravity.add_charges(amount)
	return 0


func _drain_charge(amount: int) -> int:
	if amount <= 0:
		return 0
	if _run_state != null:
		return _run_state.drain_gravity_charges(amount)
	if _gravity != null:
		return _gravity.drain_charges(amount)
	return 0


func _pick_random_explosion() -> ExplosionEffect:
	if explosion_pool.is_empty():
		return null
	var total_weight := 0.0
	for effect in explosion_pool:
		total_weight += maxf(effect.weight, 0.0)
	if total_weight <= 0.0:
		return explosion_pool[0]
	var roll := _event_rng.randf() * total_weight
	var accumulated := 0.0
	for effect in explosion_pool:
		accumulated += maxf(effect.weight, 0.0)
		if roll <= accumulated:
			return effect
	return explosion_pool[explosion_pool.size() - 1]


func _shift_direction(
	direction: GravityController.Direction,
	step: int
) -> GravityController.Direction:
	var direction_value := int(direction)
	direction_value = posmod(direction_value + step, 4)
	return _direction_from_value(direction_value)


func _direction_from_value(value: int) -> GravityController.Direction:
	match posmod(value, 4):
		0:
			return GravityController.Direction.DOWN
		1:
			return GravityController.Direction.RIGHT
		2:
			return GravityController.Direction.UP
		3:
			return GravityController.Direction.LEFT
	return GravityController.Direction.DOWN
