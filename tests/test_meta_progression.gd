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


func test_leaderboard_sorting_rank_filters_and_persistence() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	var first_state := RunState.new()
	first_state.floors_cleared = 3
	first_state.run_score = 500
	first_state.deck = [&"red_orb", &"red_laser"]
	first_state.relic_ids = [&"stone_heart"]
	var first_result := _result_for_state(first_state, false)
	meta.apply_run_result(first_result)
	assert_equal(meta.leaderboard.size(), 1)
	assert_equal(first_result.leaderboard_rank, 1)
	assert_true(first_result.is_new_best_score)
	assert_equal(meta.leaderboard[0]["score"], 500)
	assert_equal(meta.leaderboard[0]["deck"], ["red_orb", "red_laser"])
	assert_equal(meta.leaderboard[0]["relics"], ["stone_heart"])
	var win_state := RunState.new()
	win_state.floors_cleared = 12
	win_state.run_score = 900
	win_state.run_seed = 777
	win_state.ascension_level = 2
	win_state.deck = [&"red_orb", &"red_laser", &"blue_ice"]
	win_state.relic_ids = [&"stone_heart", &"red_pulse"]
	var win_result := _result_for_state(win_state, true)
	meta.apply_run_result(win_result)
	assert_equal(win_result.leaderboard_rank, 1)
	assert_true(win_result.is_new_best_score)
	assert_equal(meta.leaderboard.size(), 2)
	assert_equal(meta.leaderboard[0]["score"], 900)
	assert_equal(meta.leaderboard[1]["score"], 500)
	assert_equal(meta.get_leaderboard("wins").size(), 1)
	assert_equal(meta.get_leaderboard("daily").size(), 0)
	assert_equal(meta.win_streak, 1)
	assert_equal(meta.best_win_streak, 1)
	assert_equal(meta.best_ascension_cleared, 2)
	var low_state := RunState.new()
	low_state.floors_cleared = 2
	low_state.run_score = 300
	var low_result := _result_for_state(low_state, false)
	meta.apply_run_result(low_result)
	assert_equal(low_result.leaderboard_rank, 3)
	assert_false(low_result.is_new_best_score)
	assert_equal(meta.leaderboard[2]["score"], 300)
	assert_equal(meta.win_streak, 0)
	assert_equal(meta.best_win_streak, 1)
	var loaded = _make_meta()
	loaded.load_meta()
	assert_equal(loaded.leaderboard.size(), 3)
	assert_equal(loaded.leaderboard[0]["score"], 900)
	assert_equal(loaded.leaderboard[0]["ascension"], 2)
	assert_equal(loaded.best_win_streak, 1)
	assert_equal(loaded.best_ascension_cleared, 2)
	meta.free()
	loaded.free()
	_cleanup()


