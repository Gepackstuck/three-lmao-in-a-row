extends TestCase


func test_meta_currency_formula() -> void:
	assert_equal(RunResult.calculate_meta_currency(0, 0, false), 0)
	assert_equal(RunResult.calculate_meta_currency(15, 2, false), 25)
	assert_equal(RunResult.calculate_meta_currency(15, 2, true), 50)
	assert_equal(RunResult.calculate_meta_currency(-10, 1, false), 5)


func test_run_result_captures_state_snapshot() -> void:
	var state := RunState.new()
	state.run_seed = 4242
	state.floor_number = 3
	state.floors_cleared = 2
	state.gold = 18
	state.hp = 0
	state.deck = [&"red_orb"]
	state.relic_ids = [&"charge_core"]
	var result := RunResult.new(state, false)
	assert_equal(result.run_seed, 4242)
	assert_false(result.victory)
	assert_equal(result.floors_cleared, 2)
	assert_equal(result.final_gold, 18)
	assert_equal(result.meta_currency_gained, 28)
	assert_equal(result.unlocked_ids.size(), 0)
	assert_equal(result.final_state["seed"], 4242)
	assert_equal(result.final_state["gold"], 18)
	assert_equal(result.final_state["deck"], ["red_orb"])
	state.gold = 999
	state.deck.append(&"blue_ice")
	assert_equal(result.final_gold, 18)
	assert_equal(result.final_state["deck"], ["red_orb"])
	assert_equal(result.final_state["gold"], 18)


func test_to_dict_serializes_unlocked_ids() -> void:
	var state := RunState.new()
	state.floors_cleared = 5
	state.gold = 10
	var result := RunResult.new(state, true)
	result.unlocked_ids = [&"rainbow_bridge", &"starter_relic"]
	var data := result.to_dict()
	assert_true(data["victory"])
	assert_equal(data["unlocked_ids"], ["rainbow_bridge", "starter_relic"])
	assert_equal(data["meta_currency_gained"], 10 + 25 + 25)
	data["unlocked_ids"].append("mutated")
	assert_equal(result.unlocked_ids.size(), 2)


func test_result_copies_daily_and_ascension_fields() -> void:
	var state := RunState.new()
	state.is_daily = true
	state.daily_date = "2026-12-14"
	state.ascension_level = 3
	var result := RunResult.new(state, false)
	assert_true(result.is_daily)
	assert_equal(result.daily_date, "2026-12-14")
	assert_equal(result.ascension_level, 3)
	assert_equal(result.leaderboard_rank, 0)
	assert_false(result.is_new_best_score)
	var data := result.to_dict()
	assert_true(bool(data["is_daily"]))
	assert_equal(data["daily_date"], "2026-12-14")
	assert_equal(data["ascension_level"], 3)
