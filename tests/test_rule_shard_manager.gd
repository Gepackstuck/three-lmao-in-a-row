extends TestCase

const RED := GridManager.PieceType.RED
const BLUE := GridManager.PieceType.BLUE

var blue_red_layout := PackedStringArray([
	"GRYB",
	"BYGB",
	"GGBY",
	"RBGB",
])

var dead_layout := PackedStringArray([
	"GYBR",
	"YRGB",
	"BRYG",
	"GGBY",
])


func _shard(file_name: String) -> RuleShardResource:
	var resource: Resource = load("res://resources/shards/%s.tres" % file_name)
	var shard: RuleShardResource = resource
	return shard


func _explosion(file_name: String) -> ExplosionEffect:
	var resource: Resource = load("res://resources/explosions/%s.tres" % file_name)
	var effect: ExplosionEffect = resource
	return effect


func _make_grid(seed_value: int = 7) -> GridManager:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var logic := MatchThreeLogic.new(rng)
	for attempt in 64:
		var grid := GridManager.new(Vector2i(8, 8))
		logic.refill(grid)
		logic.resolve_cascades(grid, Vector2i(0, 1))
		if PuzzleStateValidator.has_valid_move(grid):
			return grid
	return GridManager.new(Vector2i(8, 8))


func _make_shard(
	id: StringName,
	shard_type: RuleShardResource.ShardType,
	duration_turns: int,
	explosion: ExplosionEffect,
	effect_value: int = 0,
	secondary_value: int = -1
) -> RuleShardResource:
	var shard := RuleShardResource.new()
	shard.id = id
	shard.display_name = String(id)
	shard.shard_type = shard_type
	shard.effect_value = effect_value
	shard.secondary_value = secondary_value
	shard.duration_turns = duration_turns
	shard.explosion_effect = explosion
	shard.rarity = 1
	return shard


func _make_manager(
	grid: GridManager,
	gravity: GravityController = null,
	run_state: RunState = null,
	event_seed: int = 1
) -> RuleShardManager:
	return RuleShardManager.new(grid, gravity, run_state, EventRNG.new(event_seed, 1))


func _assert_board_playable(grid: GridManager, context: String) -> void:
	assert_true(grid.get_empty_cells().is_empty(), context + ": grid is full")
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0, context + ": no matches")
	assert_true(PuzzleStateValidator.has_valid_move(grid), context + ": has valid move")


func test_default_resources_cover_all_shard_types_and_explosion_pool() -> void:
	var manager := RuleShardManager.new()
	assert_true(manager.explosion_pool.size() >= 8)
	var explosion_types: Array[ExplosionEffect.ExplosionType] = []
	var explosion_ids: Array[StringName] = []
	for effect in manager.explosion_pool:
		assert_false(effect.id == &"")
		assert_false(effect.display_name.is_empty())
		assert_true(effect.weight > 0.0)
		assert_false(explosion_types.has(effect.explosion_type))
		assert_false(explosion_ids.has(effect.id))
		explosion_types.append(effect.explosion_type)
		explosion_ids.append(effect.id)
	assert_equal(explosion_types.size(), ExplosionEffect.ExplosionType.size())
	var seen_types: Array[RuleShardResource.ShardType] = []
	var seen_ids: Array[StringName] = []
	var used_explosion_ids: Array[StringName] = []
	for path in RuleShardManager.DEFAULT_SHARD_PATHS:
		var resource: Resource = load(path)
		var shard: RuleShardResource = resource
		assert_true(shard != null)
		assert_false(shard.id == &"")
		assert_false(shard.display_name.is_empty())
		assert_true(shard.duration_turns >= 1)
		assert_true(shard.rarity >= 1 and shard.rarity <= 3)
		assert_true(shard.explosion_effect != null)
		assert_false(seen_ids.has(shard.id))
		seen_ids.append(shard.id)
		if not seen_types.has(shard.shard_type):
			seen_types.append(shard.shard_type)
		if not used_explosion_ids.has(shard.explosion_effect.id):
			used_explosion_ids.append(shard.explosion_effect.id)
	assert_true(seen_ids.size() >= 8)
	assert_equal(seen_types.size(), RuleShardResource.ShardType.size())
	assert_equal(used_explosion_ids.size(), explosion_ids.size())


