extends TestCase

const TEST_SEEDS: Array[int] = [0, 1, 2, 7, 42, 777, 12345]
const FloorSolvabilityValidator := preload("res://scripts/run/floor_solvability_validator.gd")


func _fresh_state() -> RunState:
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	return state


func _reward_snapshot(data: FloorData) -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for offer in data.reward_options:
		snapshot.append(offer.to_dict())
	return snapshot


func _assert_same_floor(actual: FloorData, expected: FloorData) -> void:
	assert_equal(actual.floor_number, expected.floor_number)
	assert_equal(actual.floor_type, expected.floor_type)
	assert_equal(actual.board_size, expected.board_size)
	assert_equal(actual.layout, expected.layout)
	assert_equal(actual.initial_gravity_direction, expected.initial_gravity_direction)
	assert_equal(actual.get_modifier_ids(), expected.get_modifier_ids())
	assert_equal(_reward_snapshot(actual), _reward_snapshot(expected))


func test_generate_is_deterministic_for_same_seed_and_floor() -> void:
	var generator := FloorGenerator.new()
	var first := generator.generate(12345, 1, _fresh_state())
	var second := generator.generate(12345, 1, _fresh_state())
	_assert_same_floor(first, second)
	var third := generator.generate(12345, 6, _fresh_state())
	var fourth := generator.generate(12345, 6, _fresh_state())
	_assert_same_floor(third, fourth)


func test_different_seed_or_floor_changes_generated_floor() -> void:
	var generator := FloorGenerator.new()
	var base := generator.generate(12345, 1, _fresh_state())
	var other_seed := generator.generate(54321, 1, _fresh_state())
	var other_floor := generator.generate(12345, 2, _fresh_state())
	assert_true(base.layout != other_seed.layout or base.get_modifier_ids() != other_seed.get_modifier_ids())
	assert_true(base.layout != other_floor.layout or base.get_modifier_ids() != other_floor.get_modifier_ids())
	assert_equal(base.seed_value, 12345)
	assert_equal(base.floor_number, 1)
	assert_equal(other_floor.floor_number, 2)


func test_layout_is_playable_for_many_seeds_and_floors() -> void:
	var generator := FloorGenerator.new()
	for seed_value in TEST_SEEDS:
		for floor_number in range(1, 13):
			var data := generator.generate(seed_value, floor_number, _fresh_state())
			assert_true(data.board_size == GridManager.DEFAULT_SIZE or data.board_size == Vector2i(8, 8))
			assert_equal(data.layout.size(), data.board_size.y)
			for row in data.layout:
				assert_equal(row.size(), data.board_size.x)
				for piece_type in row:
					assert_true(GridManager.PIECE_TYPES.has(piece_type))
			var grid := data.create_grid()
			assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)
			assert_true(PuzzleStateValidator.has_valid_move(grid))
			assert_false(PuzzleStateValidator.is_soft_locked(grid))


func test_modifiers_respect_count_and_compatibility_rules() -> void:
	var generator := FloorGenerator.new()
	for seed_value in TEST_SEEDS:
		for floor_number in range(1, 13):
			var data := generator.generate(seed_value, floor_number, _fresh_state())
			assert_true(data.modifiers.size() >= 1 and data.modifiers.size() <= 2)
			var ids: Array[StringName] = []
			var direction_modifiers := 0
			var goal_modifiers := 0
			var size_modifiers := 0
			var has_free_rotation := false
			var has_charge_bonus := false
			var bane_modifiers := 0
			for modifier in data.modifiers:
				assert_false(ids.has(modifier.id))
				ids.append(modifier.id)
				assert_true(modifier.min_floor <= floor_number)
				match modifier.effect_type:
					FloorModifier.EffectType.START_GRAVITY_DIRECTION:
						direction_modifiers += 1
					FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
						goal_modifiers += 1
					FloorModifier.EffectType.BOARD_SIZE:
						size_modifiers += 1
					FloorModifier.EffectType.FREE_ROTATION:
						has_free_rotation = true
					FloorModifier.EffectType.CASCADE_CHARGE_BONUS:
						has_charge_bonus = true
					FloorModifier.EffectType.BANE_COLOR:
						bane_modifiers += 1
			assert_true(direction_modifiers <= 1)
			assert_true(goal_modifiers <= 1)
			assert_true(size_modifiers <= 1)
			assert_true(bane_modifiers <= 1)
			assert_false(has_free_rotation and has_charge_bonus)
			var size_modifier := data.get_modifier(FloorModifier.EffectType.BOARD_SIZE)
			if size_modifier == null:
				assert_equal(data.board_size, GridManager.DEFAULT_SIZE)
			else:
				assert_equal(data.board_size, Vector2i(8, 8))
			var direction_modifier := data.get_modifier(FloorModifier.EffectType.START_GRAVITY_DIRECTION)
			if direction_modifier == null:
				assert_equal(data.initial_gravity_direction, GravityController.Direction.DOWN)
			else:
				assert_equal(data.initial_gravity_direction, _expected_direction(direction_modifier.effect_value))