func test_daily_streak_daily_filter_and_achievements() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	var first_daily := RunState.new()
	first_daily.floors_cleared = 4
	first_daily.run_score = 400
	first_daily.is_daily = true
	first_daily.daily_date = "2026-12-10"
	meta.apply_run_result(_result_for_state(first_daily, false))
	assert_equal(meta.daily_runs_played, 1)
	assert_equal(meta.daily_streak, 1)
	assert_equal(meta.best_daily_score, 400)
	assert_equal(meta.get_daily_best_for_date("2026-12-10"), 400)
	var second_daily := RunState.new()
	second_daily.floors_cleared = 5
	second_daily.run_score = 600
	second_daily.is_daily = true
	second_daily.daily_date = "2026-12-10"
	meta.apply_run_result(_result_for_state(second_daily, false))
	assert_equal(meta.daily_streak, 1)
	assert_equal(meta.best_daily_score, 600)
	assert_equal(meta.get_daily_best_for_date("2026-12-10"), 600)
	var next_day := RunState.new()
	next_day.floors_cleared = 5
	next_day.run_score = 700
	next_day.is_daily = true
	next_day.daily_date = "2026-12-11"
	meta.apply_run_result(_result_for_state(next_day, false))
	assert_equal(meta.daily_streak, 2)
	assert_equal(meta.best_daily_streak, 2)
	var skipped_day := RunState.new()
	skipped_day.floors_cleared = 1
	skipped_day.run_score = 50
	skipped_day.is_daily = true
	skipped_day.daily_date = "2026-12-13"
	meta.apply_run_result(_result_for_state(skipped_day, false))
	assert_equal(meta.daily_streak, 1)
	assert_equal(meta.best_daily_streak, 2)
	assert_equal(meta.get_leaderboard("daily").size(), 4)
	assert_equal(meta.get_leaderboard("all").size(), 4)
	assert_equal(meta.get_daily_best_for_date("2026-12-12"), 0)
	var big_state := RunState.new()
	big_state.floors_cleared = 12
	big_state.run_score = 12000
	big_state.deck = [&"red_orb", &"blue_ice", &"green_growth", &"red_laser", &"red_ember", &"yellow_spark", &"yellow_bolt", &"purple_vortex"]
	big_state.relic_ids = [&"stone_heart", &"red_pulse", &"overtime", &"haggler"]
	meta.apply_run_result(_result_for_state(big_state, true))
	var achievements: Array[Dictionary] = meta.get_achievements()
	assert_equal(achievements.size(), 10)
	var unlocked_ids: Array[StringName] = []
	for achievement in achievements:
		if bool(achievement.get("unlocked", false)):
			unlocked_ids.append(StringName(str(achievement.get("id", ""))))
	assert_true(unlocked_ids.has(&"first_win"))
	assert_true(unlocked_ids.has(&"boss_4"))
	assert_true(unlocked_ids.has(&"boss_8"))
	assert_true(unlocked_ids.has(&"score_10000"))
	assert_true(unlocked_ids.has(&"big_deck"))
	assert_true(unlocked_ids.has(&"relics_4"))
	assert_false(unlocked_ids.has(&"daily_7"))
	meta.meta_currency = 1000
	for upgrade_id in ["start_gold", "start_gold", "start_gold", "extra_gravity_charge", "extra_gravity_charge", "shop_discount", "shop_discount", "shop_discount"]:
		assert_true(meta.buy_upgrade(upgrade_id))
	var updated_achievements: Array[Dictionary] = meta.get_achievements()
	for achievement in updated_achievements:
		if str(achievement.get("id", "")) == "upgrades_all":
			assert_true(bool(achievement.get("unlocked", false)))
	meta.free()
	_cleanup()


func test_deck_and_stake_unlock_progression() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	assert_true(meta.is_deck_unlocked(&"base"))
	assert_false(meta.is_deck_unlocked(&"red"))
	assert_true(meta.is_stake_unlocked(&"base", 0))
	assert_false(meta.is_stake_unlocked(&"base", 1))
	assert_false(meta.is_stake_unlocked(&"red", 0))
	var base_win := RunState.new()
	base_win.deck_id = &"base"
	base_win.ascension_level = 0
	base_win.floors_cleared = 12
	meta.apply_run_result(_result_for_state(base_win, true))
	assert_true(meta.is_deck_unlocked(&"red"))
	assert_false(meta.is_deck_unlocked(&"ice"))
	assert_true(meta.is_stake_unlocked(&"base", 1))
	assert_false(meta.is_stake_unlocked(&"base", 2))
	assert_false(meta.is_stake_unlocked(&"red", 1))
	var red_win := RunState.new()
	red_win.deck_id = &"red"
	red_win.ascension_level = 0
	red_win.floors_cleared = 12
	meta.apply_run_result(_result_for_state(red_win, true))
	assert_true(meta.is_deck_unlocked(&"ice"))
	assert_false(meta.is_deck_unlocked(&"growth"))
	assert_true(meta.is_stake_unlocked(&"red", 1))
	var base_hard_win := RunState.new()
	base_hard_win.deck_id = &"base"
	base_hard_win.ascension_level = 1
	base_hard_win.floors_cleared = 12
	meta.apply_run_result(_result_for_state(base_hard_win, true))
	assert_true(meta.is_stake_unlocked(&"base", 2))
	assert_false(meta.is_stake_unlocked(&"base", 3))
	assert_equal(meta.deck_cleared_level(&"base"), 1)
	assert_true(meta.unlocked_titles.size() >= 1)
	assert_true(meta.get_equipped_title().contains("БАЗОВАЯ"))
	assert_true(meta.meta_currency > 0)
	meta.free()
	var loaded = _make_meta()
	loaded.load_meta()
	assert_equal(loaded.deck_cleared_level(&"base"), 1)
	assert_true(loaded.is_deck_unlocked(&"ice"))
	assert_true(loaded.unlocked_titles.size() >= 1)
	assert_true(loaded.get_equipped_title().contains("БАЗОВАЯ"))
	loaded.free()
	_cleanup()