func test_activate_shard_consumes_available_and_applies_immediately() -> void:
	var grid := _make_grid()
	var states := RunState.new()
	var manager := _make_manager(grid, GravityController.new(3), states, 1)
	var shard := _shard("shard_score_lens")
	assert_false(manager.add_shard(null))
	assert_true(manager.add_shard(shard))
	assert_true(manager.activate_shard(shard))
	assert_equal(manager.available_shards.size(), 0)
	assert_equal(manager.active_shards.size(), 1)
	assert_equal(manager.active_shards[0].shard, shard)
	assert_equal(manager.active_shards[0].remaining_turns, 2)
	assert_equal(manager.active_shards[0].initial_turns, 2)
	assert_equal(manager.get_active_effects()["score_multiplier"], 2)
	assert_false(manager.activate_shard(shard))
	assert_equal(manager.active_shards.size(), 1)


func test_activate_rejects_null_unavailable_and_invalid_duration() -> void:
	var manager := _make_manager(_make_grid())
	assert_false(manager.activate_shard(null))
	assert_false(manager.activate_shard(_shard("shard_color_bloom")))
	var empty_stack: Array[RuleShardResource] = []
	assert_false(manager.stack_shards(empty_stack))
	var invalid := _make_shard(
		&"invalid_duration",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		0,
		_explosion("gravity_spin"),
		2
	)
	manager.add_shard(invalid)
	assert_false(manager.activate_shard(invalid))
	assert_equal(manager.active_shards.size(), 0)
	assert_equal(manager.available_shards.size(), 1)


func test_stack_shards_divides_duration_and_is_atomic() -> void:
	var manager := _make_manager(_make_grid())
	var shard := _make_shard(
		&"test_stack",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		6,
		_explosion("gravity_spin"),
		2
	)
	manager.add_shard(shard)
	manager.add_shard(shard)
	var two_shards: Array[RuleShardResource] = [shard, shard]
	assert_true(manager.stack_shards(two_shards))
	assert_equal(manager.available_shards.size(), 0)
	assert_equal(manager.active_shards.size(), 2)
	for active in manager.active_shards:
		assert_equal(active.remaining_turns, 3)
		assert_equal(active.initial_turns, 3)
	assert_equal(manager.get_active_effects()["score_multiplier"], 4)
	var single_copy := _make_shard(
		&"test_atomic",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		3,
		_explosion("gravity_spin"),
		2
	)
	manager.add_shard(single_copy)
	var unavailable: Array[RuleShardResource] = [single_copy, single_copy]
	assert_false(manager.stack_shards(unavailable))
	assert_equal(manager.available_shards.size(), 1)
	assert_equal(manager.active_shards.size(), 2)
	var triple_copy := _make_shard(
		&"test_triple",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		2,
		_explosion("gravity_spin"),
		2
	)
	var triple_manager := _make_manager(_make_grid())
	triple_manager.add_shard(triple_copy)
	triple_manager.add_shard(triple_copy)
	triple_manager.add_shard(triple_copy)
	var triple: Array[RuleShardResource] = [triple_copy, triple_copy, triple_copy]
	assert_true(triple_manager.stack_shards(triple))
	for active in triple_manager.active_shards:
		assert_equal(active.remaining_turns, 1)
	assert_equal(triple_manager.active_shards.size(), 3)
	manager.add_shard(triple_copy)
	manager.add_shard(triple_copy)
	manager.add_shard(triple_copy)
	assert_false(manager.stack_shards(triple))
	assert_equal(manager.active_shards.size(), 2)


