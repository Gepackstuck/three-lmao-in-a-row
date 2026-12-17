extends TestCase

const RunManagerScript := preload("res://scripts/run/run_manager.gd")
const RunPhase := RunManagerScript.RunPhase


func _new_manager():
	return RunManagerScript.new()


func _fresh_state() -> RunState:
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	return state


func _offer(
	type: RewardOffer.Type,
	id: StringName,
	value: int = 0,
	payload: Dictionary = {}
) -> RewardOffer:
	var offer := RewardOffer.new()
	offer.type = type
	offer.id = id
	offer.value = value
	offer.payload = payload
	return offer


func _reward_snapshot(data: FloorData) -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for offer in data.reward_options:
		snapshot.append(offer.to_dict())
	return snapshot


func _assert_same_floor(actual: FloorData, expected: FloorData) -> void:
	assert_equal(actual.floor_type, expected.floor_type)
	assert_equal(actual.board_size, expected.board_size)
	assert_equal(actual.layout, expected.layout)
	assert_equal(actual.initial_gravity_direction, expected.initial_gravity_direction)
	assert_equal(actual.get_modifier_ids(), expected.get_modifier_ids())
	assert_equal(_reward_snapshot(actual), _reward_snapshot(expected))


func test_start_run_initializes_state_and_emits_signals() -> void:
	var manager = _new_manager()
	var events: Array[String] = []
	var started_states: Array[RunState] = []
	var started_floors: Array[FloorData] = []
	var hp_values: Array[Vector2i] = []
	manager.run_started.connect(func(run_state: RunState) -> void:
		events.append("run_started")
		started_states.append(run_state)
	)
	manager.hp_changed.connect(func(current: int, maximum: int) -> void:
		events.append("hp_changed")
		hp_values.append(Vector2i(current, maximum))
	)
	manager.floor_started.connect(func(floor_data: FloorData) -> void:
		events.append("floor_started")
		started_floors.append(floor_data)
	)
	var state: RunState = manager.start_run(12345)
	assert_equal(events, ["run_started", "hp_changed", "floor_started"])
	assert_equal(started_states.size(), 1)
	assert_equal(started_states[0], state)
	assert_equal(hp_values, [Vector2i(30, 30)])
	assert_equal(state.run_seed, 12345)
	assert_equal(state.floor_number, 1)
	assert_equal(state.floors_cleared, 0)
	assert_equal(state.max_hp, RunState.DEFAULT_MAX_HP)
	assert_equal(state.hp, state.max_hp)
	assert_equal(state.gold, 15)
	assert_equal(state.gravity_charges, RunState.DEFAULT_GRAVITY_CHARGES)
	assert_equal(state.max_gravity_charges, RunState.DEFAULT_GRAVITY_CHARGES)
	assert_equal(state.deck, [&"red_orb", &"blue_ice", &"green_growth"])
	assert_equal(state.relic_ids.size(), 0)
	assert_equal(manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	assert_equal(manager.get_run_state(), state)
	var floor_data: FloorData = manager.get_current_floor()
	assert_true(floor_data != null)
	assert_equal(started_floors.size(), 1)
	assert_equal(started_floors[0], floor_data)
	var expected := FloorGenerator.new().generate(12345, 1, state)
	_assert_same_floor(floor_data, expected)
	manager.free()


func test_same_seed_produces_identical_first_floor() -> void:
	var first_manager = _new_manager()
	var second_manager = _new_manager()
	var first_state: RunState = first_manager.start_run(777)
	var second_state: RunState = second_manager.start_run(777)
	assert_equal(first_state.to_dict(), second_state.to_dict())
	_assert_same_floor(first_manager.get_current_floor(), second_manager.get_current_floor())
	first_manager.free()
	second_manager.free()


func test_start_run_generates_random_seed_when_negative() -> void:
	var manager = _new_manager()
	var state: RunState = manager.start_run()
	assert_true(state != null)
	assert_true(state.run_seed >= 0)
	assert_equal(manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	manager.free()


func test_complete_floor_reward_and_advance_lifecycle() -> void:
	var manager = _new_manager()
	manager.start_run(2024)
	var cleared_floors: Array[int] = []
	var started_floors: Array[FloorData] = []
	manager.floor_cleared.connect(func(floor_number: int) -> void: cleared_floors.append(floor_number))
	manager.floor_started.connect(func(floor_data: FloorData) -> void: started_floors.append(floor_data))
	assert_true(manager.complete_floor())
	assert_equal(manager.get_phase(), RunPhase.REWARD_PICK)
	assert_equal(cleared_floors, [1])
	var state: RunState = manager.get_run_state()
	assert_equal(state.floors_cleared, 1)
	var floor_one: FloorData = manager.get_current_floor()
	assert_equal(floor_one.floor_number, 1)
	assert_true(manager.advance_floor() == null)
	assert_equal(manager.get_phase(), RunPhase.REWARD_PICK)
	assert_equal(state.floor_number, 1)
	var chosen: RewardOffer = manager.choose_reward(0)
	assert_true(chosen != null)
	assert_true(manager.choose_reward(1) == null)
	assert_equal(manager.choose_reward(-1), null)
	assert_false(manager.complete_floor())
	var floor_two: FloorData = manager.advance_floor()
	assert_true(floor_two != null)
	assert_equal(state.floor_number, 2)
	assert_equal(started_floors.back(), floor_two)
	assert_true(manager.advance_floor() == null)
	var expected_phase := RunPhase.FLOOR_ACTIVE
	if floor_two.floor_type == FloorData.FloorType.SHOP:
		expected_phase = RunPhase.SHOP
	elif floor_two.floor_type == FloorData.FloorType.EVENT:
		expected_phase = RunPhase.EVENT
	assert_equal(manager.get_phase(), expected_phase)
	var expected_two := FloorGenerator.new().generate(2024, 2, state)
	_assert_same_floor(floor_two, expected_two)
	manager.free()


func test_apply_reward_handles_all_offer_types() -> void:
	var manager = _new_manager()
	manager.start_run(5)
	var state: RunState = manager.get_run_state()
	var hp_events: Array[Vector2i] = []
	manager.hp_changed.connect(func(current: int, maximum: int) -> void:
		hp_events.append(Vector2i(current, maximum))
	)
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.GOLD, RewardOffer.GOLD_ID, 12)))
	assert_equal(state.gold, 27)
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.CARD, &"yellow_bolt")))
	assert_equal(state.deck.back(), &"yellow_bolt")
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.RELIC, &"free_lever")))
	assert_equal(state.relic_ids, [&"free_lever"])
	assert_false(manager.apply_reward(_offer(RewardOffer.Type.RELIC, &"free_lever")))
	assert_equal(state.relic_ids.size(), 1)
	state.hp = 10
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.UPGRADE, RewardOffer.UPGRADE_HEAL_ID, 8)))
	assert_equal(state.hp, 18)
	assert_equal(hp_events.back(), Vector2i(18, 30))
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.UPGRADE, RewardOffer.UPGRADE_MAX_HP_ID, 5)))
	assert_equal(state.max_hp, 35)
	assert_equal(state.hp, 23)
	assert_equal(hp_events.back(), Vector2i(23, 35))
	assert_true(manager.apply_reward(
		_offer(RewardOffer.Type.UPGRADE, RewardOffer.UPGRADE_GRAVITY_CHARGE_ID, 1)
	))
	assert_equal(state.max_gravity_charges, 4)
	assert_equal(state.gravity_charges, 4)
	assert_true(manager.apply_reward(_offer(
		RewardOffer.Type.UPGRADE,
		RewardOffer.UPGRADE_CARD_ID,
		0,
		{"from": &"red_orb", "to": &"red_laser"}
	)))
	assert_equal(state.deck[0], &"red_laser")
	assert_false(manager.apply_reward(_offer(
		RewardOffer.Type.UPGRADE,
		RewardOffer.UPGRADE_CARD_ID,
		0,
		{"from": &"orange_ram", "to": &"orange_avalanche"}
	)))
	assert_false(manager.apply_reward(_offer(RewardOffer.Type.UPGRADE, &"unknown", 1)))
	assert_false(manager.apply_reward(null))
	assert_equal(hp_events.size(), 2)
	manager.free()