func test_version_two_migration_adds_leaderboard_fields() -> void:
	_cleanup()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": 2,
		"meta_currency": 55,
		"runs_played": 3,
		"wins": 1,
		"best_floor": 6,
		"best_run_score": 4321,
		"upgrades": {"start_gold": 1, "extra_gravity_charge": 0, "shop_discount": 1},
	}))
	file.close()
	var meta = _make_meta()
	meta.load_meta()
	assert_equal(meta.version, meta.CURRENT_VERSION)
	assert_equal(meta.meta_currency, 55)
	assert_equal(meta.best_run_score, 4321)
	assert_equal(meta.upgrades["start_gold"], 1)
	assert_true(meta.leaderboard.is_empty())
	assert_equal(meta.win_streak, 0)
	assert_equal(meta.best_daily_streak, 0)
	assert_equal(meta.best_ascension_cleared, -1)
	assert_equal(meta.get_achievements().size(), 10)
	meta.free()
	_cleanup()


func test_settings_saved_run_and_collection_stats_persist() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	assert_equal(meta.get_setting("terminal_console"), 100)
	assert_equal(meta.get_setting("move_confirm"), 100)
	assert_true(meta.set_setting("terminal_console", 0))
	assert_true(meta.set_setting("move_confirm", 0))
	assert_true(meta.set_setting("screen_shake", 55))
	assert_equal(meta.get_setting("screen_shake"), 55)
	meta.store_saved_run({"run_state": {"seed": 5, "floor_number": 2}, "floor": {"floor_number": 2}})
	assert_true(meta.has_saved_run())
	var state := RunState.new()
	state.deck = [&"red_orb", &"red_orb", &"blue_ice"]
	state.relic_ids = [&"red_lens"]
	state.gold = 4
	meta.apply_run_result(RunResult.new(state, false))
	var loaded = _make_meta()
	loaded.load_meta()
	assert_equal(loaded.get_setting("screen_shake"), 55)
	assert_equal(loaded.get_setting("terminal_console"), 0)
	assert_equal(loaded.get_setting("move_confirm"), 0)
	assert_true(loaded.has_saved_run())
	assert_true(loaded.is_card_seen(&"red_orb"))
	assert_true(loaded.is_card_seen(&"blue_ice"))
	assert_true(loaded.is_relic_seen(&"red_lens"))
	assert_equal(loaded.card_usage_count(&"red_orb"), 2)
	assert_equal(loaded.relic_usage_count(&"red_lens"), 1)
	assert_false(loaded.is_card_seen(&"yellow_bolt"))
	loaded.clear_saved_run()
	assert_false(loaded.has_saved_run())
	meta.free()
	loaded.free()
	_cleanup()


