class_name SideEffectManager
extends RefCounted

const DEFAULT_PATHS: Array[String] = [
	"res://resources/side_effects/positive_charge.tres",
	"res://resources/side_effects/positive_card.tres",
	"res://resources/side_effects/positive_score.tres",
	"res://resources/side_effects/negative_freeze.tres",
	"res://resources/side_effects/negative_gravity.tres",
	"res://resources/side_effects/negative_block.tres",
	"res://resources/side_effects/negative_deep_freeze.tres",
	"res://resources/side_effects/negative_gravity_flip.tres",
	"res://resources/side_effects/negative_block_two.tres",
	"res://resources/side_effects/neutral_shuffle.tres",
	"res://resources/side_effects/neutral_spawn.tres",
]

const MAX_LAYOUT_ATTEMPTS := 64

var effects: Array[SideEffectResource] = []

var _grid: GridManager
var _gravity: GravityController
var _run_state: RunState
var _event_rng: EventRNG
var _score_callback: Callable
var _mutation_manager: DeckMutationManager


func _init(
	grid: GridManager = null,
	gravity: GravityController = null,
	run_state: RunState = null,
	event_rng: EventRNG = null,
	score_callback: Callable = Callable(),
	mutation_manager: DeckMutationManager = null
) -> void:
	_grid = grid
	_gravity = gravity
	_run_state = run_state
	_event_rng = event_rng if event_rng != null else EventRNG.new(0, 1)
	_score_callback = score_callback
	_mutation_manager = mutation_manager
	_load_effects()


func roll_side_effect(floor_number: int) -> SideEffectResource:
	var candidates: Array[SideEffectResource] = []
	for effect in effects:
		if floor_number < effect.min_floor or floor_number > effect.max_floor:
			continue
		if effect.weight <= 0.0:
			continue
		candidates.append(effect)
	if candidates.is_empty():
		return null
	var total_weight := 0.0
	for effect in candidates:
		total_weight += effect.weight
	var roll := _event_rng.randf() * total_weight
	var accumulated := 0.0
	for effect in candidates:
		accumulated += effect.weight
		if roll <= accumulated:
			return effect
	return candidates[candidates.size() - 1]


func apply_side_effect(effect: SideEffectResource) -> SideEffectResult:
	var result := SideEffectResult.new()
	if effect == null:
		return result
	_fill_identity(result, effect)
	result.applied = true
	var snapshot := _capture_snapshot()
	_apply_effect(effect, result)
	if _grid == null or PuzzleStateValidator.has_valid_move(_grid):
		return result
	_rollback(snapshot, result)
	result.cancelled = true
	result.applied = false
	var fallback := _pick_fallback_neutral(effect)
	if fallback != null:
		_clear_changes(result)
		_fill_identity(result, fallback)
		result.replacement_id = fallback.id
		result.applied = true
		_apply_effect(fallback, result)
	if _grid != null and not PuzzleStateValidator.has_valid_move(_grid):
		_replace_with_playable_board()
		result.soft_lock_shuffled = true
	return result


func get_pool_summary() -> Array[Dictionary]:
	var summary: Array[Dictionary] = []
	for effect in effects:
		summary.append({
			"id": String(effect.id),
			"display_name": effect.display_name,
			"description": effect.description,
			"type": effect.side_effect_type,
			"weight": effect.weight,
			"min_floor": effect.min_floor,
			"max_floor": effect.max_floor,
		})
	return summary


func _load_effects() -> void:
	for path in DEFAULT_PATHS:
		var resource: Resource = load(path)
		if resource is SideEffectResource:
			var effect: SideEffectResource = resource
			effects.append(effect)
		else:
			push_error("Failed to load side effect: %s" % path)


func _fill_identity(result: SideEffectResult, effect: SideEffectResource) -> void:
	result.effect_id = effect.id
	result.effect_name = effect.display_name
	result.description = effect.description
	result.effect_type = effect.side_effect_type


func _clear_changes(result: SideEffectResult) -> void:
	result.affected_cells.clear()
	result.status_cells.clear()
	result.charges_changed = 0
	result.score_changed = 0
	result.cards_changed = 0
	result.gravity_changed = false
	result.replacement_id = &""
	result.soft_lock_shuffled = false


func _apply_effect(effect: SideEffectResource, result: SideEffectResult) -> void:
	match effect.side_effect_type:
		SideEffectResource.SideEffectType.POSITIVE_CHARGE:
			result.charges_changed = _grant_charges(maxi(effect.value, 0))
		SideEffectResource.SideEffectType.POSITIVE_CARD:
			result.cards_changed = _grant_card()
		SideEffectResource.SideEffectType.POSITIVE_SCORE:
			result.score_changed = maxi(effect.value, 0)
			_add_score(result.score_changed)
		SideEffectResource.SideEffectType.NEGATIVE_FREEZE:
			_apply_freeze(effect, result)
		SideEffectResource.SideEffectType.NEGATIVE_GRAVITY:
			_apply_forced_gravity(effect, result)
		SideEffectResource.SideEffectType.NEGATIVE_BLOCK:
			_apply_block(effect, result)
		SideEffectResource.SideEffectType.NEUTRAL_SHUFFLE:
			_apply_shuffle(result)
		SideEffectResource.SideEffectType.NEUTRAL_SPAWN:
			_apply_spawn(result)


func _grant_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	if _run_state != null:
		return _run_state.add_gravity_charges(amount)
	if _gravity != null:
		return _gravity.add_charges(amount)
	return 0