func test_damage_and_death_emit_result_and_clear_run_state() -> void:
	var manager = _new_manager()
	manager.start_run(123)
	var state: RunState = manager.get_run_state()
	manager.apply_reward(_offer(RewardOffer.Type.GOLD, RewardOffer.GOLD_ID, 20))
	var hp_events: Array[Vector2i] = []
	var results: Array[RunResult] = []
	manager.hp_changed.connect(func(current: int, maximum: int) -> void:
		hp_events.append(Vector2i(current, maximum))
	)
	manager.run_ended.connect(func(result: RunResult) -> void: results.append(result))
	manager.apply_damage(10)
	assert_equal(state.hp, 20)
	assert_equal(hp_events, [Vector2i(20, 30)])
	assert_equal(manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	assert_equal(results.size(), 0)
	manager.apply_damage(100)
	assert_equal(hp_events, [Vector2i(20, 30), Vector2i(0, 30)])
	assert_equal(results.size(), 1)
	assert_equal(manager.get_phase(), RunPhase.RUN_OVER)
	assert_equal(manager.get_run_state(), null)
	assert_equal(manager.get_current_floor(), null)
	var result := results[0]
	assert_false(result.victory)
	assert_equal(result.run_seed, 123)
	assert_equal(result.floors_cleared, 0)
	assert_equal(result.final_gold, 35)
	assert_equal(result.meta_currency_gained, 35)
	assert_equal(result.final_state["hp"], 0)
	assert_equal(result.final_state["gold"], 35)
	assert_equal(manager.get_last_result(), result)
	manager.apply_damage(5)
	manager.end_run(true)
	assert_equal(hp_events.size(), 2)
	assert_equal(results.size(), 1)
	assert_equal(manager.get_last_result(), result)
	manager.free()


func test_victory_after_final_floor() -> void:
	var manager = _new_manager()
	var started_floors: Array[int] = []
	var results: Array[RunResult] = []
	manager.floor_started.connect(func(floor_data: FloorData) -> void:
		started_floors.append(floor_data.floor_number)
	)
	manager.run_ended.connect(func(result: RunResult) -> void: results.append(result))
	manager.start_run(999)
	var safety := 0
	while manager.get_phase() != RunPhase.RUN_OVER and safety < 30:
		safety += 1
		assert_true(manager.complete_floor())
		if manager.get_phase() == RunPhase.RUN_OVER:
			break
		assert_equal(manager.get_phase(), RunPhase.REWARD_PICK)
		assert_true(manager.choose_reward(0) != null)
		assert_true(manager.advance_floor() != null)
	assert_equal(safety, RunManagerScript.DEFAULT_MAX_FLOORS)
	var expected_floors: Array[int] = []
	for floor_number in range(1, RunManagerScript.DEFAULT_MAX_FLOORS + 1):
		expected_floors.append(floor_number)
	assert_equal(started_floors, expected_floors)
	assert_equal(results.size(), 1)
	var result := results[0]
	assert_true(result.victory)
	assert_equal(result.floors_cleared, RunManagerScript.DEFAULT_MAX_FLOORS)
	assert_equal(result.run_seed, 999)
	assert_equal(result.meta_currency_gained, result.final_gold + RunManagerScript.DEFAULT_MAX_FLOORS * 5 + 25)
	assert_equal(manager.get_phase(), RunPhase.RUN_OVER)
	assert_equal(manager.get_run_state(), null)
	assert_equal(manager.get_last_result(), result)
	manager.free()


func test_start_run_after_death_resets_run_state() -> void:
	var manager = _new_manager()
	manager.start_run(321)
	manager.apply_reward(_offer(RewardOffer.Type.GOLD, RewardOffer.GOLD_ID, 30))
	manager.apply_reward(_offer(RewardOffer.Type.RELIC, &"stone_heart"))
	manager.apply_damage(999)
	assert_equal(manager.get_phase(), RunPhase.RUN_OVER)
	var state: RunState = manager.start_run(654)
	assert_equal(manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	assert_equal(state.run_seed, 654)
	assert_equal(state.floor_number, 1)
	assert_equal(state.floors_cleared, 0)
	assert_equal(state.gold, 15)
	assert_equal(state.hp, state.max_hp)
	assert_equal(state.hp, RunState.DEFAULT_MAX_HP)
	assert_equal(state.relic_ids.size(), 0)
	assert_equal(state.deck, [&"red_orb", &"blue_ice", &"green_growth"])
	assert_equal(state.gravity_charges, RunState.DEFAULT_GRAVITY_CHARGES)
	assert_equal(manager.get_last_result(), null)
	manager.free()


func test_wrong_phase_calls_are_rejected() -> void:
	var manager = _new_manager()
	assert_true(manager.advance_floor() == null)
	assert_true(manager.get_run_state() == null)
	var state: RunState = manager.start_run(11)
	assert_true(manager.advance_floor() == null)
	assert_true(manager.choose_reward(0) == null)
	manager.complete_floor()
	assert_false(manager.complete_floor())
	manager.choose_reward(0)
	manager.advance_floor()
	assert_equal(manager.get_run_state(), state)
	assert_equal(state.floor_number, 2)
	manager.free()


func test_run_layer_has_no_disk_writes_or_meta_dependencies() -> void:
	var files := DirAccess.get_files_at("res://scripts/run")
	var checked := 0
	for file_name in files:
		if not file_name.ends_with(".gd"):
			continue
		var source := FileAccess.get_file_as_string("res://scripts/run/" + file_name)
		checked += 1
		assert_false(source.contains("FileAccess"), "%s must not use FileAccess." % file_name)
		assert_false(
			source.to_lower().contains("meta_progression"),
			"%s must not reference meta_progression." % file_name
		)
	assert_true(checked >= 7)


func test_score_turns_and_timeout_damage() -> void:
	var manager = _new_manager()
	manager.start_run(777)
	var state: RunState = manager.get_run_state()
	assert_true(manager.get_target_score() > 0)
	assert_true(manager.get_turn_limit() > 0)
	var cleared_signals: Array[int] = []
	manager.floor_cleared.connect(func(floor_number: int) -> void: cleared_signals.append(floor_number))
	manager.add_score(30)
	assert_equal(manager.get_floor_score(), 30)
	manager.finish_turn()
	assert_equal(manager.get_turns_used(), 1)
	assert_equal(state.hp, state.max_hp)
	assert_equal(manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	manager.add_score(manager.get_target_score())
	manager.finish_turn()
	assert_equal(cleared_signals, [1])
	assert_equal(manager.get_phase(), RunPhase.REWARD_PICK)
	var overdue_manager = _new_manager()
	overdue_manager.start_run(778)
	var overdue_state: RunState = overdue_manager.get_run_state()
	var limit: int = overdue_manager.get_turn_limit()
	for index in limit:
		overdue_manager.finish_turn()
	assert_equal(overdue_state.hp, overdue_state.max_hp)
	assert_equal(overdue_manager.get_turns_used(), limit)
	overdue_manager.finish_turn()
	assert_equal(overdue_state.hp, overdue_state.max_hp - overdue_manager.get_timeout_damage())
	assert_equal(overdue_manager.apply_timeout_damage(), overdue_manager.get_timeout_damage())
	assert_equal(overdue_manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	manager.free()
	overdue_manager.free()


func test_floor_shard_grants_and_shard_reward() -> void:
	var manager = _new_manager()
	var granted: Array[StringName] = []
	manager.shards_granted.connect(func(ids: Array[StringName]) -> void: granted.append_array(ids))
	manager.start_run(321)
	var state: RunState = manager.get_run_state()
	assert_equal(state.shard_ids.size(), 1)
	assert_equal(granted.size(), 1)
	manager.complete_floor()
	manager.choose_reward(0)
	manager.advance_floor()
	assert_true(state.shard_ids.size() >= 2)
	var before_reward := state.shard_ids.size()
	var shard_offer := RewardOffer.new()
	shard_offer.type = RewardOffer.Type.SHARD
	shard_offer.id = &"shard_score_lens"
	shard_offer.payload = {"shard_id": &"shard_score_lens"}
	var granted_before := granted.size()
	assert_true(manager.apply_reward(shard_offer))
	assert_equal(state.shard_ids.size(), before_reward + 1)
	assert_equal(granted.size(), granted_before + 1)
	assert_equal(granted.back(), &"shard_score_lens")
	manager.free()


func test_loadout_applies_and_snapshot_restore() -> void:
	var manager = _new_manager()
	manager.start_run(99, {
		"max_hp": 40,
		"gravity_charges": 5,
		"gold": 7,
		"deck": [&"red_orb"],
		"relics": [&"charge_core"],
	})
	var state: RunState = manager.get_run_state()
	assert_equal(state.max_hp, 40)
	assert_equal(state.hp, 40)
	assert_equal(state.gold, 22)
	assert_equal(state.deck, [&"red_orb"])
	assert_equal(state.relic_ids, [&"charge_core"])
	assert_equal(state.max_gravity_charges, 6)
	assert_equal(state.gravity_charges, 6)
	manager.add_score(15)
	manager.finish_turn()
	var snapshot: Dictionary = manager.capture_snapshot()
	var score_before: int = manager.get_floor_score()
	var turns_before: int = manager.get_turns_used()
	manager.add_score(50)
	state.add_gold(10)
	state.take_damage(5)
	manager.finish_turn()
	assert_true(manager.restore_snapshot(snapshot))
	assert_equal(manager.get_floor_score(), score_before)
	assert_equal(manager.get_turns_used(), turns_before)
	assert_equal(manager.get_run_state().gold, 22)
	assert_equal(manager.get_run_state().hp, 40)
	assert_equal(manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	manager.free()


func test_ascension_scales_target_and_turns() -> void:
	var normal = _new_manager()
	normal.start_run(4242)
	var normal_floor: FloorData = normal.get_current_floor()
	var normal_target: int = normal.get_target_score()
	var normal_limit: int = normal.get_turn_limit()
	normal.free()
	var hard = _new_manager()
	hard.start_run(4242, {"ascension": 4})
	var hard_floor: FloorData = hard.get_current_floor()
	assert_equal(hard.ascension_level, 4)
	assert_true(hard_floor.target_score > normal_target)
	assert_equal(hard.get_target_score(), int(round(float(normal_target) * (1.0 + 0.08 * 4.0) / 10.0)) * 10)
	assert_equal(hard.get_turn_limit(), normal_limit)
	hard.free()
	var extreme = _new_manager()
	extreme.start_run(4242, {
		"ascension": RunSetupCatalog.max_stake_level(),
		"deck_id": &"purple",
		"gravity_charges": 3,
	})
	var extreme_state: RunState = extreme.get_run_state()
	assert_equal(extreme_state.deck_id, &"purple")
	assert_equal(extreme_state.max_gravity_charges, 2)
	assert_equal(extreme.get_turn_limit(), maxi(normal_limit - 1, 3))
	var extreme_result: RunResult = extreme.end_run(false)
	assert_equal(extreme_result.deck_id, &"purple")
	extreme.free()


func test_deck_passives_and_stake_rules_depend_on_deck() -> void:
	var base_effects := RunSetupCatalog.stake_effects_for(&"base", 1)
	var red_effects := RunSetupCatalog.stake_effects_for(&"red", 1)
	var purple_effects := RunSetupCatalog.stake_effects_for(&"purple", 1)
	assert_equal(int(base_effects["target_bonus_percent"]), 8)
	assert_equal(int(red_effects["target_bonus_percent"]), 9)
	assert_equal(int(purple_effects["target_bonus_percent"]), 7)
	assert_equal(int(RunSetupCatalog.stake_effects_for(&"base", 2)["turn_penalty"]), 0)
	assert_equal(int(RunSetupCatalog.stake_effects_for(&"ice", 2)["turn_penalty"]), 0)
	assert_equal(int(RunSetupCatalog.stake_effects_for(&"base", 6)["turn_penalty"]), 0)
	assert_equal(int(RunSetupCatalog.stake_effects_for(&"base", 7)["turn_penalty"]), 1)
	assert_equal(int(RunSetupCatalog.stake_effects_for(&"purple", 3)["charge_penalty"]), 1)
	assert_equal(int(RunSetupCatalog.stake_effects_for(&"red", 3)["charge_penalty"]), 0)
	var yellow = _new_manager()
	yellow.start_run(101, {"deck_id": &"yellow", "ascension": 4})
	var yellow_state: RunState = yellow.get_run_state()
	assert_equal(yellow_state.free_shop_rerolls_per_shop, 0)
	assert_equal(yellow_state.gold, 10)
	yellow.free()
	var red = _new_manager()
	red.start_run(102, {"deck_id": &"red"})
	var red_state: RunState = red.get_run_state()
	assert_equal(red_state.max_gravity_charges, RunState.DEFAULT_GRAVITY_CHARGES + 1)
	red.free()
	var orange = _new_manager()
	orange.start_run(103, {"deck_id": &"orange"})
	assert_equal(orange.get_turn_limit(), FloorGenerator.turn_limit_for_floor(1) + 1)
	orange.free()
	var base = _new_manager()
	base.start_run(104, {"deck_id": &"base"})
	var base_state: RunState = base.get_run_state()
	assert_equal(base_state.free_shop_rerolls_per_shop, 1)
	assert_equal(base_state.gold, 15)
	assert_equal(base_state.cascade_score_bonus, 0)
	base.free()
	var growth = _new_manager()
	growth.start_run(105, {"deck_id": &"growth"})
	assert_equal(growth.get_run_state().cascade_score_bonus, 15)
	growth.free()
	var purple = _new_manager()
	purple.start_run(106, {"deck_id": &"purple"})
	assert_equal(purple.get_run_state().cascade_charge_perk, 1)
	purple.free()
	var ice = _new_manager()
	ice.start_run(107, {"deck_id": &"ice"})
	assert_equal(ice.get_run_state().ice_break_bonus_extra, 30)
	ice.free()


func test_daily_metadata_is_captured_in_state_and_result() -> void:
	var manager = _new_manager()
	manager.start_run(777, {
		"ascension": 2,
		"is_daily": true,
		"daily_date": "2026-12-14",
	})
	var state: RunState = manager.get_run_state()
	assert_true(state.is_daily)
	assert_equal(state.daily_date, "2026-12-14")
	assert_equal(state.ascension_level, 2)
	var snapshot: Dictionary = manager.capture_snapshot()
	state.daily_date = "broken"
	assert_true(manager.restore_snapshot(snapshot))
	assert_equal(manager.get_run_state().daily_date, "2026-12-14")
	assert_true(manager.get_run_state().is_daily)
	var result: RunResult = manager.end_run(false)
	assert_true(result.is_daily)
	assert_equal(result.daily_date, "2026-12-14")
	assert_equal(result.ascension_level, 2)
	manager.free()


func test_route_options_offer_normal_elite_skip_and_boss() -> void:
	var early_options := RouteOption.generate_options(12345, 2, 12)
	assert_equal(early_options.size(), 2)
	assert_equal(early_options[0].kind, RouteOption.Kind.NORMAL)
	assert_equal(early_options[0].target_floor, 2)
	assert_equal(early_options[1].kind, RouteOption.Kind.SKIP)
	assert_equal(early_options[1].target_floor, 3)
	var options := RouteOption.generate_options(12345, 3, 12)
	assert_equal(options.size(), 2)
	assert_equal(options[0].kind, RouteOption.Kind.NORMAL)
	assert_equal(options[0].target_floor, 3)
	assert_equal(options[1].kind, RouteOption.Kind.ELITE)
	assert_false(options.any(func(option: RouteOption) -> bool:
		return option.kind == RouteOption.Kind.SKIP
	))
	var mid_options := RouteOption.generate_options(12345, 5, 12)
	assert_equal(mid_options.size(), 3)
	assert_equal(mid_options[2].kind, RouteOption.Kind.SKIP)
	assert_equal(mid_options[2].target_floor, 6)
	assert_false(mid_options[2].tag_id == &"")
	assert_false(mid_options[2].tag_title.is_empty())
	assert_false(mid_options[2].tag_description.is_empty())
	var boss_options := RouteOption.generate_options(12345, 4, 12)
	assert_equal(boss_options.size(), 1)
	assert_equal(boss_options[0].kind, RouteOption.Kind.BOSS)


func test_route_choice_forces_floor_type_and_skip_jumps_floor() -> void:
	var normal_manager = _new_manager()
	normal_manager.start_run(2024)
	normal_manager.complete_floor()
	normal_manager.choose_reward(0)
	var normal_options := normal_manager.get_route_options()
	var normal_floor: FloorData = normal_manager.advance_through_route(normal_options[0])
	assert_equal(normal_floor.floor_type, FloorData.FloorType.NORMAL)
	assert_equal(normal_manager.get_run_state().floor_number, 2)
	normal_manager.free()
	var elite_manager = _new_manager()
	elite_manager.start_run(2024)
	elite_manager.complete_floor()
	elite_manager.choose_reward(0)
	var early_options := elite_manager.get_route_options()
	assert_false(early_options.any(func(option: RouteOption) -> bool:
		return option.kind == RouteOption.Kind.ELITE
	))
	elite_manager.advance_through_route(early_options[0])
	elite_manager.complete_floor()
	elite_manager.choose_reward(0)
	var elite_options := elite_manager.get_route_options()
	assert_equal(elite_options[1].kind, RouteOption.Kind.ELITE)
	var elite_floor: FloorData = elite_manager.advance_through_route(elite_options[1])
	assert_equal(elite_floor.floor_type, FloorData.FloorType.ELITE)
	assert_equal(elite_manager.get_run_state().floor_number, 3)
	elite_manager.free()
	var skip_manager = _new_manager()
	skip_manager.start_run(2024)
	skip_manager.complete_floor()
	skip_manager.choose_reward(0)
	var skip_options := skip_manager.get_route_options()
	var state_before: RunState = skip_manager.get_run_state()
	var cleared_before: int = state_before.floors_cleared
	var skip_floor: FloorData = skip_manager.advance_through_route(skip_options[1])
	assert_true(skip_floor != null)
	assert_equal(skip_manager.get_run_state().floor_number, 3)
	assert_equal(skip_manager.get_run_state().floors_cleared, cleared_before)
	skip_manager.free()


func test_run_setup_catalog_offers_valid_decks_and_stakes() -> void:
	var decks := RunSetupCatalog.all_decks()
	assert_true(decks.size() >= 4)
	var deck_ids: Array[StringName] = []
	for deck in decks:
		var deck_id: StringName = deck.get("id", &"")
		assert_false(deck_id == &"")
		assert_false(deck_ids.has(deck_id))
		deck_ids.append(deck_id)
		assert_false(str(deck.get("title", "")).is_empty())
		assert_false(str(deck.get("description", "")).is_empty())
		var cards_value: Variant = deck.get("cards", [])
		assert_true(cards_value is Array)
		if cards_value is Array:
			var cards: Array = cards_value
			assert_equal(cards.size(), 3)
			for card_value in cards:
				assert_true(CardCatalog.get_card(StringName(str(card_value))) != null)
	var stakes := RunSetupCatalog.all_stakes()
	assert_true(stakes.size() >= 4)
	for index in stakes.size():
		var stake: Dictionary = stakes[index]
		assert_equal(int(stake.get("level", -1)), index)
		assert_false(str(stake.get("title", "")).is_empty())
		assert_false(str(stake.get("description", "")).is_empty())
	assert_equal(int(RunSetupCatalog.stake_by_level(99).get("level", -1)), stakes.size() - 1)


func test_preview_match_group_exposes_card_contributions() -> void:
	var state := _fresh_state()
	var manager := DeckManager.new(null, null, state, EventRNG.new(0, 1))
	var group := MatchThreeLogic.MatchGroup.new()
	group.piece_type = GridManager.PieceType.RED
	group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	group.tier = MatchThreeLogic.Tier.BASE
	var preview := manager.preview_match_group(group)
	assert_equal(int(preview.get("chips", 0)), 30)
	assert_equal(int(preview.get("mult", 0)), 2)
	assert_equal(int(preview.get("score", 0)), 60)
	var cards_value: Variant = preview.get("cards", [])
	assert_true(cards_value is Array)
	if cards_value is Array:
		var cards: Array = cards_value
		assert_equal(cards.size(), 1)
		if cards.size() == 1 and cards[0] is Dictionary:
			var card: Dictionary = cards[0]
			assert_equal(StringName(str(card.get("card_id", ""))), &"red_orb")
			assert_equal(int(card.get("mult", 0)), 1)


func test_saved_run_roundtrip_restores_floor_and_state() -> void:
	var manager = _new_manager()
	manager.start_run(777)
	manager.add_score(40)
	manager.finish_turn()
	var snapshot: Dictionary = manager.capture_snapshot()
	var original_floor: FloorData = manager.get_current_floor()
	assert_true(snapshot.has("floor"))
	var restored = _new_manager()
	assert_true(restored.restore_saved_run(snapshot))
	assert_equal(restored.get_phase(), manager.get_phase())
	assert_equal(restored.get_floor_score(), 40)
	assert_equal(restored.get_turns_used(), 1)
	assert_equal(restored.get_target_score(), manager.get_target_score())
	assert_equal(restored.get_run_state().to_dict(), manager.get_run_state().to_dict())
	assert_equal(restored.get_current_floor().to_dict(), original_floor.to_dict())
	manager.free()
	restored.free()


func test_boss_floors_have_names_and_signature_rules() -> void:
	var generator := FloorGenerator.new()
	for floor_number in [4, 8, 12]:
		var data := generator.generate(12345, floor_number, _fresh_state())
		assert_equal(data.floor_type, FloorData.FloorType.BOSS)
		assert_false(data.boss_name.is_empty())
		assert_equal(data.modifiers.size(), FloorGenerator.MIN_MODIFIERS)
	var rebuilt := FloorData.from_dict(generator.generate(12345, 8, _fresh_state()).to_dict())
	assert_false(rebuilt.boss_name.is_empty())
	assert_false(rebuilt.boss_id == &"")
	assert_false(rebuilt.boss_mechanic == &"")
	assert_false(rebuilt.boss_description.is_empty())
	assert_equal(rebuilt.floor_type, FloorData.FloorType.BOSS)


func test_endless_mode_continues_past_final_floor() -> void:
	var manager = _new_manager()
	var state: RunState = manager.start_run(4242, {"endless": true})
	assert_true(state.endless)
	for floor_index in 12:
		manager.add_score(manager.get_target_score())
		manager.finish_turn()
		assert_equal(manager.get_phase(), RunPhase.REWARD_PICK)
		manager.choose_reward(0)
		if floor_index < 11:
			var options: Array[RouteOption] = manager.get_route_options()
			assert_true(options.size() >= 1)
			manager.advance_through_route(options[0])
			assert_equal(manager.get_run_state().floor_number, floor_index + 2)
	assert_true(manager.get_run_state() != null)
	var next_options: Array[RouteOption] = manager.get_route_options()
	assert_true(next_options.size() >= 2)
	var next_floor: FloorData = manager.advance_through_route(next_options[0])
	assert_true(next_floor != null)
	assert_equal(next_floor.floor_number, 13)
	assert_equal(manager.get_run_state().floor_number, 13)
	manager.free()


func test_route_options_scale_tags_and_report_tradeoffs() -> void:
	var seen_tags: Array[StringName] = []
	for floor_number in [2, 5, 6, 9, 10]:
		var found_skip := false
		for seed_value in range(0, 120):
			var options := RouteOption.generate_options(seed_value, floor_number, 12, 1.5)
			var normal_option: RouteOption = null
			var skip_option: RouteOption = null
			for option in options:
				if option.kind == RouteOption.Kind.NORMAL:
					normal_option = option
				elif option.kind == RouteOption.Kind.SKIP:
					skip_option = option
			if skip_option == null:
				continue
			found_skip = true
			assert_equal(skip_option.skipped_floor, floor_number)
			assert_equal(skip_option.target_floor, floor_number + 1)
			assert_equal(
				skip_option.skipped_gold_loss,
				FloorGenerator.BASE_CLEAR_GOLD + floor_number * FloorGenerator.CLEAR_GOLD_PER_FLOOR
			)
			var expected_growth := roundi(
				(float(skip_option.preview_target) / float(normal_option.preview_target) - 1.0) * 100.0
			)
			assert_equal(skip_option.target_growth_percent, expected_growth)
			if not seen_tags.has(skip_option.tag_id):
				seen_tags.append(skip_option.tag_id)
			match skip_option.tag_id:
				RouteOption.TAG_GOLD:
					assert_equal(skip_option.value, 20 + 3 * floor_number)
				RouteOption.TAG_TURN:
					assert_equal(skip_option.value, 1)
					assert_true(skip_option.tag_description.contains("+1"))
					assert_true(skip_option.skip_penalty_text.is_empty())
					assert_false(skip_option.description.contains("-1"))
				RouteOption.TAG_UPGRADE:
					assert_equal(skip_option.value, 1)
					assert_true(skip_option.tag_description.to_lower().contains("выбери"))
				RouteOption.TAG_CASCADE:
					assert_equal(skip_option.value, 1)
					assert_true(skip_option.tag_description.contains("бесплатн"))
			assert_false(skip_option.tag_title.is_empty())
		assert_true(found_skip)
	assert_equal(seen_tags.size(), 4)
	for skipped_floor in [3, 7, 11]:
		var pre_boss_options := RouteOption.generate_options(12345, skipped_floor, 12)
		assert_false(pre_boss_options.any(func(option: RouteOption) -> bool:
			return option.kind == RouteOption.Kind.SKIP
		))
	var elite_options := RouteOption.generate_options(12345, 5, 12)
	var elite_option: RouteOption = null
	for option in elite_options:
		if option.kind == RouteOption.Kind.ELITE:
			elite_option = option
	assert_true(elite_option != null)
	if elite_option != null:
		assert_equal(elite_option.elite_gold_bonus, FloorGenerator.elite_clear_gold_bonus(5))
		var normal_option_for_elite: RouteOption = null
		for option in elite_options:
			if option.kind == RouteOption.Kind.NORMAL:
				normal_option_for_elite = option
		if normal_option_for_elite != null:
			var expected_elite_growth := roundi(
				(float(elite_option.preview_target) / float(normal_option_for_elite.preview_target) - 1.0) * 100.0
			)
			assert_equal(elite_option.target_growth_percent, expected_elite_growth)
		assert_true(elite_option.description.contains("+%d" % elite_option.elite_gold_bonus))
		assert_true(FloorGenerator.clear_gold_base(5, FloorData.FloorType.ELITE)
			> FloorGenerator.clear_gold_base(5, FloorData.FloorType.NORMAL))


func _manual_skip_option(tag_id: StringName, value: int) -> RouteOption:
	var option := RouteOption.new()
	option.kind = RouteOption.Kind.SKIP
	option.skipped_floor = 2
	option.target_floor = 3
	option.tag_id = tag_id
	option.value = value
	option.tag_title = "TEST"
	option.tag_description = "TEST"
	return option


func test_skip_tags_apply_through_run_manager_and_serialize() -> void:
	var gold_manager = _new_manager()
	gold_manager.start_run(77)
	gold_manager.complete_floor()
	gold_manager.choose_reward(0)
	var gold_before: int = gold_manager.get_run_state().gold
	gold_manager.advance_through_route(_manual_skip_option(RouteOption.TAG_GOLD, 45))
	assert_equal(gold_manager.get_run_state().gold, gold_before + 45)
	assert_equal(gold_manager.get_run_state().floor_number, 3)
	var skipped_floor: FloorData = gold_manager.get_current_floor()
	assert_true(skipped_floor.get_modifier_ids().has(&"curse_turn"))
	assert_equal(
		skipped_floor.turn_limit,
		FloorGenerator.turn_limit_for_floor(3) - 1
	)
	gold_manager.free()
	var turn_manager = _new_manager()
	turn_manager.start_run(78)
	turn_manager.complete_floor()
	turn_manager.choose_reward(0)
	var turn_state: RunState = turn_manager.get_run_state()
	turn_manager._apply_skip_tag(_manual_skip_option(RouteOption.TAG_TURN, 2))
	assert_equal(turn_state.pending_route_turns, 2)
	assert_equal(turn_state.pending_floor_curse_id, &"", "Turn skip replaces the speed penalty instead of cancelling it out")
	turn_state.pending_route_turns = 0
	turn_manager.advance_through_route(_manual_skip_option(RouteOption.TAG_TURN, 2))
	assert_equal(turn_manager.get_run_state().pending_route_turns, 2)
	var snapshot: Dictionary = turn_manager.capture_snapshot()
	var restored_state := RunState.from_dict(snapshot["run_state"])
	assert_equal(restored_state.pending_route_turns, 2)
	turn_manager.free()
	var upgrade_manager = _new_manager()
	upgrade_manager.start_run(79)
	upgrade_manager.complete_floor()
	upgrade_manager.choose_reward(0)
	upgrade_manager.advance_through_route(_manual_skip_option(RouteOption.TAG_UPGRADE, 2))
	assert_equal(upgrade_manager.get_run_state().pending_route_upgrades, 2)
	upgrade_manager.free()
	var cascade_manager = _new_manager()
	cascade_manager.start_run(80)
	cascade_manager.complete_floor()
	cascade_manager.choose_reward(0)
	cascade_manager.advance_through_route(_manual_skip_option(RouteOption.TAG_CASCADE, 3))
	assert_equal(cascade_manager.get_run_state().pending_route_free_levers, 3)
	cascade_manager.free()


func test_new_starter_deck_passives() -> void:
	var gambler = _new_manager()
	gambler.start_run(303, {"deck_id": &"gambler"})
	var gambler_state: RunState = gambler.get_run_state()
	assert_equal(gambler_state.combo_bonus_multiplier, 2)
	assert_equal(gambler_state.turn_limit_modifier, -1)
	assert_equal(gambler.get_turn_limit(), FloorGenerator.turn_limit_for_floor(1) - 1)
	assert_equal(gambler_state.combo_score_bonus(3, 2), 110)
	assert_equal(RunState.new().combo_score_bonus(3, 2), 55)
	gambler.free()
	var mechanic = _new_manager()
	mechanic.start_run(304, {"deck_id": &"mechanic"})
	var mechanic_state: RunState = mechanic.get_run_state()
	assert_equal(mechanic_state.free_lever_interval, 2)
	assert_equal(mechanic_state.pending_route_free_levers, 0)
	mechanic.complete_floor()
	mechanic.choose_reward(0)
	mechanic.advance_floor()
	assert_equal(mechanic_state.pending_route_free_levers, 1)
	mechanic.free()
	var collector = _new_manager()
	collector.start_run(305, {"deck_id": &"collector"})
	var collector_state: RunState = collector.get_run_state()
	assert_equal(collector_state.target_bonus_percent, 5)
	assert_equal(collector_state.deck.size(), 5)
	assert_equal(collector.get_target_score(), 360)
	var collector_again = _new_manager()
	collector_again.start_run(305, {"deck_id": &"collector"})
	assert_equal(collector_again.get_run_state().deck, collector_state.deck)
	collector_again.free()
	collector.free()


func test_daily_weekly_modifiers_and_puzzle_mode() -> void:
	var daily_a := GameModes.daily_modifier_for_date("2026-12-15")
	var daily_b := GameModes.daily_modifier_for_date("2026-12-15")
	assert_equal(daily_a, daily_b)
	assert_false(str(daily_a.get("id", "")).is_empty())
	assert_false(str(daily_a.get("description", "")).is_empty())
	assert_equal(
		GameModes.daily_modifier_by_id(daily_a.get("id", &"")).get("title", ""),
		daily_a.get("title", "")
	)
	var week_a := GameModes.weekly_challenge("W100")
	var week_b := GameModes.weekly_challenge("W100")
	assert_equal(week_a, week_b)
	assert_false(str(week_a.get("title", "")).is_empty())
	assert_false(str(week_a.get("description", "")).is_empty())
	assert_equal(GameModes.weekly_key_for_date("2026-12-15"), GameModes.weekly_key_for_date("2026-12-15"))
	var daily_manager = _new_manager()
	var daily_loadout := {
		"deck_id": &"base",
		"is_daily": true,
		"daily_date": "2026-12-15",
		"daily_modifier": {
			"id": &"test_gold",
			"title": "ТЕСТ",
			"description": "ТЕСТ",
			"effect": &"start_gold",
			"value": 50,
		},
	}
	daily_manager.start_run(42, daily_loadout)
	var daily_state: RunState = daily_manager.get_run_state()
	assert_true(daily_state.is_daily)
	assert_equal(daily_state.daily_modifier_id, &"test_gold")
	assert_equal(daily_state.daily_modifier_title, "ТЕСТ")
	assert_equal(daily_state.gold, 65)
	daily_manager.free()
	var weekly_manager = _new_manager()
	weekly_manager.start_run(43, {
		"deck_id": &"base",
		"is_weekly": true,
		"weekly_key": "W100",
		"weekly_title": "ТЕСТ НЕДЕЛИ",
		"weekly_rule_text": "ЦЕЛЬ +20%, -1 ХОД, +40 ЗОЛОТА",
		"bonus_target_percent": 20,
		"bonus_turn_modifier": -1,
		"bonus_gold": 40,
	})
	var weekly_state: RunState = weekly_manager.get_run_state()
	assert_true(weekly_state.is_weekly)
	assert_equal(weekly_state.weekly_key, "W100")
	assert_equal(weekly_state.gold, 55)
	assert_equal(weekly_manager.get_target_score(), 410)
	assert_equal(weekly_manager.get_turn_limit(), 4)
	weekly_manager.free()
	var puzzle_manager = _new_manager()
	var puzzle_state: RunState = puzzle_manager.start_puzzle(&"first_steps")
	assert_true(puzzle_state.is_puzzle)
	assert_equal(puzzle_state.puzzle_id, &"first_steps")
	assert_equal(puzzle_manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	var puzzle_floor: FloorData = puzzle_manager.get_current_floor()
	assert_equal(puzzle_floor.board_size, PuzzleCatalog.PUZZLE_SIZE)
	assert_equal(puzzle_floor.target_score, 220)
	assert_equal(puzzle_floor.turn_limit, 4)
	assert_equal(puzzle_floor.special_cells.size(), 2)
	assert_true(puzzle_manager.complete_floor())
	assert_equal(puzzle_manager.get_phase(), RunPhase.RUN_OVER)
	var puzzle_result: RunResult = puzzle_manager.get_last_result()
	assert_true(puzzle_result.victory)
	assert_true(puzzle_result.is_puzzle)
	assert_equal(puzzle_result.puzzle_id, &"first_steps")
	assert_false(puzzle_manager.can_continue_endless())
	puzzle_manager.free()


func test_puzzle_catalog_boards_are_playable() -> void:
	var puzzles := PuzzleCatalog.all_puzzles()
	assert_true(puzzles.size() >= 3)
	var ids: Array[StringName] = []
	for puzzle in puzzles:
		var puzzle_id: StringName = puzzle.get("id", &"")
		assert_false(puzzle_id == &"")
		assert_false(ids.has(puzzle_id))
		ids.append(puzzle_id)
		assert_false(str(puzzle.get("title", "")).is_empty())
		var floor_data := PuzzleCatalog.build_floor(puzzle)
		var grid := floor_data.create_grid()
		assert_true(MatchThreeLogic.find_matches(grid).is_empty())
		assert_true(PuzzleStateValidator.has_valid_move(grid))
		assert_false(PuzzleStateValidator.is_soft_locked(grid))
		assert_true(floor_data.target_score > 0)
		assert_true(floor_data.turn_limit > 0)
	assert_true(PuzzleCatalog.puzzle_by_id(&"missing").is_empty())


func test_continue_endless_after_victory_preserves_run() -> void:
	var manager = _new_manager()
	manager.start_run(999)
	var safety := 0
	while manager.get_phase() != RunPhase.RUN_OVER and safety < 30:
		safety += 1
		assert_true(manager.complete_floor())
		if manager.get_phase() == RunPhase.RUN_OVER:
			break
		assert_true(manager.choose_reward(0) != null)
		assert_true(manager.advance_floor() != null)
	var result: RunResult = manager.get_last_result()
	assert_true(result != null and result.victory)
	assert_true(manager.can_continue_endless())
	var deck_before: Array = result.final_state.get("deck", []).duplicate()
	var next_floor: FloorData = manager.continue_endless_after_victory()
	assert_true(next_floor != null)
	assert_equal(next_floor.floor_number, 13)
	var continued_state: RunState = manager.get_run_state()
	assert_true(continued_state != null)
	assert_true(continued_state.endless)
	assert_equal(continued_state.floor_number, 13)
	assert_equal(continued_state.deck.size(), deck_before.size())
	assert_equal(manager.get_phase(), RunPhase.FLOOR_ACTIVE)
	assert_false(manager.can_continue_endless())
	manager.free()


func test_apply_reward_tracks_picked_cards_and_relics() -> void:
	var manager = _new_manager()
	manager.start_run(1515)
	var state: RunState = manager.get_run_state()
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.CARD, &"yellow_bolt")))
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.CARD, &"yellow_bolt")))
	assert_true(manager.apply_reward(_offer(RewardOffer.Type.RELIC, &"gold_magnet")))
	assert_equal(int(state.picked_cards.get("yellow_bolt", 0)), 2)
	assert_equal(int(state.picked_relics.get("gold_magnet", 0)), 1)
	var restored := RunState.from_dict(state.to_dict())
	assert_equal(int(restored.picked_cards.get("yellow_bolt", 0)), 2)
	assert_equal(int(restored.picked_relics.get("gold_magnet", 0)), 1)
	manager.free()


