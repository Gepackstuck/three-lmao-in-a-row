extends TestCase

const MetaScript := preload("res://scripts/meta/meta_progression.gd")
const SAVE_PATH := "user://meta_test_unit.save"


func _make_meta():
	var meta = MetaScript.new()
	meta.save_path = SAVE_PATH
	return meta


func _cleanup() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func _result_for_state(state: RunState, victory: bool) -> RunResult:
	return RunResult.new(state, victory)


func test_defaults_save_and_load_roundtrip() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	assert_equal(meta.version, meta.CURRENT_VERSION)
	assert_equal(meta.meta_currency, 0)
	assert_equal(meta.unlocked_cards, [&"red_orb", &"blue_ice", &"green_growth"])
	assert_equal(meta.unlocked_shards.size(), 9)
	assert_equal(meta.unlocked_side_effects.size(), 11)
	assert_true(meta.discovered_mutations.is_empty())
	var state := RunState.new()
	state.gold = 10
	state.floors_cleared = 2
	var result := _result_for_state(state, false)
	result.discovered_mutations = [&"red_gravity_bias"]
	result.mutation_observations = {"red_gravity_bias": 2}
	meta.apply_run_result(result)
	assert_true(FileAccess.file_exists(SAVE_PATH))
	var loaded = _make_meta()
	loaded.load_meta()
	assert_equal(loaded.meta_currency, 10 + 2 * 5)
	assert_equal(loaded.runs_played, 1)
	assert_equal(loaded.best_floor, 2)
	assert_equal(loaded.discovered_mutations, [&"red_gravity_bias"])
	assert_equal(loaded.mutation_observations["red_gravity_bias"], 2)
	meta.free()
	loaded.free()
	_cleanup()


func test_migration_from_version_zero_file() -> void:
	_cleanup()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": 0,
		"currency": 42,
		"wins": 2,
		"best_floor": 4,
	}))
	file.close()
	var meta = _make_meta()
	meta.load_meta()
	assert_equal(meta.version, meta.CURRENT_VERSION)
	assert_equal(meta.meta_currency, 42)
	assert_equal(meta.wins, 2)
	assert_equal(meta.best_floor, 4)
	assert_true(meta.unlocked_cards.has(&"red_orb"))
	assert_true(meta.unlocked_shards.has(&"shard_score_lens"))
	assert_true(meta.upgrades.has("extra_gravity_charge"))
	meta.free()
	_cleanup()


func test_corrupt_file_falls_back_to_defaults() -> void:
	_cleanup()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string("not json at all")
	file.close()
	var meta = _make_meta()
	meta.load_meta()
	assert_equal(meta.meta_currency, 0)
	assert_equal(meta.version, meta.CURRENT_VERSION)
	meta.free()
	_cleanup()


func test_apply_run_result_updates_stats_unlocks_and_observations() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	var state := RunState.new()
	state.gold = 20
	state.floors_cleared = 4
	var result := _result_for_state(state, false)
	result.discovered_mutations = [&"red_gravity_bias"]
	result.mutation_observations = {"red_gravity_bias": 2}
	var new_unlocks: Array[StringName] = meta.apply_run_result(result)
	assert_equal(meta.meta_currency, 40)
	assert_equal(meta.runs_played, 1)
	assert_equal(meta.best_floor, 4)
	assert_equal(meta.total_floors_cleared, 4)
	assert_equal(meta.total_gold, 20)
	assert_true(meta.unlocked_cards.has(&"orange_ram"))
	assert_true(meta.unlocked_cards.has(&"purple_vortex"))
	assert_true(meta.unlocked_cards.has(&"yellow_spark"))
	assert_true(meta.unlocked_cards.has(&"red_laser"))
	assert_true(meta.unlocked_cards.has(&"blue_glacier"))
	assert_true(meta.unlocked_cards.has(&"green_forest"))
	assert_true(meta.unlocked_cards.has(&"yellow_bolt"))
	assert_false(meta.unlocked_cards.has(&"rainbow_bridge"))
	assert_equal(new_unlocks.size(), 7)
	for unlocked_id in new_unlocks:
		assert_true(result.unlocked_ids.has(unlocked_id))
	assert_equal(meta.discovered_mutations, [&"red_gravity_bias"])
	assert_equal(meta.mutation_observations["red_gravity_bias"], 2)
	var win_state := RunState.new()
	win_state.floors_cleared = 6
	var win_result := _result_for_state(win_state, true)
	win_result.mutation_observations = {"red_gravity_bias": 1}
	var win_unlocks: Array[StringName] = meta.apply_run_result(win_result)
	assert_equal(meta.wins, 1)
	assert_equal(meta.best_floor, 6)
	assert_true(meta.unlocked_cards.has(&"rainbow_bridge"))
	assert_true(win_unlocks.has(&"rainbow_bridge"))
	assert_equal(meta.mutation_observations["red_gravity_bias"], 2)
	assert_equal(meta.meta_currency, 40 + 30 + 25)
	meta.free()
	_cleanup()


func test_buy_upgrade_and_starting_loadout() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	meta.meta_currency = 100
	assert_true(meta.buy_upgrade("extra_gravity_charge"))
	assert_equal(meta.meta_currency, 60)
	assert_equal(meta.upgrades["extra_gravity_charge"], 1)
	assert_true(meta.buy_upgrade("extra_max_hp"))
	assert_equal(meta.meta_currency, 30)
	var loadout: Dictionary = meta.get_starting_loadout()
	assert_equal(loadout["max_hp"], RunState.DEFAULT_MAX_HP + 5)
	assert_equal(loadout["gravity_charges"], RunState.DEFAULT_GRAVITY_CHARGES + 1)
	assert_false(meta.buy_upgrade("extra_gravity_charge"))
	assert_false(meta.buy_upgrade("unknown_upgrade"))
	assert_equal(meta.meta_currency, 30)
	meta.free()
	_cleanup()


func test_tutorial_seen_flag_persists() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	assert_false(meta.tutorial_seen)
	meta.tutorial_seen = false
	meta.mark_tutorial_seen()
	assert_true(meta.tutorial_seen)
	var loaded = _make_meta()
	loaded.load_meta()
	assert_true(loaded.tutorial_seen)
	meta.free()
	loaded.free()
	_cleanup()