func test_legacy_save_backfills_collection_from_leaderboard() -> void:
	_cleanup()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": 4,
		"leaderboard": [{
			"score": 500,
			"floors": 2,
			"victory": false,
			"ascension": 0,
			"deck_id": "base",
			"daily": false,
			"daily_date": "",
			"seed": 7,
			"time": "15.12.26 01:00",
			"timestamp": 10,
			"deck": ["red_orb", "blue_ice", "red_orb"],
			"relics": ["red_lens"],
		}],
		"unlocked_cards": ["red_orb"],
	}))
	file.close()
	var meta = _make_meta()
	meta.load_meta()
	assert_true(meta.is_card_seen(&"red_orb"))
	assert_true(meta.is_card_seen(&"blue_ice"))
	assert_equal(meta.card_usage_count(&"red_orb"), 2)
	assert_true(meta.is_relic_seen(&"red_lens"))
	assert_equal(meta.relic_usage_count(&"red_lens"), 1)
	assert_true(meta.unlocked_cards.has(&"orange_riot"))
	assert_true(meta.unlocked_cards.has(&"red_frenzy"))
	meta.free()
	_cleanup()


func test_mode_stats_daily_modifier_weekly_and_puzzle() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	var daily_state := RunState.new()
	daily_state.is_daily = true
	daily_state.daily_date = "2026-12-15"
	daily_state.daily_modifier_id = &"gold_rush"
	daily_state.run_score = 1500
	daily_state.floors_cleared = 3
	meta.apply_run_result(RunResult.new(daily_state, true))
	var mod_stats: Dictionary = meta.get_daily_modifier_stats(&"gold_rush")
	assert_equal(int(mod_stats.get("runs", 0)), 1)
	assert_equal(int(mod_stats.get("wins", 0)), 1)
	assert_equal(int(mod_stats.get("best_score", 0)), 1500)
	var weekly_state := RunState.new()
	weekly_state.is_weekly = true
	weekly_state.weekly_key = "W100"
	weekly_state.run_score = 800
	weekly_state.floors_cleared = 2
	meta.apply_run_result(RunResult.new(weekly_state, true))
	var weekly_stats: Dictionary = meta.get_weekly_stats()
	assert_equal(int(weekly_stats.get("runs", 0)), 1)
	assert_equal(int(weekly_stats.get("wins", 0)), 1)
	assert_equal(int(weekly_stats.get("best_score", 0)), 800)
	assert_equal(str(weekly_stats.get("last_week", "")), "W100")
	var puzzle_state := RunState.new()
	puzzle_state.is_puzzle = true
	puzzle_state.puzzle_id = &"first_steps"
	puzzle_state.run_score = 350
	meta.apply_run_result(RunResult.new(puzzle_state, true))
	var puzzle_stats: Dictionary = meta.get_puzzle_stats()
	assert_equal(int(puzzle_stats.get("runs", 0)), 1)
	assert_equal(int(puzzle_stats.get("best_score", 0)), 350)
	var completed: Dictionary = puzzle_stats.get("completed", {})
	assert_true(completed.has("first_steps"))
	assert_true(meta.leaderboard.back().get("puzzle", false))
	assert_equal(str(meta.leaderboard.back().get("puzzle_id", "")), "first_steps")
	meta.save_meta()
	var loaded = _make_meta()
	loaded.load_meta()
	assert_equal(int(loaded.get_daily_modifier_stats(&"gold_rush").get("wins", 0)), 1)
	assert_equal(int(loaded.get_weekly_stats().get("runs", 0)), 1)
	assert_true(loaded.get_puzzle_stats().get("completed", {}).has("first_steps"))
	meta.free()
	loaded.free()
	_cleanup()