func _grant_card() -> int:
	if _run_state == null:
		return 0
	var card_ids := CardCatalog.get_card_ids()
	if card_ids.is_empty():
		return 0
	var index := _event_rng.pick_index(card_ids.size())
	return 1 if _run_state.add_card(card_ids[index]) else 0


func _add_score(points: int) -> void:
	if points == 0 or not _score_callback.is_valid():
		return
	_score_callback.call(points)


func _apply_freeze(effect: SideEffectResource, result: SideEffectResult) -> void:
	if _grid == null:
		return
	var candidates: Array[Vector2i] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			var piece_type := _grid.get_piece(cell)
			if piece_type == GridManager.EMPTY or _grid.is_immovable(cell):
				continue
			if _mutation_manager != null and _mutation_manager.is_freeze_protected(piece_type):
				continue
			candidates.append(cell)
	if candidates.is_empty():
		return
	var cell := candidates[_event_rng.pick_index(candidates.size())]
	if _grid.freeze_cell(cell, maxi(effect.value, 1)):
		result.affected_cells.append(cell)
		result.status_cells.append(cell)


func _apply_forced_gravity(effect: SideEffectResource, result: SideEffectResult) -> void:
	if _gravity == null:
		return
	var steps := maxi(effect.value, 1)
	var current_value := int(_gravity.current_dir)
	var next_direction := _direction_from_value(posmod(current_value + steps, 4))
	if next_direction == _gravity.current_dir:
		return
	_gravity.force_direction(next_direction)
	result.gravity_changed = true


func _apply_block(effect: SideEffectResource, result: SideEffectResult) -> void:
	if _grid == null:
		return
	var candidates: Array[Vector2i] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			if not _grid.is_immovable(cell):
				candidates.append(cell)
	var count := mini(maxi(effect.value, 1), candidates.size())
	for block_index in count:
		var pick := _event_rng.pick_index(candidates.size())
		var cell := candidates[pick]
		candidates.remove_at(pick)
		if _grid.block_cell(cell, 1):
			result.affected_cells.append(cell)
			result.status_cells.append(cell)


func _apply_shuffle(result: SideEffectResult) -> void:
	if _grid == null:
		return
	var candidates: Array[Vector2i] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			if not _grid.is_empty(cell) and not _grid.is_immovable(cell):
				candidates.append(cell)
	if candidates.size() < 2:
		return
	var first_pick := _event_rng.pick_index(candidates.size())
	var first := candidates[first_pick]
	var first_type := _grid.get_piece(first)
	var second_candidates: Array[Vector2i] = []
	for candidate in candidates:
		if candidate != first and _grid.get_piece(candidate) != first_type:
			second_candidates.append(candidate)
	if second_candidates.is_empty():
		return
	var second := second_candidates[_event_rng.pick_index(second_candidates.size())]
	if _grid.swap(first, second):
		result.affected_cells.append(first)
		result.affected_cells.append(second)


func _apply_spawn(result: SideEffectResult) -> void:
	if _grid == null:
		return
	var empties := _grid.get_empty_cells()
	var targets: Array[Vector2i] = []
	if not empties.is_empty():
		targets = empties
	else:
		for y in _grid.height:
			for x in _grid.width:
				var cell := Vector2i(x, y)
				if not _grid.is_immovable(cell):
					targets.append(cell)
	if targets.is_empty():
		return
	var cell := targets[_event_rng.pick_index(targets.size())]
	var type_index := _event_rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)
	if _grid.set_piece(cell, GridManager.PIECE_TYPES[type_index]):
		result.affected_cells.append(cell)


func _pick_fallback_neutral(original: SideEffectResource) -> SideEffectResource:
	var neutrals: Array[SideEffectResource] = []
	for effect in effects:
		if effect.id == original.id:
			continue
		if effect.side_effect_type == SideEffectResource.SideEffectType.NEUTRAL_SHUFFLE \
				or effect.side_effect_type == SideEffectResource.SideEffectType.NEUTRAL_SPAWN:
			neutrals.append(effect)
	if neutrals.is_empty():
		return null
	return neutrals[_event_rng.pick_index(neutrals.size())]


func _capture_snapshot() -> Dictionary:
	return {
		"grid": _grid.capture_state() if _grid != null else {},
		"direction": int(_gravity.current_dir) if _gravity != null else -1,
		"run_state": _run_state.to_dict() if _run_state != null else {},
	}


func _rollback(snapshot: Dictionary, result: SideEffectResult) -> void:
	if _grid != null:
		var grid_data: Dictionary = snapshot.get("grid", {})
		_grid.restore_state(grid_data)
	if _gravity != null:
		var direction_value := int(snapshot.get("direction", -1))
		if direction_value >= 0:
			_gravity.force_direction(_direction_from_value(direction_value))
	if _run_state != null:
		var state_data: Dictionary = snapshot.get("run_state", {})
		_run_state.restore_from_dict(state_data)
	if result.score_changed != 0:
		_add_score(-result.score_changed)


func _replace_with_playable_board() -> void:
	if _grid == null:
		return
	var size := Vector2i(_grid.width, _grid.height)
	var logic := MatchThreeLogic.new(_event_rng.get_rng())
	var gravity_vector := GravityController.vector_for_direction(GravityController.Direction.DOWN)
	for attempt in MAX_LAYOUT_ATTEMPTS:
		var candidate := GridManager.new(size)
		logic.refill(candidate)
		logic.resolve_cascades(candidate, gravity_vector)
		if PuzzleStateValidator.has_valid_move(candidate):
			_grid.from_rows(candidate.to_rows())
			return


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