func test_tick_turn_decrements_timers_and_explodes_on_zero() -> void:
	var grid := _make_grid()
	var states := RunState.new()
	states.deck = [&"red_orb", &"yellow_bolt"]
	states.hp = 1
	var manager := _make_manager(grid, GravityController.new(3), states, 2)
	var shard := _shard("shard_score_lens")
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var first_tick := manager.tick_turn()
	assert_equal(first_tick.size(), 0)
	assert_equal(manager.active_shards.size(), 1)
	assert_equal(manager.active_shards[0].remaining_turns, 1)
	var second_tick := manager.tick_turn()
	assert_equal(second_tick.size(), 1)
	assert_equal(manager.active_shards.size(), 0)
	var result := second_tick[0]
	assert_equal(result.shard_id, &"shard_score_lens")
	assert_equal(result.explosion_id, &"upgrade_card")
	assert_equal(result.explosion_type, ExplosionEffect.ExplosionType.UPGRADE_CARD)
	assert_true(result.applied)
	assert_equal(result.cards_changed, 1)
	assert_equal(states.deck, [&"red_laser", &"yellow_bolt"])
	assert_equal(states.hp, 1)
	_assert_board_playable(grid, "upgrade explosion")


func test_gravity_override_shard_sets_direction_and_reports_effect() -> void:
	var gravity := GravityController.new(3)
	var direction_events: Array[GravityController.Direction] = []
	gravity.direction_changed.connect(
		func(direction: GravityController.Direction) -> void: direction_events.append(direction)
	)
	var manager := _make_manager(_make_grid(), gravity, RunState.new(), 3)
	var shard := _shard("shard_gravity_right")
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	assert_equal(gravity.current_dir, GravityController.Direction.RIGHT)
	assert_equal(direction_events, [GravityController.Direction.RIGHT])
	assert_equal(manager.get_active_effects()["gravity_overrides"], [1])
	assert_equal(manager.tick_turn().size(), 0)
	assert_equal(manager.get_active_effects()["gravity_overrides"], [1])
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	assert_equal(results[0].explosion_type, ExplosionEffect.ExplosionType.GRAVITY_SPIN)
	assert_true(results[0].gravity_changed)
	assert_true(
		gravity.current_dir == GravityController.Direction.UP
		or gravity.current_dir == GravityController.Direction.DOWN
	)
	assert_equal(manager.get_active_effects()["gravity_overrides"].size(), 0)


func test_color_transform_activation_converts_pieces_and_ticks_while_active() -> void:
	var grid := BoardFixture.from_layout(blue_red_layout)
	var initial_red_count := _count_color(grid, RED)
	assert_true(initial_red_count > 0)
	var manager := _make_manager(grid, null, RunState.new(), 4)
	var shard := _shard("shard_color_bloom")
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	assert_equal(_count_color(grid, RED), 0)
	assert_equal(_count_color(grid, BLUE), initial_red_count + _count_color_from_layout(blue_red_layout, BLUE))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"GBYB",
		"BYGB",
		"GGBY",
		"BBGB",
	]))
	assert_equal(manager.get_active_effects()["color_transforms"], [Vector2i(0, 1)])
	grid.set_piece(Vector2i(0, 1), RED)
	var results := manager.tick_turn()
	assert_equal(results.size(), 0)
	assert_equal(manager.active_shards[0].remaining_turns, 2)
	assert_equal(grid.get_piece(Vector2i(0, 1)), BLUE)
	assert_equal(_count_color(grid, RED), 0)