func test_floor_type_weights_follow_floor_number() -> void:
	var generator := FloorGenerator.new()
	for seed_value in TEST_SEEDS:
		assert_equal(
			generator.generate(seed_value, 1, _fresh_state()).floor_type,
			FloorData.FloorType.NORMAL
		)
		for boss_floor in [4, 8, 12, 16]:
			assert_equal(
				generator.generate(seed_value, boss_floor, _fresh_state()).floor_type,
				FloorData.FloorType.BOSS
			)
		for floor_number in [2, 3, 5, 6, 7, 9, 10, 11]:
			var floor_type := generator.generate(seed_value, floor_number, _fresh_state()).floor_type
			assert_false(floor_type == FloorData.FloorType.BOSS)
			assert_false(floor_type == FloorData.FloorType.SHOP)
			assert_false(floor_type == FloorData.FloorType.EVENT)


func test_reward_options_are_three_build_choices() -> void:
	var generator := FloorGenerator.new()
	for seed_value in TEST_SEEDS:
		for floor_number in range(1, 13):
			var data := generator.generate(seed_value, floor_number, _fresh_state())
			assert_equal(data.reward_options.size(), RewardTable.REWARD_OPTION_COUNT)
			var has_card_or_upgrade := false
			for offer in data.reward_options:
				if offer.type == RewardOffer.Type.CARD or offer.type == RewardOffer.Type.UPGRADE:
					has_card_or_upgrade = true
			assert_true(has_card_or_upgrade)


func test_floor_data_helpers_and_create_grid() -> void:
	var generator := FloorGenerator.new()
	var data := generator.generate(4242, 2, _fresh_state())
	var grid := data.create_grid()
	assert_equal(grid.width, data.board_size.x)
	assert_equal(grid.height, data.board_size.y)
	assert_equal(grid.to_rows(), data.layout)
	assert_equal(data.get_modifier_ids().size(), data.modifiers.size())
	for modifier in data.modifiers:
		assert_true(data.has_modifier(modifier.effect_type))
		assert_equal(data.get_modifier(modifier.effect_type), modifier)
	var empty := FloorData.new()
	assert_false(empty.has_modifier(FloorModifier.EffectType.FREE_ROTATION))
	assert_equal(empty.get_modifier(FloorModifier.EffectType.FREE_ROTATION), null)


func _expected_direction(value: int) -> GravityController.Direction:
	match value:
		1:
			return GravityController.Direction.RIGHT
		2:
			return GravityController.Direction.UP
		3:
			return GravityController.Direction.LEFT
	return GravityController.Direction.DOWN