func test_cosmetics_purchase_equip_save_and_migration() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	assert_true(meta.is_cosmetic_owned("palette", "default"))
	assert_false(meta.is_cosmetic_owned("palette", "neon"))
	assert_equal(str(meta.get_equipped_cosmetic("palette")), "default")
	meta.meta_currency = 200
	assert_true(meta.buy_cosmetic("palette", "neon"))
	assert_true(meta.is_cosmetic_owned("palette", "neon"))
	assert_equal(meta.meta_currency, 160)
	assert_false(meta.buy_cosmetic("palette", "neon"))
	assert_true(meta.equip_cosmetic("palette", "neon"))
	assert_equal(str(meta.get_equipped_cosmetic("palette")), "neon")
	assert_false(meta.buy_cosmetic("palette", "missing"))
	assert_true(meta.buy_cosmetic("title", "seeker"))
	assert_true(meta.equip_cosmetic("title", "seeker"))
	assert_true(meta.get_equipped_title().contains("ИСКАТЕЛЬ"))
	assert_true(meta.buy_cosmetic("music", "arcade"))
	assert_true(meta.equip_cosmetic("music", "arcade"))
	meta.save_meta()
	var loaded = _make_meta()
	loaded.load_meta()
	assert_true(loaded.is_cosmetic_owned("palette", "neon"))
	assert_equal(str(loaded.get_equipped_cosmetic("palette")), "neon")
	assert_equal(str(loaded.get_equipped_cosmetic("music")), "arcade")
	assert_true(loaded.get_equipped_title().contains("ИСКАТЕЛЬ"))
	meta.free()
	loaded.free()
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"version": 4,
		"meta_currency": 5,
		"upgrades": {"start_gold": 1, "extra_gravity_charge": 0, "shop_discount": 0},
	}))
	file.close()
	var migrated = _make_meta()
	migrated.load_meta()
	assert_equal(migrated.version, migrated.CURRENT_VERSION)
	assert_equal(str(migrated.get_equipped_cosmetic("palette")), "default")
	assert_equal(str(migrated.get_equipped_cosmetic("music")), "default")
	assert_true(migrated.is_cosmetic_owned("board", "default"))
	migrated.free()
	PieceVisual.set_palette("neon")
	var neon_colors := CosmeticCatalog.palette_colors("neon")
	assert_equal(PieceVisual.color_for(GridManager.PieceType.RED), neon_colors[GridManager.PieceType.RED])
	PieceVisual.set_palette("default")
	var default_colors := CosmeticCatalog.palette_colors("default")
	assert_equal(PieceVisual.color_for(GridManager.PieceType.BLUE), default_colors[GridManager.PieceType.BLUE])
	var music := MusicDirector.new()
	music.set_track_variant(&"arcade")
	assert_equal(music.get_track_variant(), &"arcade")
	music.free()
	_cleanup()


func test_collection_stats_track_choices_usage_and_wins() -> void:
	_cleanup()
	var meta = _make_meta()
	meta.load_meta()
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice"]
	state.relic_ids = [&"gold_magnet"]
	state.picked_cards = {"red_orb": 2}
	state.picked_relics = {"gold_magnet": 1}
	state.run_score = 1200
	state.floors_cleared = 4
	meta.apply_run_result(RunResult.new(state, true))
	var card_stats: Dictionary = meta.card_stats(&"red_orb")
	assert_true(bool(card_stats.get("seen", false)))
	assert_equal(int(card_stats.get("usage", 0)), 1)
	assert_equal(int(card_stats.get("wins", 0)), 1)
	assert_equal(int(card_stats.get("choices", 0)), 2)
	var relic_stats: Dictionary = meta.relic_stats(&"gold_magnet")
	assert_equal(int(relic_stats.get("usage", 0)), 1)
	assert_equal(int(relic_stats.get("wins", 0)), 1)
	assert_equal(int(relic_stats.get("choices", 0)), 1)
	meta.save_meta()
	var loaded = _make_meta()
	loaded.load_meta()
	assert_equal(int(loaded.card_stats(&"red_orb").get("choices", 0)), 2)
	assert_equal(int(loaded.card_stats(&"red_orb").get("wins", 0)), 1)
	assert_equal(int(loaded.relic_stats(&"gold_magnet").get("choices", 0)), 1)
	meta.free()
	loaded.free()
	_cleanup()