func test_freeze_charge_score_and_clear_color_effects() -> void:
	var grid := _make_grid()
	var states := RunState.new()
	states.deck = [&"red_orb"]
	states.gravity_charges = 1
	states.max_gravity_charges = 3
	states.hp = 1
	var manager := _make_manager(grid, GravityController.new(3), states, 5)
	var frozen := _shard("shard_frozen_row")
	var charge_flow := _shard("shard_charge_flow")
	var score_lens := _shard("shard_score_lens")
	var color_purge := _shard("shard_color_purge")
	for shard in [frozen, charge_flow, score_lens, color_purge]:
		manager.add_shard(shard)
		assert_true(manager.activate_shard(shard))
	var effects := manager.get_active_effects()
	assert_equal(effects["frozen_rows"], [3])
	assert_equal(effects["bonus_charge_per_turn"], 1)
	assert_equal(effects["score_multiplier"], 2)
	assert_equal(effects["clear_colors"], [3])
	assert_equal(states.gravity_charges, 1)
	var first_tick := manager.tick_turn()
	assert_equal(first_tick.size(), 0)
	assert_equal(states.gravity_charges, 2)
	assert_equal(manager.active_shards.size(), 4)
	var second_tick := manager.tick_turn()
	assert_equal(second_tick.size(), 3)
	assert_equal(second_tick[0].explosion_type, ExplosionEffect.ExplosionType.LINE_CLEAR)
	assert_equal(second_tick[1].explosion_type, ExplosionEffect.ExplosionType.UPGRADE_CARD)
	assert_equal(second_tick[2].explosion_type, ExplosionEffect.ExplosionType.DRAIN_CHARGE)
	assert_equal(second_tick[2].charges_changed, -1)
	assert_equal(states.gravity_charges, 2)
	assert_equal(states.hp, 1)
	assert_equal(states.deck, [&"red_laser"])
	assert_equal(manager.active_shards.size(), 1)
	assert_equal(manager.active_shards[0].shard, charge_flow)
	assert_equal(manager.active_shards[0].remaining_turns, 1)
	var effects_after := manager.get_active_effects()
	assert_equal(effects_after["frozen_rows"], [])
	assert_equal(effects_after["score_multiplier"], 1)
	assert_equal(effects_after["clear_colors"], [])
	assert_equal(effects_after["bonus_charge_per_turn"], 1)
	_assert_board_playable(grid, "multi explosion tick")