func test_final_floor_is_boss_and_difficulty_curve_scales() -> void:
	var generator := FloorGenerator.new()
	var first := generator.generate(12345, 1, _fresh_state())
	assert_equal(first.floor_type, FloorData.FloorType.NORMAL)
	assert_equal(first.target_score, 320)
	assert_equal(first.turn_limit, FloorGenerator.turn_limit_for_floor(1))
	assert_equal(first.turn_limit, 5)
	var final_floor := generator.generate(12345, FloorGenerator.FINAL_FLOOR, _fresh_state())
	assert_equal(final_floor.floor_type, FloorData.FloorType.BOSS)
	assert_true(final_floor.target_score >= 1900)
	assert_true(final_floor.target_score > first.target_score * 9)
	var final_expected_turns := FloorGenerator.turn_limit_for_floor(FloorGenerator.FINAL_FLOOR)
	if final_floor.boss_mechanic == BossCatalog.MECHANIC_TURN_TAX:
		final_expected_turns = maxi(final_expected_turns - final_floor.boss_param, 2)
	assert_equal(final_floor.turn_limit, final_expected_turns)
	for floor_number in range(4, FloorGenerator.FINAL_FLOOR + 1):
		var data := generator.generate(777, floor_number, _fresh_state())
		if data.floor_type == FloorData.FloorType.BOSS:
			assert_equal(data.modifiers.size(), FloorGenerator.MIN_MODIFIERS)
		else:
			assert_equal(data.modifiers.size(), FloorGenerator.MAX_MODIFIERS)


func test_hard_difficulty_curve_values() -> void:
	var generator := FloorGenerator.new()
	var guaranteed_targets := {
		1: 320,
		4: 840,
		8: 2450,
		12: 5530,
	}
	for floor_number in guaranteed_targets.keys():
		var data := generator.generate(12345, floor_number, _fresh_state())
		assert_equal(data.target_score, int(guaranteed_targets[floor_number]))
		var guaranteed_turns := FloorGenerator.turn_limit_for_floor(floor_number)
		if data.floor_type == FloorData.FloorType.BOSS \
				and data.boss_mechanic == BossCatalog.MECHANIC_TURN_TAX:
			guaranteed_turns = maxi(guaranteed_turns - data.boss_param, 2)
		assert_equal(data.turn_limit, guaranteed_turns)
	for seed_value in TEST_SEEDS:
		for floor_number in range(1, FloorGenerator.FINAL_FLOOR + 1):
			var data := generator.generate(seed_value, floor_number, _fresh_state())
			assert_equal(data.target_score, _expected_target(data, floor_number))
			var expected_turn_limit := FloorGenerator.turn_limit_for_floor(floor_number)
			if data.floor_type == FloorData.FloorType.BOSS \
					and data.boss_mechanic == BossCatalog.MECHANIC_TURN_TAX:
				expected_turn_limit = maxi(expected_turn_limit - data.boss_param, 2)
			assert_equal(data.turn_limit, expected_turn_limit)
	assert_equal(FloorGenerator.base_target_for_floor(1), 320.0)
	assert_equal(FloorGenerator.base_target_for_floor(2), 400.0)
	assert_equal(FloorGenerator.base_target_for_floor(3), 480.0)
	assert_equal(FloorGenerator.base_target_for_floor(6), 1130.0)
	assert_equal(FloorGenerator.turn_limit_for_floor(1), 5)
	assert_equal(FloorGenerator.turn_limit_for_floor(2), 6)
	assert_equal(FloorGenerator.turn_limit_for_floor(3), 7)
	assert_equal(FloorGenerator.turn_limit_for_floor(12), 11)
	assert_equal(FloorGenerator.color_goal_bonus(1), 60)
	assert_equal(FloorGenerator.color_goal_bonus(8), 200)
	assert_equal(FloorGenerator.color_goal_bonus(12), 280)
	for floor_number in range(2, FloorGenerator.FINAL_FLOOR + 1):
		assert_true(
			FloorGenerator.base_target_for_floor(floor_number)
			> FloorGenerator.base_target_for_floor(floor_number - 1)
		)


