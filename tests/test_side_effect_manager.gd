extends TestCase

var dead_layout := PackedStringArray([
	"GYBR",
	"YRGB",
	"BRYG",
	"GGBY",
])


func _make_grid(seed_value: int = 7, size: Vector2i = Vector2i(8, 8)) -> GridManager:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var logic := MatchThreeLogic.new(rng)
	for attempt in 64:
		var grid := GridManager.new(size)
		logic.refill(grid)
		logic.resolve_cascades(grid, Vector2i(0, 1))
		if PuzzleStateValidator.has_valid_move(grid):
			return grid
	return GridManager.new(size)


func _effect(manager: SideEffectManager, effect_id: StringName) -> SideEffectResource:
	for effect in manager.effects:
		if effect.id == effect_id:
			return effect
	return null


func _manager(
	grid: GridManager,
	gravity: GravityController = null,
	run_state: RunState = null,
	seed_value: int = 1,
	scores: Array[int] = [],
	mutation_manager: DeckMutationManager = null
) -> SideEffectManager:
	var callback := func(points: int) -> void: scores.append(points)
	return SideEffectManager.new(
		grid,
		gravity,
		run_state,
		EventRNG.new(seed_value, 1),
		callback,
		mutation_manager
	)


func test_catalog_and_floor_gating() -> void:
	var manager := _manager(_make_grid())
	assert_true(manager.effects.size() >= 8)
	var ids: Array[StringName] = []
	for effect in manager.effects:
		assert_false(ids.has(effect.id))
		ids.append(effect.id)
	for floor_number in [1, 2, 3]:
		for seed_value in range(0, 40):
			var rolled := _manager(_make_grid(), null, null, seed_value).roll_side_effect(floor_number)
			assert_true(rolled != null)
			assert_false(
				rolled.side_effect_type == SideEffectResource.SideEffectType.NEGATIVE_FREEZE
				or rolled.side_effect_type == SideEffectResource.SideEffectType.NEGATIVE_GRAVITY
				or rolled.side_effect_type == SideEffectResource.SideEffectType.NEGATIVE_BLOCK
			)
	var found_negative := false
	var late_manager := _manager(_make_grid())
	for seed_value in range(0, 60):
		var late_manager_seed := _manager(_make_grid(), null, null, seed_value)
		var rolled_late := late_manager_seed.roll_side_effect(10)
		if rolled_late.side_effect_type >= SideEffectResource.SideEffectType.NEGATIVE_FREEZE \
				and rolled_late.side_effect_type <= SideEffectResource.SideEffectType.NEGATIVE_BLOCK:
			found_negative = true
	assert_true(found_negative)
	var first_rolls: Array[StringName] = []
	var second_rolls: Array[StringName] = []
	var first_manager := _manager(_make_grid(), null, null, 777)
	var second_manager := _manager(_make_grid(), null, null, 777)
	for index in 15:
		first_rolls.append(first_manager.roll_side_effect(5).id)
		second_rolls.append(second_manager.roll_side_effect(5).id)
	assert_equal(first_rolls, second_rolls)


func test_positive_effects() -> void:
	var grid := _make_grid()
	var state := RunState.new()
	state.gravity_charges = 1
	state.max_gravity_charges = 3
	var scores: Array[int] = []
	var manager := _manager(grid, GravityController.new(3), state, 2, scores)
	var charge_result := manager.apply_side_effect(_effect(manager, &"positive_charge"))
	assert_equal(charge_result.charges_changed, 1)
	assert_equal(state.gravity_charges, 2)
	var deck_before := state.deck.size()
	var card_result := manager.apply_side_effect(_effect(manager, &"positive_card"))
	assert_equal(card_result.cards_changed, 1)
	assert_equal(state.deck.size(), deck_before + 1)
	var score_result := manager.apply_side_effect(_effect(manager, &"positive_score"))
	assert_equal(score_result.score_changed, 25)
	assert_equal(scores, [25])


func test_forced_gravity_rotates_and_reports_direction() -> void:
	var gravity := GravityController.new(3)
	var manager := _manager(_make_grid(), gravity, RunState.new(), 3)
	var result := manager.apply_side_effect(_effect(manager, &"negative_gravity"))
	assert_true(result.gravity_changed)
	assert_equal(gravity.current_dir, GravityController.Direction.RIGHT)
	var flip_result := manager.apply_side_effect(_effect(manager, &"negative_gravity_flip"))
	assert_true(flip_result.gravity_changed)
	assert_equal(gravity.current_dir, GravityController.Direction.LEFT)


