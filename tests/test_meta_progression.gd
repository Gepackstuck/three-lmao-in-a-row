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
	assert_equal(meta.unlocked_cards.size(), CardCatalog.all_cards().size())
	assert_true(meta.unlocked_cards.has(&"red_orb"))
	assert_true(meta.unlocked_cards.has(&"chromatic_bomb"))
	assert_true(meta.ascension_unlocked() == false)
	var state := RunState.new()
	state.gold = 10
	state.floors_cleared = 2
	state.run_score = 777
	var result := _result_for_state(state, false)
	meta.apply_run_result(result)
	assert_true(FileAccess.file_exists(SAVE_PATH))
	var loaded = _make_meta()
	loaded.load_meta()
	assert_equal(loaded.meta_currency, 10 + 2 * 5)
	assert_equal(loaded.runs_played, 1)
	assert_equal(loaded.best_floor, 2)
	assert_equal(loaded.best_run_score, 777)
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
	assert_true(meta.unlocked_cards.has(&"chromatic_bomb"))
	assert_true(meta.upgrades.has("start_gold"))
	assert_true(meta.upgrades.has("extra_gravity_charge"))
	assert_true(meta.upgrades.has("shop_discount"))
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


func test_apply_run_result_updates_stats_and_ascension_unlock() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	var state := RunState.new()
	state.gold = 20
	state.floors_cleared = 4
	state.run_score = 1234
	var result := _result_for_state(state, false)
	var new_unlocks: Array[StringName] = meta.apply_run_result(result)
	assert_equal(meta.meta_currency, 40)
	assert_equal(meta.runs_played, 1)
	assert_equal(meta.best_floor, 4)
	assert_equal(meta.total_floors_cleared, 4)
	assert_equal(meta.total_gold, 20)
	assert_equal(meta.best_run_score, 1234)
	assert_true(new_unlocks.is_empty())
	assert_false(meta.ascension_unlocked())
	assert_false(meta.set_ascension_level(1))
	var win_state := RunState.new()
	win_state.floors_cleared = 12
	win_state.run_score = 9999
	meta.apply_run_result(_result_for_state(win_state, true))
	assert_equal(meta.wins, 1)
	assert_equal(meta.best_run_score, 9999)
	assert_true(meta.ascension_unlocked())
	assert_true(meta.set_ascension_level(3))
	assert_equal(meta.ascension_level, 3)
	assert_true(meta.set_ascension_level(99))
	assert_equal(meta.ascension_level, MetaScript.ASCENSION_MAX)
	meta.free()
	_cleanup()


func test_buy_upgrade_and_starting_loadout() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	meta.meta_currency = 200
	assert_true(meta.buy_upgrade("extra_gravity_charge"))
	assert_equal(meta.meta_currency, 160)
	assert_equal(meta.upgrades["extra_gravity_charge"], 1)
	assert_true(meta.buy_upgrade("start_gold"))
	assert_equal(meta.meta_currency, 130)
	assert_true(meta.buy_upgrade("shop_discount"))
	assert_equal(meta.meta_currency, 80)
	var loadout: Dictionary = meta.get_starting_loadout()
	assert_equal(loadout["max_hp"], RunState.DEFAULT_MAX_HP)
	assert_equal(loadout["gravity_charges"], RunState.DEFAULT_GRAVITY_CHARGES + 1)
	assert_equal(loadout["gold"], 10)
	assert_equal(loadout["shop_discount_percent"], 5)
	assert_equal(loadout["ascension"], 0)
	assert_true(meta.buy_upgrade("start_gold"))
	assert_equal(meta.upgrade_cost("start_gold"), 90)
	assert_false(meta.buy_upgrade("start_gold"))
	assert_false(meta.buy_upgrade("unknown_upgrade"))
	assert_equal(meta.get_starting_loadout()["gold"], 20)
	assert_true(meta.get_daily_seed() >= 0)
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