func test_spawn_piece_shard_spawns_into_empty_cells() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBG",
		"GYB",
		"R.G",
	]))
	assert_equal(grid.get_empty_cells().size(), 1)
	var manager := _make_manager(grid, null, null, 6)
	var shard := _make_shard(
		&"test_spawn_shard",
		RuleShardResource.ShardType.SPAWN_PIECE,
		2,
		_explosion("spawn_pieces"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	assert_equal(grid.get_empty_cells().size(), 0)
	for y in grid.height:
		for x in grid.width:
			assert_true(grid.is_piece_type(grid.get_piece(Vector2i(x, y))))
	assert_equal(manager.get_active_effects()["spawn_pieces_per_turn"], 1)


func test_explosion_color_swap_stabilizes_and_keeps_playable() -> void:
	var grid := _make_grid()
	var states := RunState.new()
	states.hp = 1
	var manager := _make_manager(grid, GravityController.new(3), states, 7)
	var shard := _make_shard(
		&"test_color_swap",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("color_swap"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	var result := results[0]
	assert_equal(result.explosion_type, ExplosionEffect.ExplosionType.COLOR_SWAP)
	assert_true(result.applied)
	assert_true(result.affected_cells.size() > 0)
	assert_equal(states.hp, 1)
	_assert_board_playable(grid, "color swap explosion")


func test_explosion_gravity_spin_rotates_direction() -> void:
	var gravity := GravityController.new(3)
	var manager := _make_manager(_make_grid(), gravity, RunState.new(), 8)
	var shard := _make_shard(
		&"test_gravity_spin",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("gravity_spin"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	assert_equal(results[0].explosion_type, ExplosionEffect.ExplosionType.GRAVITY_SPIN)
	assert_true(results[0].gravity_changed)
	assert_true(
		gravity.current_dir == GravityController.Direction.RIGHT
		or gravity.current_dir == GravityController.Direction.LEFT
	)


func test_explosion_line_clear_records_line_and_stabilizes() -> void:
	var grid := _make_grid()
	var manager := _make_manager(grid, GravityController.new(3), RunState.new(), 9)
	var shard := _make_shard(
		&"test_line_clear",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("line_clear"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	var result := results[0]
	assert_equal(result.explosion_type, ExplosionEffect.ExplosionType.LINE_CLEAR)
	assert_equal(result.affected_cells.size(), 8)
	var first_cell := result.affected_cells[0]
	var same_row := true
	var same_column := true
	for cell in result.affected_cells:
		if cell.y != first_cell.y:
			same_row = false
		if cell.x != first_cell.x:
			same_column = false
	assert_true(same_row or same_column)
	_assert_board_playable(grid, "line clear explosion")


func test_explosion_spawn_pieces_changes_two_or_three_cells() -> void:
	var grid := _make_grid()
	var states := RunState.new()
	states.hp = 1
	var manager := _make_manager(grid, GravityController.new(3), states, 10)
	var shard := _make_shard(
		&"test_spawn_pieces",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("spawn_pieces"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	var result := results[0]
	assert_equal(result.explosion_type, ExplosionEffect.ExplosionType.SPAWN_PIECES)
	assert_true(result.affected_cells.size() >= 2 and result.affected_cells.size() <= 3)
	assert_equal(states.hp, 1)
	_assert_board_playable(grid, "spawn pieces explosion")


func test_explosion_extend_shards_adds_turn_to_surviving_shards() -> void:
	var manager := _make_manager(_make_grid(), GravityController.new(3), RunState.new(), 11)
	var expiring := _make_shard(
		&"test_extend",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("extend_shards"),
		1
	)
	var survivor := _make_shard(
		&"test_survivor",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		2,
		_explosion("gravity_spin"),
		1
	)
	manager.add_shard(expiring)
	manager.add_shard(survivor)
	assert_true(manager.activate_shard(expiring))
	assert_true(manager.activate_shard(survivor))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	assert_equal(results[0].explosion_type, ExplosionEffect.ExplosionType.EXTEND_SHARDS)
	assert_equal(results[0].turns_added, 1)
	assert_equal(manager.active_shards.size(), 1)
	assert_equal(manager.active_shards[0].shard, survivor)
	assert_equal(manager.active_shards[0].remaining_turns, 2)
	assert_equal(manager.tick_turn().size(), 0)
	assert_equal(manager.active_shards[0].remaining_turns, 1)
	var final_results := manager.tick_turn()
	assert_equal(final_results.size(), 1)
	assert_equal(final_results[0].explosion_type, ExplosionEffect.ExplosionType.GRAVITY_SPIN)
	assert_equal(manager.active_shards.size(), 0)


func test_explosion_drain_charge_respects_floor_and_supports_both_charge_sources() -> void:
	var grid := _make_grid()
	var states := RunState.new()
	states.gravity_charges = 0
	var manager := _make_manager(grid, GravityController.new(3), states, 12)
	var shard := _make_shard(
		&"test_drain",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("drain_charge"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results[0].charges_changed, 0)
	assert_equal(states.gravity_charges, 0)
	assert_equal(states.hp, RunState.DEFAULT_MAX_HP)
	states.gravity_charges = 2
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	results = manager.tick_turn()
	assert_equal(results[0].charges_changed, -1)
	assert_equal(states.gravity_charges, 1)
	var gravity := GravityController.new(3)
	gravity.charges = 1
	var gravity_manager := _make_manager(_make_grid(), gravity, null, 13)
	gravity_manager.add_shard(shard)
	assert_true(gravity_manager.activate_shard(shard))
	results = gravity_manager.tick_turn()
	assert_equal(results[0].charges_changed, -1)
	assert_equal(gravity.charges, 0)


func test_explosion_upgrade_card_handles_eligible_and_ineligible_decks() -> void:
	var states := RunState.new()
	states.deck = [&"red_orb", &"yellow_bolt"]
	var manager := _make_manager(_make_grid(), GravityController.new(3), states, 14)
	var shard := _make_shard(
		&"test_upgrade",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("upgrade_card"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results[0].cards_changed, 1)
	assert_equal(states.deck, [&"red_laser", &"yellow_bolt"])
	var ineligible_state := RunState.new()
	ineligible_state.deck = [&"yellow_bolt", &"rainbow_bridge"]
	var ineligible_manager := _make_manager(
		_make_grid(),
		GravityController.new(3),
		ineligible_state,
		15
	)
	ineligible_manager.add_shard(shard)
	assert_true(ineligible_manager.activate_shard(shard))
	results = ineligible_manager.tick_turn()
	assert_equal(results[0].cards_changed, 0)
	assert_equal(ineligible_state.deck, [&"yellow_bolt", &"rainbow_bridge"])


func test_explosion_shuffle_board_replaces_layout_and_is_playable() -> void:
	var grid := _make_grid(42)
	var before := grid.to_rows()
	var states := RunState.new()
	states.hp = 1
	var manager := _make_manager(grid, GravityController.new(3), states, 16)
	var shard := _make_shard(
		&"test_shuffle",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("shuffle_board"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	assert_true(results[0].board_shuffled)
	assert_equal(results[0].explosion_type, ExplosionEffect.ExplosionType.SHUFFLE_BOARD)
	assert_true(grid.to_rows() != before)
	assert_false(results[0].soft_lock_prevented)
	assert_equal(states.hp, 1)
	_assert_board_playable(grid, "shuffle explosion")


func test_explosion_without_assigned_effect_uses_random_pool() -> void:
	var manager := _make_manager(_make_grid(), GravityController.new(3), RunState.new(), 17)
	var shard := _make_shard(
		&"test_random_explosion",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		null,
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	assert_true(results[0].applied)
	assert_false(results[0].explosion_id == &"")
	var pool_ids: Array[StringName] = []
	for effect in manager.explosion_pool:
		pool_ids.append(effect.id)
	assert_true(pool_ids.has(results[0].explosion_id))


func test_every_explosion_keeps_player_alive_and_board_playable() -> void:
	for path in RuleShardManager.DEFAULT_EXPLOSION_PATHS:
		var resource: Resource = load(path)
		var effect: ExplosionEffect = resource
		var grid := _make_grid(7)
		var states := RunState.new()
		states.hp = 1
		states.deck = [&"red_orb", &"blue_ice"]
		states.gravity_charges = 2
		var manager := _make_manager(grid, GravityController.new(3), states, 21)
		var shard := _make_shard(
			StringName("test_" + String(effect.id)),
			RuleShardResource.ShardType.SCORE_MULTIPLIER,
			1,
			effect,
			1
		)
		manager.add_shard(shard)
		assert_true(manager.activate_shard(shard))
		var results := manager.tick_turn()
		assert_equal(results.size(), 1)
		assert_true(results[0].applied)
		assert_equal(states.hp, 1)
		assert_equal(states.gravity_charges >= 1, true)
		_assert_board_playable(grid, "explosion %s" % String(effect.id))


func test_explosion_prevents_soft_lock_on_dead_board() -> void:
	var grid := BoardFixture.from_layout(dead_layout)
	assert_false(PuzzleStateValidator.has_valid_move(grid))
	var states := RunState.new()
	states.hp = 1
	var manager := _make_manager(grid, GravityController.new(3), states, 22)
	var shard := _make_shard(
		&"test_dead_board",
		RuleShardResource.ShardType.SCORE_MULTIPLIER,
		1,
		_explosion("gravity_spin"),
		1
	)
	manager.add_shard(shard)
	assert_true(manager.activate_shard(shard))
	var results := manager.tick_turn()
	assert_equal(results.size(), 1)
	assert_true(results[0].soft_lock_prevented)
	assert_true(results[0].board_shuffled)
	assert_equal(states.hp, 1)
	assert_true(PuzzleStateValidator.has_valid_move(grid))
	_assert_board_playable(grid, "soft-lock prevention")


func test_get_active_effects_defaults_when_no_shards_active() -> void:
	var manager := _make_manager(_make_grid())
	var effects := manager.get_active_effects()
	assert_equal(effects["gravity_overrides"], [])
	assert_equal(effects["color_transforms"], [])
	assert_equal(effects["frozen_rows"], [])
	assert_equal(effects["clear_colors"], [])
	assert_equal(effects["bonus_charge_per_turn"], 0)
	assert_equal(effects["score_multiplier"], 1)
	assert_equal(effects["spawn_pieces_per_turn"], 0)


func _count_color(grid: GridManager, piece_type: int) -> int:
	var count := 0
	for y in grid.height:
		for x in grid.width:
			if grid.get_piece(Vector2i(x, y)) == piece_type:
				count += 1
	return count


func _count_color_from_layout(layout: PackedStringArray, piece_type: int) -> int:
	var grid := BoardFixture.from_layout(layout)
	return _count_color(grid, piece_type)