func test_freeze_block_and_status_ticks() -> void:
	var grid := _make_grid()
	var manager := _manager(grid, GravityController.new(3), RunState.new(), 4)
	var freeze_result := manager.apply_side_effect(_effect(manager, &"negative_freeze"))
	assert_false(freeze_result.cancelled)
	assert_equal(freeze_result.status_cells.size(), 1)
	var frozen_cell := freeze_result.status_cells[0]
	assert_true(grid.is_frozen(frozen_cell))
	assert_equal(grid.get_frozen_turns(frozen_cell), 2)
	var block_result := manager.apply_side_effect(_effect(manager, &"negative_block_two"))
	assert_false(block_result.cancelled)
	assert_equal(block_result.status_cells.size(), 2)
	for cell in block_result.status_cells:
		assert_true(grid.is_blocked(cell))
		assert_equal(grid.get_blocked_turns(cell), 1)
	grid.tick_cell_statuses()
	assert_equal(grid.get_frozen_turns(frozen_cell), 1)
	assert_false(grid.is_blocked(block_result.status_cells[0]))
	grid.tick_cell_statuses()
	assert_false(grid.is_frozen(frozen_cell))


func test_freeze_resistance_protects_blue_pieces() -> void:
	var blue := GridManager.PieceType.BLUE
	var state := RunState.new()
	state.deck = [&"blue_ice", &"blue_ice", &"blue_glacier"]
	var mutations := DeckMutationManager.new()
	mutations.recompute_from_ids(state.deck)
	assert_true(mutations.is_freeze_protected(blue))
	for seed_value in range(0, 25):
		var grid := _make_grid(seed_value + 3)
		var manager := _manager(grid, GravityController.new(3), state, seed_value + 1, [], mutations)
		var result := manager.apply_side_effect(_effect(manager, &"negative_freeze"))
		for cell in result.status_cells:
			assert_true(grid.get_piece(cell) != blue)


func test_shuffle_and_spawn_effects_change_board() -> void:
	var grid := _make_grid()
	var manager := _manager(grid, GravityController.new(3), RunState.new(), 9)
	var before := grid.to_rows()
	var shuffle_result := manager.apply_side_effect(_effect(manager, &"neutral_shuffle"))
	assert_false(shuffle_result.cancelled)
	assert_equal(shuffle_result.affected_cells.size(), 2)
	assert_true(grid.to_rows() != before)
	assert_true(PuzzleStateValidator.has_valid_move(grid))
	var spawn_grid := BoardFixture.from_layout(PackedStringArray([
		"RBG",
		"GYB",
		"R.G",
	]))
	var spawn_state := RunState.new()
	var scores: Array[int] = []
	var spawn_manager := _manager(spawn_grid, GravityController.new(3), spawn_state, 4, scores)
	var spawn_result := spawn_manager.apply_side_effect(_effect(spawn_manager, &"neutral_spawn"))
	assert_false(spawn_result.cancelled)
	assert_equal(spawn_result.affected_cells.size(), 1)
	assert_equal(spawn_grid.get_empty_cells().size(), 0)
	assert_true(PuzzleStateValidator.has_valid_move(spawn_grid))


func test_dead_board_cancels_effect_and_keeps_playable_board() -> void:
	var grid := BoardFixture.from_layout(dead_layout)
	assert_false(PuzzleStateValidator.has_valid_move(grid))
	var scores: Array[int] = []
	var manager := _manager(grid, GravityController.new(3), RunState.new(), 5, scores)
	var result := manager.apply_side_effect(_effect(manager, &"negative_freeze"))
	assert_true(result.cancelled)
	assert_true(PuzzleStateValidator.has_valid_move(grid))
	assert_true(grid.get_empty_cells().is_empty())
	assert_true(result.affected_cells.size() > 0 or result.soft_lock_shuffled or result.replacement_id != &"")
	assert_true(scores.reduce(func(total: int, value: int) -> int: return total + value, 0) == 0)


func test_pool_summary_contains_weights_and_ranges() -> void:
	var manager := _manager(_make_grid())
	var summary := manager.get_pool_summary()
	assert_equal(summary.size(), manager.effects.size())
	for entry in summary:
		assert_true(entry.has("id"))
		assert_true(entry.has("display_name"))
		assert_true(entry.has("weight"))
		assert_true(entry.has("min_floor"))
		assert_true(entry.has("max_floor"))
		assert_true(float(entry["weight"]) > 0.0)