func _expected_target(data: FloorData, floor_number: int) -> int:
	var multiplier := 1.0
	if data.floor_type == FloorData.FloorType.ELITE:
		multiplier = FloorGenerator.ELITE_TARGET_MULTIPLIER
	elif data.floor_type == FloorData.FloorType.BOSS:
		multiplier = FloorGenerator.boss_target_multiplier(floor_number)
	var expected := int(round(
		FloorGenerator.base_target_for_floor(floor_number) * multiplier / 10.0
	)) * 10
	if data.board_size.x < GridManager.DEFAULT_SIZE.x or data.board_size.y < GridManager.DEFAULT_SIZE.y:
		expected = int(round(float(expected) * 0.9 / 10.0)) * 10
	if data.has_modifier(FloorModifier.EffectType.MIN_GROUP_FOUR):
		expected = int(round(float(expected) * 0.9 / 10.0)) * 10
	if data.boss_mechanic == BossCatalog.MECHANIC_MIN_GROUP_FOUR:
		expected = int(round(float(expected) * 0.8 / 10.0)) * 10
	if data.has_modifier(FloorModifier.EffectType.BANE_COLOR) \
			or data.boss_mechanic == BossCatalog.MECHANIC_BAN_COLOR:
		expected = int(round(float(expected) * 0.9 / 10.0)) * 10
	if data.boss_mechanic == BossCatalog.MECHANIC_TURN_TAX:
		expected = int(round(float(expected) * 0.85 / 10.0)) * 10
	if data.boss_mechanic == BossCatalog.MECHANIC_FREEZE_ROW \
			or data.boss_mechanic == BossCatalog.MECHANIC_FREEZE_CELLS:
		expected = int(round(float(expected) * 0.95 / 10.0)) * 10
	return expected


func test_solvability_validator_accepts_reachable_and_rejects_impossible_target() -> void:
	var generator := FloorGenerator.new()
	var state := _fresh_state()
	var data := generator.generate(12345, 1, state)
	assert_true(FloorSolvabilityValidator.is_passable(
		data,
		state,
		data.target_score,
		data.turn_limit,
		data.seed_value
	))
	assert_false(FloorSolvabilityValidator.is_passable(
		data,
		state,
		999999,
		data.turn_limit,
		data.seed_value
	))
	generator.ensure_solvable_floor(data, state)
	var repaired_grid := data.create_grid()
	assert_true(MatchThreeLogic.find_matches(repaired_grid).is_empty())
	assert_true(PuzzleStateValidator.has_valid_move(repaired_grid))


func test_color_goal_is_reachable_and_bonus_grows_with_floor() -> void:
	var blue_goal := FloorGenerator.modifier_by_id(&"goal_blue_30")
	assert_true(blue_goal != null)
	assert_equal(blue_goal.effect_value, 12)
	var generator := FloorGenerator.new()
	var state := _fresh_state()
	for seed_value in TEST_SEEDS:
		for floor_number in [1, 4, 8, 12]:
			var data := generator.generate(seed_value, floor_number, state)
			for modifier in data.modifiers:
				if modifier.effect_type != FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
					continue
				assert_equal(modifier.effect_value, 12)
				var expected_bonus := FloorGenerator.color_goal_bonus(floor_number)
				assert_true(modifier.description.contains("12"))
				assert_true(modifier.description.contains("+%d" % expected_bonus))


func test_ordinary_banes_avoid_dominant_but_buyer_targets_it() -> void:
	var generator := FloorGenerator.new()
	var state := RunState.new()
	state.deck = [&"red_orb", &"red_laser", &"green_growth"]
	for seed_value in range(0, 160):
		for floor_number in [4, 6, 8, 10, 12]:
			var data := generator.generate(seed_value, floor_number, state)
			for modifier in data.modifiers:
				if modifier.effect_type == FloorModifier.EffectType.BANE_COLOR:
					assert_true(modifier.color != GridManager.PieceType.RED)
			if data.boss_mechanic == BossCatalog.MECHANIC_BAN_COLOR:
				assert_equal(data.boss_color, GridManager.PieceType.RED)