func test_full_deck_stale_rewards_become_claimable_gold() -> void:
	var manager = _new_manager()
	var state: RunState = manager.start_run(1717)
	while not state.is_deck_full():
		state.add_card(&"red_orb")
	manager.get_current_floor().reward_options = [_offer(RewardOffer.Type.CARD, &"blue_ice")]
	assert_true(manager.complete_floor())
	manager.refresh_reward_availability()
	var reward: RewardOffer = manager.get_current_floor().reward_options[0]
	assert_equal(reward.type, RewardOffer.Type.GOLD)
	var gold := state.gold
	assert_true(manager.choose_reward(0) != null)
	assert_true(state.gold > gold)
	assert_equal(state.deck.size(), RunState.MAX_DECK_SIZE)
	manager.free()


func test_route_boss_premium_matches_each_act() -> void:
	for floor_number in [4, 8, 12]:
		var state := RunState.new()
		state.deck = [&"red_orb", &"red_laser", &"green_growth"]
		var options := RouteOption.generate_options(42, floor_number, 12, 1.0, state)
		assert_equal(options.size(), 1)
		var boss := options[0]
		var multiplier := FloorGenerator.boss_target_multiplier(floor_number)
		assert_equal(boss.preview_target, roundi(FloorGenerator.base_target_for_floor(floor_number) * multiplier / 10.0) * 10)
		assert_true(boss.description.contains("x%.2f" % multiplier))
		var picked := BossCatalog.pick_for_floor(42, floor_number, state)
		assert_equal(boss.boss_color, int(picked.get("color", -1)))
