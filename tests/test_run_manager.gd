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
	assert_equal(state.gold, 0)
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
	assert_equal(state.gold, 12)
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
	assert_equal(result.final_gold, 20)
	assert_equal(result.meta_currency_gained, 20)
	assert_equal(result.final_state["hp"], 0)
	assert_equal(result.final_state["gold"], 20)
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
	assert_equal(state.gold, 0)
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
	assert_equal(state.gold, 7)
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
	assert_equal(manager.get_run_state().gold, 7)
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
	assert_equal(hard.get_turn_limit(), maxi(normal_limit - 1, 3))
	hard.free()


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