func test_early_floor_modifiers_stay_fair_and_color_goals_match_deck() -> void:
	var generator := FloorGenerator.new()
	for seed_value in TEST_SEEDS:
		var first := generator.generate(seed_value, 1, _fresh_state())
		assert_true(first.modifiers.size() >= 1 and first.modifiers.size() <= 2)
		for modifier in first.modifiers:
			assert_false(modifier.effect_type == FloorModifier.EffectType.IMMOVABLE_COLOR)
			assert_false(modifier.effect_type == FloorModifier.EffectType.BANE_COLOR)
		for floor_number in range(1, FloorGenerator.FINAL_FLOOR + 1):
			var data := generator.generate(seed_value, floor_number, _fresh_state())
			for modifier in data.modifiers:
				if modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL \
						or modifier.effect_type == FloorModifier.EffectType.BANE_COLOR:
					assert_true(
						modifier.color == GridManager.PieceType.RED
						or modifier.color == GridManager.PieceType.BLUE
						or modifier.color == GridManager.PieceType.GREEN
					)
	var yellow_state := RunState.new()
	yellow_state.deck = [&"red_orb", &"yellow_spark"]
	var yellow_data := generator.generate(12345, 2, yellow_state)
	for modifier in yellow_data.modifiers:
		if modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
			assert_true(
				modifier.color == GridManager.PieceType.RED
				or modifier.color == GridManager.PieceType.YELLOW
			)


func test_early_floors_gate_elite_and_curses() -> void:
	var generator := FloorGenerator.new()
	var floor_three_has_elite := false
	var floor_three_has_curse := false
	for seed_value in range(0, 120):
		var first := generator.generate(seed_value, 1, _fresh_state())
		assert_equal(first.floor_type, FloorData.FloorType.NORMAL)
		var second := generator.generate(seed_value, 2, _fresh_state())
		assert_equal(second.floor_type, FloorData.FloorType.NORMAL)
		for modifier in second.modifiers:
			assert_false(generator._is_curse_modifier(modifier))
			assert_true(modifier.id != &"curse_turn")
		var third := generator.generate(seed_value, 3, _fresh_state())
		if third.floor_type == FloorData.FloorType.ELITE:
			floor_three_has_elite = true
			var has_curse := false
			for modifier in third.modifiers:
				if generator._is_curse_modifier(modifier):
					has_curse = true
			assert_true(has_curse)
		for modifier in third.modifiers:
			if generator._is_curse_modifier(modifier):
				floor_three_has_curse = true
	assert_true(floor_three_has_elite)
	assert_true(floor_three_has_curse)


func test_boss_archetypes_are_deterministic_and_serialized() -> void:
	var bosses := BossCatalog.all_bosses()
	assert_true(bosses.size() >= 6 and bosses.size() <= 9)
	var boss_ids: Array[StringName] = []
	var mechanics: Array[StringName] = []
	for boss in bosses:
		var boss_id: StringName = boss.get("id", &"")
		var mechanic: StringName = boss.get("mechanic", &"")
		assert_false(boss_id == &"")
		assert_false(str(boss.get("name", "")).is_empty())
		assert_false(str(boss.get("description", "")).is_empty())
		assert_false(boss_ids.has(boss_id))
		assert_false(mechanics.has(mechanic))
		boss_ids.append(boss_id)
		mechanics.append(mechanic)
	var generator := FloorGenerator.new()
	var picked_ids: Dictionary = {}
	for seed_value in range(0, 40):
		for floor_number in [4, 8, 12, 16]:
			var first := generator.generate(seed_value, floor_number, _fresh_state())
			var second := generator.generate(seed_value, floor_number, _fresh_state())
			assert_equal(first.floor_type, FloorData.FloorType.BOSS)
			assert_equal(first.boss_id, second.boss_id)
			assert_equal(first.boss_mechanic, second.boss_mechanic)
			assert_equal(first.boss_name, second.boss_name)
			assert_equal(first.boss_name, second.boss_name)
			assert_false(first.boss_id == &"")
			assert_false(first.boss_mechanic == &"")
			assert_false(first.boss_description.is_empty())
			picked_ids[first.boss_id] = true
			if first.boss_mechanic == BossCatalog.MECHANIC_BAN_COLOR:
				assert_true(
					first.boss_color == GridManager.PieceType.RED
					or first.boss_color == GridManager.PieceType.BLUE
					or first.boss_color == GridManager.PieceType.GREEN
				)
			if first.boss_mechanic == BossCatalog.MECHANIC_TURN_TAX:
				assert_equal(
					first.turn_limit,
					maxi(FloorGenerator.turn_limit_for_floor(floor_number) - first.boss_param, 2)
				)
			var rebuilt := FloorData.from_dict(first.to_dict())
			assert_equal(rebuilt.boss_id, first.boss_id)
			assert_equal(rebuilt.boss_mechanic, first.boss_mechanic)
			assert_equal(rebuilt.boss_name, first.boss_name)
			assert_equal(rebuilt.boss_description, first.boss_description)
			assert_equal(rebuilt.boss_color, first.boss_color)
			assert_equal(rebuilt.boss_param, first.boss_param)
			assert_equal(rebuilt.turn_limit, first.turn_limit)
	assert_true(picked_ids.size() >= 5)


func test_floor_generates_and_serializes_special_cells() -> void:
	var generator := FloorGenerator.new()
	for seed_value in TEST_SEEDS:
		for floor_number in [1, 2, 3, 4, 8, 12]:
			var data := generator.generate(seed_value, floor_number, _fresh_state())
			assert_true(data.special_cells.size() >= 1)
			assert_true(data.special_cells.size() <= 6)
			var occupied: Dictionary = {}
			for entry in data.special_cells:
				var cell := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
				var kind := StringName(str(entry.get("kind", "")))
				assert_true(cell.x >= 0 and cell.x < data.board_size.x)
				assert_true(cell.y >= 0 and cell.y < data.board_size.y)
				assert_false(occupied.has(cell))
				occupied[cell] = true
				assert_true(GridManager.SPECIAL_KINDS.has(kind))
			var rebuilt := FloorData.from_dict(data.to_dict())
			assert_equal(rebuilt.special_cells, data.special_cells)


func test_boss_pressure_grows_without_stacking_shutdown_rules() -> void:
	assert_equal(FloorGenerator.boss_target_multiplier(4), 1.35)
	assert_true(is_equal_approx(FloorGenerator.boss_target_multiplier(8), 1.5))
	assert_true(is_equal_approx(FloorGenerator.boss_target_multiplier(12), 1.65))
	var generator := FloorGenerator.new()
	var state := _fresh_state()
	for seed_value in range(60):
		for floor_number in [4, 8, 12]:
			var boss := generator.generate(seed_value, floor_number, state)
			for modifier in boss.modifiers:
				assert_false(generator._is_rule_breaker(modifier))
				assert_false(generator._conflicts_with_boss(modifier, boss.boss_mechanic))
		for floor_number in [9, 10, 11]:
			var normal := generator.generate(seed_value, floor_number, state, int(FloorData.FloorType.NORMAL))
			for modifier in normal.modifiers:
				assert_false(generator._is_rule_breaker(modifier))


func test_color_buyer_penalizes_mono_color_and_empty_decks_deterministically() -> void:
	var mono := RunState.new()
	mono.deck = [&"red_orb", &"red_laser", &"red_frenzy"]
	var found := false
	for seed_value in range(60):
		var boss := BossCatalog.pick_for_floor(seed_value, 12, mono)
		if boss.get("mechanic") == BossCatalog.MECHANIC_BAN_COLOR:
			found = true
			assert_equal(int(boss["color"]), GridManager.PieceType.RED)
			assert_equal(boss, BossCatalog.pick_for_floor(seed_value, 12, mono))
			var empty := BossCatalog.pick_for_floor(seed_value, 12, RunState.new())
			assert_true(GridManager.PIECE_TYPES.has(int(empty["color"])))
	assert_true(found)


func test_early_relief_tapers_without_weakening_late_bosses() -> void:
	var targets := [320, 400, 480, 730, 850, 1130, 1450, 1810]
	var turns := [5, 6, 7, 6, 8, 7, 8, 9]
	for i in targets.size():
		assert_equal(FloorGenerator.base_target_for_floor(i + 1), float(targets[i]))
		assert_equal(FloorGenerator.turn_limit_for_floor(i + 1), turns[i])
	for floor_number in range(8, 21):
		var steps := floor_number - 1
		assert_equal(FloorGenerator.base_target_for_floor(floor_number), float(340 + 70 * steps + 20 * steps * steps))
	for floor_number in [2, 3, 5, 6, 7]:
		var routes := RouteOption.generate_options(123, floor_number)
		assert_equal(routes[0].preview_target, int(FloorGenerator.base_target_for_floor(floor_number)))
