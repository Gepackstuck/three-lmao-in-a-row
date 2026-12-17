extends Node

const CURRENT_VERSION := 5
const DEFAULT_SAVE_PATH := "user://meta.save"
const MAX_LEADERBOARD_ENTRIES := 100
const UPGRADE_COSTS := {
	"start_gold": 30,
	"extra_gravity_charge": 40,
	"shop_discount": 50,
}
const UPGRADE_MAX_LEVELS := {
	"start_gold": 3,
	"extra_gravity_charge": 2,
	"shop_discount": 3,
}
const ASCENSION_MAX := 7
const DEFAULT_SETTINGS := {
	"master_volume": 100,
	"music_volume": 65,
	"sfx_volume": 100,
	"screen_shake": 100,
	"fx_intensity": 100,
	"terminal_console": 100,
	"move_confirm": 100,
}

const CARD_UNLOCK_FLOORS := {
	&"orange_ram": 2,
	&"purple_vortex": 2,
	&"yellow_spark": 2,
	&"red_laser": 3,
	&"blue_glacier": 3,
	&"green_forest": 3,
	&"yellow_bolt": 4,
	&"purple_maelstrom": 5,
	&"orange_avalanche": 5,
	&"rainbow_bridge": 6,
}

const BASE_SHARD_IDS: Array[StringName] = [
	&"shard_gravity_right", &"shard_gravity_left", &"shard_color_bloom",
	&"shard_frozen_row", &"shard_charge_flow", &"shard_score_lens",
	&"shard_piece_seed", &"shard_color_purge", &"shard_score_prism",
]

const BASE_SIDE_EFFECT_IDS: Array[StringName] = [
	&"positive_charge", &"positive_card", &"positive_score",
	&"negative_freeze", &"negative_deep_freeze", &"negative_gravity",
	&"negative_gravity_flip", &"negative_block", &"negative_block_two",
	&"neutral_shuffle", &"neutral_spawn",
]

var save_path: String = DEFAULT_SAVE_PATH
var version: int = CURRENT_VERSION
var meta_currency: int = 0
var runs_played: int = 0
var wins: int = 0
var best_floor: int = 0
var total_floors_cleared: int = 0
var total_gold: int = 0
var unlocked_cards: Array[StringName] = []
var unlocked_shards: Array[StringName] = []
var unlocked_side_effects: Array[StringName] = []
var discovered_mutations: Array[StringName] = []
var mutation_observations: Dictionary = {}
var upgrades: Dictionary = {}
var ascension_level: int = 0
var best_run_score: int = 0
var tutorial_seen: bool = false
var leaderboard: Array[Dictionary] = []
var win_streak: int = 0
var best_win_streak: int = 0
var daily_streak: int = 0
var best_daily_streak: int = 0
var last_daily_date: String = ""
var best_daily_score: int = 0
var daily_runs_played: int = 0
var daily_modifier_stats: Dictionary = {}
var weekly_runs_played: int = 0
var weekly_wins: int = 0
var weekly_best_score: int = 0
var last_weekly_key: String = ""
var puzzle_runs_played: int = 0
var puzzle_best_score: int = 0
var puzzle_completed: Dictionary = {}
var best_ascension_cleared: int = -1
var max_deck_size: int = 0
var max_relic_count: int = 0
var deck_progress: Dictionary = {}
var deck_best_scores: Dictionary = {}
var unlocked_titles: Array[String] = []
var equipped_title: String = ""
var owned_cosmetics: Dictionary = {}
var equipped_cosmetics: Dictionary = {}
var saved_run: Dictionary = {}
var settings: Dictionary = DEFAULT_SETTINGS.duplicate()
var seen_cards: Array[StringName] = []
var seen_relics: Array[StringName] = []
var card_usage: Dictionary = {}
var relic_usage: Dictionary = {}
var card_wins: Dictionary = {}
var relic_wins: Dictionary = {}
var card_choices: Dictionary = {}
var relic_choices: Dictionary = {}


func _ready() -> void:
	load_meta()


func reset_meta() -> void:
	version = CURRENT_VERSION
	meta_currency = 0
	runs_played = 0
	wins = 0
	best_floor = 0
	total_floors_cleared = 0
	total_gold = 0
	unlocked_cards = CardCatalog.get_card_ids()
	unlocked_shards = BASE_SHARD_IDS.duplicate()
	unlocked_side_effects = BASE_SIDE_EFFECT_IDS.duplicate()
	discovered_mutations = []
	mutation_observations = {}
	upgrades = {"start_gold": 0, "extra_gravity_charge": 0, "shop_discount": 0}
	ascension_level = 0
	best_run_score = 0
	tutorial_seen = false
	leaderboard = []
	win_streak = 0
	best_win_streak = 0
	daily_streak = 0
	best_daily_streak = 0
	last_daily_date = ""
	best_daily_score = 0
	daily_runs_played = 0
	daily_modifier_stats = {}
	weekly_runs_played = 0
	weekly_wins = 0
	weekly_best_score = 0
	last_weekly_key = ""
	puzzle_runs_played = 0
	puzzle_best_score = 0
	puzzle_completed = {}
	best_ascension_cleared = -1
	max_deck_size = 0
	max_relic_count = 0
	deck_progress = {}
	deck_best_scores = {}
	unlocked_titles = []
	equipped_title = ""
	owned_cosmetics = _default_owned_cosmetics()
	equipped_cosmetics = _default_equipped_cosmetics()
	saved_run = {}
	settings = DEFAULT_SETTINGS.duplicate()
	seen_cards = []
	seen_relics = []
	card_usage = {}
	relic_usage = {}
	card_wins = {}
	relic_wins = {}
	card_choices = {}
	relic_choices = {}


func is_card_seen(card_id: StringName) -> bool:
	return seen_cards.has(card_id)


func is_relic_seen(relic_id: StringName) -> bool:
	return seen_relics.has(relic_id)


func card_usage_count(card_id: StringName) -> int:
	return int(card_usage.get(String(card_id), 0))


func relic_usage_count(relic_id: StringName) -> int:
	return int(relic_usage.get(String(relic_id), 0))


func card_stats(card_id: StringName) -> Dictionary:
	var key := String(card_id)
	return {
		"seen": seen_cards.has(card_id),
		"usage": int(card_usage.get(key, 0)),
		"wins": int(card_wins.get(key, 0)),
		"choices": int(card_choices.get(key, 0)),
	}


func relic_stats(relic_id: StringName) -> Dictionary:
	var key := String(relic_id)
	return {
		"seen": seen_relics.has(relic_id),
		"usage": int(relic_usage.get(key, 0)),
		"wins": int(relic_wins.get(key, 0)),
		"choices": int(relic_choices.get(key, 0)),
	}


func get_setting(key: String) -> int:
	return clampi(int(settings.get(key, DEFAULT_SETTINGS.get(key, 0))), 0, 100)


func set_setting(key: String, value: int) -> bool:
	if not DEFAULT_SETTINGS.has(key):
		return false
	var clamped := clampi(value, 0, 100)
	if int(settings.get(key, -1)) == clamped:
		return false
	settings[key] = clamped
	save_meta()
	return true


func has_saved_run() -> bool:
	return not saved_run.is_empty() and saved_run.has("run_state")


func get_saved_run() -> Dictionary:
	return saved_run.duplicate(true)


func store_saved_run(data: Dictionary) -> void:
	saved_run = data.duplicate(true)
	save_meta()


func clear_saved_run() -> void:
	if saved_run.is_empty():
		return
	saved_run = {}
	save_meta()


func load_meta() -> void:
	if not FileAccess.file_exists(save_path):
		reset_meta()
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		reset_meta()
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		reset_meta()
		return
	var data: Dictionary = parsed
	var loaded_version := int(data.get("version", 0))
	if loaded_version < CURRENT_VERSION:
		data = _migrate(loaded_version, data)
	_apply_dict(data)
	version = CURRENT_VERSION


func save_meta() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open meta save: %s" % save_path)
		return false
	file.store_string(JSON.stringify(_to_dict(), "\t"))
	file.close()
	return true


func apply_run_result(result: RunResult) -> Array[StringName]:
	if result == null:
		return []
	var previous_best := best_run_score
	var score_value := maxi(result.final_score, 0)
	meta_currency += maxi(result.meta_currency_gained, 0)
	runs_played += 1
	var result_deck_id := result.deck_id
	if result_deck_id == &"":
		result_deck_id = StringName(str(result.final_state.get("deck_id", "base")))
	var is_puzzle_run := result.is_puzzle
	if is_puzzle_run:
		puzzle_runs_played += 1
		puzzle_best_score = maxi(puzzle_best_score, score_value)
		if result.victory:
			var puzzle_key := String(result.puzzle_id)
			puzzle_completed[puzzle_key] = int(puzzle_completed.get(puzzle_key, 0)) + 1
	elif result.victory:
		wins += 1
		win_streak += 1
		best_win_streak = maxi(best_win_streak, win_streak)
		best_ascension_cleared = maxi(best_ascension_cleared, result.ascension_level)
		var deck_key := String(result_deck_id)
		var previous_deck_best := int(deck_progress.get(deck_key, -1))
		if result.ascension_level > previous_deck_best:
			deck_progress[deck_key] = clampi(result.ascension_level, 0, ASCENSION_MAX)
			var stake_bonus := 15 + 10 * (result.ascension_level + 1)
			result.meta_currency_gained += stake_bonus
			meta_currency += stake_bonus
			var deck_info := RunSetupCatalog.deck_by_id(result_deck_id)
			var title_text := "МАСТЕР КОЛОДЫ %s (A%d)" % [
				str(deck_info.get("title", "БАЗОВАЯ")),
				result.ascension_level,
			]
			if not unlocked_titles.has(title_text):
				unlocked_titles.append(title_text)
			equipped_title = title_text
	else:
		win_streak = 0
	if not is_puzzle_run:
		best_floor = maxi(best_floor, result.floors_cleared)
		total_floors_cleared += maxi(result.floors_cleared, 0)
		total_gold += maxi(result.final_gold, 0)
		best_run_score = maxi(best_run_score, score_value)
		var score_deck_key := String(result_deck_id)
		deck_best_scores[score_deck_key] = maxi(
			int(deck_best_scores.get(score_deck_key, 0)),
			score_value
		)
		result.is_new_best_score = score_value > previous_best and score_value > 0
	var deck_list := _string_array(result.final_state.get("deck", []))
	var relic_list := _string_array(result.final_state.get("relic_ids", []))
	max_deck_size = maxi(max_deck_size, deck_list.size())
	max_relic_count = maxi(max_relic_count, relic_list.size())
	for card_text in deck_list:
		var card_id := StringName(card_text)
		if not seen_cards.has(card_id):
			seen_cards.append(card_id)
		card_usage[card_text] = int(card_usage.get(card_text, 0)) + 1
		if result.victory:
			card_wins[card_text] = int(card_wins.get(card_text, 0)) + 1
	for relic_text in relic_list:
		var relic_id := StringName(relic_text)
		if not seen_relics.has(relic_id):
			seen_relics.append(relic_id)
		relic_usage[relic_text] = int(relic_usage.get(relic_text, 0)) + 1
		if result.victory:
			relic_wins[relic_text] = int(relic_wins.get(relic_text, 0)) + 1
	var picked_cards_value: Variant = result.final_state.get("picked_cards", {})
	if picked_cards_value is Dictionary:
		var picked_cards_data: Dictionary = picked_cards_value
		for key in picked_cards_data.keys():
			var card_key := str(key)
			if card_key.is_empty():
				continue
			card_choices[card_key] = int(card_choices.get(card_key, 0)) \
				+ maxi(int(picked_cards_data[key]), 0)
	var picked_relics_value: Variant = result.final_state.get("picked_relics", {})
	if picked_relics_value is Dictionary:
		var picked_relics_data: Dictionary = picked_relics_value
		for key in picked_relics_data.keys():
			var relic_key := str(key)
			if relic_key.is_empty():
				continue
			relic_choices[relic_key] = int(relic_choices.get(relic_key, 0)) \
				+ maxi(int(picked_relics_data[key]), 0)
	var entry_daily := result.is_daily
	var entry_daily_date := result.daily_date
	var entry_daily_modifier := String(result.daily_modifier_id)
	if entry_daily:
		daily_runs_played += 1
		best_daily_score = maxi(best_daily_score, score_value)
		if entry_daily_date.is_empty():
			entry_daily_date = get_daily_date_key()
		if entry_daily_modifier.is_empty():
			entry_daily_modifier = str(
				GameModes.daily_modifier_for_date(entry_daily_date).get("id", "")
			)
		_record_daily_modifier(entry_daily_modifier, result.victory, score_value)
		_update_daily_streak(entry_daily_date)
	var entry_weekly := result.is_weekly
	var entry_weekly_key := result.weekly_key
	if entry_weekly:
		weekly_runs_played += 1
		weekly_best_score = maxi(weekly_best_score, score_value)
		if result.victory:
			weekly_wins += 1
		entry_weekly_key = entry_weekly_key if not entry_weekly_key.is_empty() \
			else GameModes.current_weekly_key()
		last_weekly_key = entry_weekly_key
	var rank := 1
	for existing in leaderboard:
		if int(existing.get("score", 0)) > score_value:
			rank += 1
	result.leaderboard_rank = rank
	var date_dict := Time.get_datetime_dict_from_system()
	var time_text := "%02d.%02d.%02d %02d:%02d" % [
		int(date_dict.get("day", 1)),
		int(date_dict.get("month", 1)),
		int(date_dict.get("year", 2026)) % 100,
		int(date_dict.get("hour", 0)),
		int(date_dict.get("minute", 0)),
	]
	var entry := {
		"score": score_value,
		"floors": maxi(result.floors_cleared, 0),
		"victory": result.victory,
		"ascension": clampi(result.ascension_level, 0, ASCENSION_MAX),
		"deck_id": String(result_deck_id),
		"daily": entry_daily,
		"daily_date": entry_daily_date,
		"daily_modifier": entry_daily_modifier,
		"weekly": entry_weekly,
		"weekly_key": entry_weekly_key,
		"puzzle": result.is_puzzle,
		"puzzle_id": String(result.puzzle_id),
		"seed": result.run_seed,
		"time": time_text,
		"timestamp": int(Time.get_unix_time_from_system()),
		"deck": deck_list.duplicate(),
		"relics": relic_list.duplicate(),
	}
	leaderboard.append(entry)
	_sort_leaderboard(leaderboard)
	if leaderboard.size() > MAX_LEADERBOARD_ENTRIES:
		leaderboard.resize(MAX_LEADERBOARD_ENTRIES)
	for mutation_id in result.discovered_mutations:
		if not discovered_mutations.has(mutation_id):
			discovered_mutations.append(mutation_id)
	for key in result.mutation_observations.keys():
		var mutation_key := str(key)
		var incoming := int(result.mutation_observations[key])
		var existing := int(mutation_observations.get(mutation_key, 0))
		mutation_observations[mutation_key] = maxi(existing, incoming)
	var new_unlocks := _evaluate_unlocks()
	for unlocked_id in new_unlocks:
		if not result.unlocked_ids.has(unlocked_id):
			result.unlocked_ids.append(unlocked_id)
	save_meta()
	return new_unlocks


func _record_daily_modifier(modifier_id: String, victory: bool, score_value: int) -> void:
	if modifier_id.is_empty():
		return
	var stats := get_daily_modifier_stats(StringName(modifier_id))
	stats["runs"] = int(stats.get("runs", 0)) + 1
	if victory:
		stats["wins"] = int(stats.get("wins", 0)) + 1
	stats["best_score"] = maxi(int(stats.get("best_score", 0)), score_value)
	daily_modifier_stats[modifier_id] = stats


func get_daily_modifier_stats(modifier_id: StringName) -> Dictionary:
	var key := String(modifier_id)
	var existing: Variant = daily_modifier_stats.get(key, {})
	if existing is Dictionary:
		var stats: Dictionary = existing
		return {
			"runs": maxi(int(stats.get("runs", 0)), 0),
			"wins": maxi(int(stats.get("wins", 0)), 0),
			"best_score": maxi(int(stats.get("best_score", 0)), 0),
		}
	return {"runs": 0, "wins": 0, "best_score": 0}


func get_weekly_stats() -> Dictionary:
	return {
		"runs": weekly_runs_played,
		"wins": weekly_wins,
		"best_score": weekly_best_score,
		"last_week": last_weekly_key,
	}


func get_puzzle_stats() -> Dictionary:
	return {
		"runs": puzzle_runs_played,
		"best_score": puzzle_best_score,
		"completed": puzzle_completed.duplicate(true),
	}


func _update_daily_streak(date_key: String) -> void:
	if date_key.is_empty() or date_key == last_daily_date:
		return
	var current_ordinal := _date_key_to_ordinal(date_key)
	var last_ordinal := _date_key_to_ordinal(last_daily_date)
	if last_ordinal >= 0 and current_ordinal == last_ordinal + 1:
		daily_streak += 1
	else:
		daily_streak = 1
	last_daily_date = date_key
	best_daily_streak = maxi(best_daily_streak, daily_streak)


func _default_owned_cosmetics() -> Dictionary:
	var owned: Dictionary = {}
	for category in CosmeticCatalog.CATEGORIES:
		var ids: Array[String] = []
		var default_id := CosmeticCatalog.default_id(category)
		if not default_id.is_empty():
			ids.append(default_id)
		owned[category] = ids
	return owned


func _default_equipped_cosmetics() -> Dictionary:
	var equipped: Dictionary = {}
	for category in CosmeticCatalog.CATEGORIES:
		equipped[category] = CosmeticCatalog.default_id(category)
	return equipped


func is_cosmetic_owned(category: String, item_id: String) -> bool:
	if not CosmeticCatalog.is_valid(category, item_id):
		return false
	var item := CosmeticCatalog.item_by_id(category, item_id)
	if int(item.get("price", 0)) <= 0:
		return true
	var owned_value: Variant = owned_cosmetics.get(category, [])
	if owned_value is Array:
		var owned_items: Array = owned_value
		return owned_items.has(item_id)
	return false


func buy_cosmetic(category: String, item_id: String) -> bool:
	if not CosmeticCatalog.is_valid(category, item_id):
		return false
	if is_cosmetic_owned(category, item_id):
		return false
	var item := CosmeticCatalog.item_by_id(category, item_id)
	var cost := int(item.get("price", 0))
	if cost <= 0 or meta_currency < cost:
		return false
	meta_currency -= cost
	var owned_value: Variant = owned_cosmetics.get(category, [])
	var updated: Array = []
	if owned_value is Array:
		var existing: Array = owned_value
		for value in existing:
			var text := str(value)
			if not text.is_empty() and not updated.has(text):
				updated.append(text)
	if not updated.has(item_id):
		updated.append(item_id)
	owned_cosmetics[category] = updated
	if category == "title":
		var title_text := str(item.get("title", ""))
		if not title_text.is_empty() and not unlocked_titles.has(title_text):
			unlocked_titles.append(title_text)
	save_meta()
	return true


func equip_cosmetic(category: String, item_id: String) -> bool:
	if not is_cosmetic_owned(category, item_id):
		return false
	equipped_cosmetics[category] = item_id
	if category == "title":
		var item := CosmeticCatalog.item_by_id(category, item_id)
		if item_id == CosmeticCatalog.default_id(category):
			equipped_title = ""
		else:
			equipped_title = str(item.get("title", ""))
	save_meta()
	return true


func get_equipped_cosmetic(category: String) -> String:
	var fallback := CosmeticCatalog.default_id(category)
	var value := str(equipped_cosmetics.get(category, fallback))
	if not is_cosmetic_owned(category, value):
		return fallback
	return value


func get_cosmetic_price(category: String, item_id: String) -> int:
	var item := CosmeticCatalog.item_by_id(category, item_id)
	return int(item.get("price", 0))


func buy_upgrade(upgrade_id: String) -> bool:
	if not UPGRADE_COSTS.has(upgrade_id):
		return false
	var level := int(upgrades.get(upgrade_id, 0))
	var max_level := int(UPGRADE_MAX_LEVELS.get(upgrade_id, 0))
	if level >= max_level:
		return false
	var cost := upgrade_cost(upgrade_id)
	if meta_currency < cost:
		return false
	meta_currency -= cost
	upgrades[upgrade_id] = level + 1
	save_meta()
	return true


func upgrade_cost(upgrade_id: String) -> int:
	if not UPGRADE_COSTS.has(upgrade_id):
		return 0
	var level := int(upgrades.get(upgrade_id, 0))
	return int(UPGRADE_COSTS[upgrade_id]) * (level + 1)


func upgrade_level(upgrade_id: String) -> int:
	return int(upgrades.get(upgrade_id, 0))


func upgrade_max_level(upgrade_id: String) -> int:
	return int(UPGRADE_MAX_LEVELS.get(upgrade_id, 0))


func ascension_unlocked() -> bool:
	return wins > 0


func get_equipped_title() -> String:
	if equipped_title.is_empty():
		return "НОВИЧОК"
	return equipped_title


func deck_cleared_level(deck_id: StringName) -> int:
	return int(deck_progress.get(String(deck_id), -1))


func deck_best_score(deck_id: StringName) -> int:
	return int(deck_best_scores.get(String(deck_id), 0))


func default_stake_for_deck(deck_id: StringName) -> int:
	var cleared := deck_cleared_level(deck_id)
	var max_unlocked := unlocked_stake_level(deck_id)
	if max_unlocked < 0:
		return 0
	if cleared < 0:
		return 0
	return clampi(cleared + 1, 0, max_unlocked)


func is_deck_unlocked(deck_id: StringName) -> bool:
	var decks := RunSetupCatalog.all_decks()
	var index := RunSetupCatalog.deck_index(deck_id)
	if index < 0:
		return false
	if index == 0:
		return true
	var previous_id: StringName = decks[index - 1].get("id", &"base")
	return deck_cleared_level(previous_id) >= 0


func unlocked_stake_level(deck_id: StringName) -> int:
	if not is_deck_unlocked(deck_id):
		return -1
	var max_level := RunSetupCatalog.max_stake_level()
	var unlocked := 0
	while unlocked < max_level and deck_cleared_level(deck_id) >= unlocked:
		unlocked += 1
	return unlocked


func is_stake_unlocked(deck_id: StringName, level: int) -> bool:
	if level < 0 or not is_deck_unlocked(deck_id):
		return false
	return level <= unlocked_stake_level(deck_id)


func get_daily_date_key() -> String:
	var date := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [
		int(date.get("year", 2026)),
		int(date.get("month", 1)),
		int(date.get("day", 1)),
	]


func get_daily_seed() -> int:
	return daily_seed_for_date_key(get_daily_date_key())


static func daily_seed_for_date_key(date_key: String) -> int:
	return absi(hash([date_key, "daily"]))


func get_daily_best_for_date(date_key: String) -> int:
	var best := 0
	for entry in leaderboard:
		if not bool(entry.get("daily", false)):
			continue
		if str(entry.get("daily_date", "")) != date_key:
			continue
		best = maxi(best, int(entry.get("score", 0)))
	return best


func get_leaderboard(filter: String = "all") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in leaderboard:
		if filter == "daily" and not bool(entry.get("daily", false)):
			continue
		if filter == "wins" and not bool(entry.get("victory", false)):
			continue
		result.append(entry)
	return result


func get_win_rate() -> float:
	if runs_played <= 0:
		return 0.0
	return float(wins) / float(runs_played)


func get_achievements() -> Array[Dictionary]:
	var total_upgrade_levels := 0
	var max_upgrade_levels := 0
	for upgrade_id in UPGRADE_MAX_LEVELS.keys():
		total_upgrade_levels += upgrade_level(str(upgrade_id))
		max_upgrade_levels += int(UPGRADE_MAX_LEVELS[upgrade_id])
	var achievements: Array[Dictionary] = [
		{
			"id": &"first_win",
			"name": "ПЕРВАЯ ПОБЕДА",
			"description": "Победить в забеге",
			"unlocked": wins >= 1,
			"progress": "%d / 1" % mini(wins, 1),
		},
		{
			"id": &"boss_4",
			"name": "ПЕРВЫЙ БОСС",
			"description": "Пройти 4 этажа за один забег",
			"unlocked": best_floor >= 4,
			"progress": "%d / 4" % mini(best_floor, 4),
		},
		{
			"id": &"boss_8",
			"name": "СЕРЕДИНА ПУТИ",
			"description": "Пройти 8 этажей за один забег",
			"unlocked": best_floor >= 8,
			"progress": "%d / 8" % mini(best_floor, 8),
		},
		{
			"id": &"score_10000",
			"name": "10 000 ОЧКОВ",
			"description": "Набрать 10 000 очков за забег",
			"unlocked": best_run_score >= 10000,
			"progress": "%d / 10000" % mini(best_run_score, 10000),
		},
		{
			"id": &"streak_3",
			"name": "ХЕТ-ТРИК",
			"description": "Выиграть 3 забега подряд",
			"unlocked": best_win_streak >= 3,
			"progress": "%d / 3" % mini(best_win_streak, 3),
		},
		{
			"id": &"daily_7",
			"name": "НЕДЕЛЯ ИСПЫТАНИЕ ДНЯ",
			"description": "Сыграть дейли-забег 7 дней подряд",
			"unlocked": best_daily_streak >= 7,
			"progress": "%d / 7" % mini(best_daily_streak, 7),
		},
		{
			"id": &"ascension_3",
			"name": "СТАВКА A3",
			"description": "Победить на ставке A3 или выше",
			"unlocked": best_ascension_cleared >= 3,
			"progress": "%d / 3" % clampi(best_ascension_cleared, 0, 3),
		},
		{
			"id": &"big_deck",
			"name": "БОЛЬШАЯ КОЛОДА",
			"description": "Собрать %d карт в колоде за забег" % RunState.MAX_DECK_SIZE,
			"unlocked": max_deck_size >= 8,
			"progress": "%d / %d" % [mini(max_deck_size, RunState.MAX_DECK_SIZE), RunState.MAX_DECK_SIZE],
		},
		{
			"id": &"relics_4",
			"name": "КОЛЛЕКЦИОНЕР",
			"description": "Собрать 4 реликвии за забег",
			"unlocked": max_relic_count >= 4,
			"progress": "%d / 4" % mini(max_relic_count, 4),
		},
		{
			"id": &"upgrades_all",
			"name": "МАСТЕР",
			"description": "Прокачать все улучшения мастерской",
			"unlocked": total_upgrade_levels >= max_upgrade_levels,
			"progress": "%d / %d" % [total_upgrade_levels, max_upgrade_levels],
		},
	]
	return achievements


func set_ascension_level(level: int) -> bool:
	if not ascension_unlocked() and level > 0:
		return false
	ascension_level = clampi(level, 0, ASCENSION_MAX)
	save_meta()
	return true


func mark_tutorial_seen() -> void:
	if tutorial_seen:
		return
	tutorial_seen = true
	save_meta()


func get_starting_loadout() -> Dictionary:
	var extra_charge := int(upgrades.get("extra_gravity_charge", 0))
	var start_gold := int(upgrades.get("start_gold", 0)) * 10
	return {
		"max_hp": RunState.DEFAULT_MAX_HP,
		"gravity_charges": RunState.DEFAULT_GRAVITY_CHARGES + extra_charge,
		"gold": start_gold,
		"shop_discount_percent": int(upgrades.get("shop_discount", 0)) * 5,
		"ascension": ascension_level,
		"unlocked_cards": unlocked_cards.duplicate(),
	}


func get_unlocked_cards() -> Array[StringName]:
	return unlocked_cards.duplicate()


func get_discovered_mutations() -> Array[StringName]:
	return discovered_mutations.duplicate()


func get_mutation_observations() -> Dictionary:
	return mutation_observations.duplicate(true)


func _evaluate_unlocks() -> Array[StringName]:
	return []


func _migrate(old_version: int, data: Dictionary) -> Dictionary:
	var migrated := data.duplicate(true)
	var migrating_version := old_version
	while migrating_version < CURRENT_VERSION:
		match migrating_version:
			0:
				if not migrated.has("meta_currency"):
					migrated["meta_currency"] = int(migrated.get("currency", 0))
				if not migrated.has("upgrades"):
					migrated["upgrades"] = {"extra_gravity_charge": 0, "extra_max_hp": 0}
				migrating_version = 1
			1:
				var upgrade_defaults := {
					"start_gold": 0,
					"extra_gravity_charge": 0,
					"shop_discount": 0,
				}
				if migrated.get("upgrades") is Dictionary:
					var old_upgrades: Dictionary = migrated["upgrades"]
					var merged_upgrades := upgrade_defaults.duplicate()
					for upgrade_key in old_upgrades.keys():
						if merged_upgrades.has(str(upgrade_key)):
							merged_upgrades[str(upgrade_key)] = old_upgrades[upgrade_key]
					migrated["upgrades"] = merged_upgrades
				else:
					migrated["upgrades"] = upgrade_defaults
				migrated["unlocked_cards"] = _ids_to_strings(CardCatalog.get_card_ids())
				migrating_version = 2
			2:
				migrating_version = 3
			3:
				if not migrated.has("deck_progress"):
					migrated["deck_progress"] = {}
				migrating_version = 4
			4:
				if not migrated.has("owned_cosmetics"):
					migrated["owned_cosmetics"] = _default_owned_cosmetics()
				if not migrated.has("equipped_cosmetics"):
					migrated["equipped_cosmetics"] = _default_equipped_cosmetics()
				migrating_version = 5
			_:
				migrating_version = CURRENT_VERSION
		migrated["version"] = migrating_version
	var merged := _default_dict()
	for key in migrated.keys():
		merged[key] = migrated[key]
	return merged


func _default_dict() -> Dictionary:
	var default_upgrades := {"start_gold": 0, "extra_gravity_charge": 0, "shop_discount": 0}
	return {
		"version": CURRENT_VERSION,
		"meta_currency": 0,
		"runs_played": 0,
		"wins": 0,
		"best_floor": 0,
		"total_floors_cleared": 0,
		"total_gold": 0,
		"unlocked_cards": CardCatalog.get_card_ids(),
		"unlocked_shards": BASE_SHARD_IDS.duplicate(),
		"unlocked_side_effects": BASE_SIDE_EFFECT_IDS.duplicate(),
		"discovered_mutations": [],
		"mutation_observations": {},
		"upgrades": default_upgrades,
		"ascension_level": 0,
		"best_run_score": 0,
		"tutorial_seen": false,
		"leaderboard": [],
		"win_streak": 0,
		"best_win_streak": 0,
		"daily_streak": 0,
		"best_daily_streak": 0,
		"last_daily_date": "",
		"best_daily_score": 0,
		"daily_runs_played": 0,
		"daily_modifier_stats": {},
		"weekly_runs_played": 0,
		"weekly_wins": 0,
		"weekly_best_score": 0,
		"last_weekly_key": "",
		"puzzle_runs_played": 0,
		"puzzle_best_score": 0,
		"puzzle_completed": {},
		"best_ascension_cleared": -1,
		"max_deck_size": 0,
		"max_relic_count": 0,
		"deck_progress": {},
		"deck_best_scores": {},
		"unlocked_titles": [],
		"equipped_title": "",
		"owned_cosmetics": _default_owned_cosmetics(),
		"equipped_cosmetics": _default_equipped_cosmetics(),
		"saved_run": {},
		"settings": DEFAULT_SETTINGS.duplicate(),
		"seen_cards": [],
		"seen_relics": [],
		"card_usage": {},
		"relic_usage": {},
		"card_wins": {},
		"relic_wins": {},
		"card_choices": {},
		"relic_choices": {},
	}


func _to_dict() -> Dictionary:
	return {
		"version": version,
		"meta_currency": meta_currency,
		"runs_played": runs_played,
		"wins": wins,
		"best_floor": best_floor,
		"total_floors_cleared": total_floors_cleared,
		"total_gold": total_gold,
		"unlocked_cards": _ids_to_strings(unlocked_cards),
		"unlocked_shards": _ids_to_strings(unlocked_shards),
		"unlocked_side_effects": _ids_to_strings(unlocked_side_effects),
		"discovered_mutations": _ids_to_strings(discovered_mutations),
		"mutation_observations": mutation_observations.duplicate(true),
		"upgrades": upgrades.duplicate(true),
		"ascension_level": ascension_level,
		"best_run_score": best_run_score,
		"tutorial_seen": tutorial_seen,
		"leaderboard": leaderboard.duplicate(true),
		"win_streak": win_streak,
		"best_win_streak": best_win_streak,
		"daily_streak": daily_streak,
		"best_daily_streak": best_daily_streak,
		"last_daily_date": last_daily_date,
		"best_daily_score": best_daily_score,
		"daily_runs_played": daily_runs_played,
		"daily_modifier_stats": daily_modifier_stats.duplicate(true),
		"weekly_runs_played": weekly_runs_played,
		"weekly_wins": weekly_wins,
		"weekly_best_score": weekly_best_score,
		"last_weekly_key": last_weekly_key,
		"puzzle_runs_played": puzzle_runs_played,
		"puzzle_best_score": puzzle_best_score,
		"puzzle_completed": puzzle_completed.duplicate(true),
		"best_ascension_cleared": best_ascension_cleared,
		"max_deck_size": max_deck_size,
		"max_relic_count": max_relic_count,
		"deck_progress": deck_progress.duplicate(true),
		"deck_best_scores": deck_best_scores.duplicate(true),
		"unlocked_titles": unlocked_titles.duplicate(),
		"equipped_title": equipped_title,
		"owned_cosmetics": owned_cosmetics.duplicate(true),
		"equipped_cosmetics": equipped_cosmetics.duplicate(true),
		"saved_run": saved_run.duplicate(true),
		"settings": settings.duplicate(true),
		"seen_cards": _ids_to_strings(seen_cards),
		"seen_relics": _ids_to_strings(seen_relics),
		"card_usage": card_usage.duplicate(true),
		"relic_usage": relic_usage.duplicate(true),
		"card_wins": card_wins.duplicate(true),
		"relic_wins": relic_wins.duplicate(true),
		"card_choices": card_choices.duplicate(true),
		"relic_choices": relic_choices.duplicate(true),
	}


func _apply_dict(data: Dictionary) -> void:
	version = int(data.get("version", CURRENT_VERSION))
	meta_currency = maxi(int(data.get("meta_currency", 0)), 0)
	runs_played = maxi(int(data.get("runs_played", 0)), 0)
	wins = maxi(int(data.get("wins", 0)), 0)
	best_floor = maxi(int(data.get("best_floor", 0)), 0)
	total_floors_cleared = maxi(int(data.get("total_floors_cleared", 0)), 0)
	total_gold = maxi(int(data.get("total_gold", 0)), 0)
	unlocked_cards = _strings_to_ids(data.get("unlocked_cards", CardCatalog.get_card_ids()))
	unlocked_shards = _strings_to_ids(data.get("unlocked_shards", BASE_SHARD_IDS))
	unlocked_side_effects = _strings_to_ids(data.get("unlocked_side_effects", BASE_SIDE_EFFECT_IDS))
	discovered_mutations = _strings_to_ids(data.get("discovered_mutations", []))
	mutation_observations = {}
	var observations: Variant = data.get("mutation_observations", {})
	if observations is Dictionary:
		var observation_data: Dictionary = observations
		for key in observation_data.keys():
			mutation_observations[str(key)] = maxi(int(observation_data[key]), 0)
	upgrades = {"start_gold": 0, "extra_gravity_charge": 0, "shop_discount": 0}
	var upgrades_value: Variant = data.get("upgrades", {})
	if upgrades_value is Dictionary:
		var upgrades_data: Dictionary = upgrades_value
		for key in upgrades_data.keys():
			upgrades[str(key)] = maxi(int(upgrades_data[key]), 0)
	ascension_level = clampi(int(data.get("ascension_level", 0)), 0, ASCENSION_MAX)
	best_run_score = maxi(int(data.get("best_run_score", 0)), 0)
	tutorial_seen = bool(data.get("tutorial_seen", false))
	leaderboard = _parse_leaderboard(data.get("leaderboard", []))
	win_streak = maxi(int(data.get("win_streak", 0)), 0)
	best_win_streak = maxi(int(data.get("best_win_streak", 0)), win_streak)
	daily_streak = maxi(int(data.get("daily_streak", 0)), 0)
	best_daily_streak = maxi(int(data.get("best_daily_streak", 0)), daily_streak)
	last_daily_date = str(data.get("last_daily_date", ""))
	best_daily_score = maxi(int(data.get("best_daily_score", 0)), 0)
	daily_runs_played = maxi(int(data.get("daily_runs_played", 0)), 0)
	daily_modifier_stats = {}
	var modifier_stats_value: Variant = data.get("daily_modifier_stats", {})
	if modifier_stats_value is Dictionary:
		var modifier_stats_data: Dictionary = modifier_stats_value
		for key in modifier_stats_data.keys():
			var stat_value: Variant = modifier_stats_data[key]
			if stat_value is Dictionary:
				var stat_dict: Dictionary = stat_value
				daily_modifier_stats[str(key)] = {
					"runs": maxi(int(stat_dict.get("runs", 0)), 0),
					"wins": maxi(int(stat_dict.get("wins", 0)), 0),
					"best_score": maxi(int(stat_dict.get("best_score", 0)), 0),
				}
	weekly_runs_played = maxi(int(data.get("weekly_runs_played", 0)), 0)
	weekly_wins = maxi(int(data.get("weekly_wins", 0)), 0)
	weekly_best_score = maxi(int(data.get("weekly_best_score", 0)), 0)
	last_weekly_key = str(data.get("last_weekly_key", ""))
	puzzle_runs_played = maxi(int(data.get("puzzle_runs_played", 0)), 0)
	puzzle_best_score = maxi(int(data.get("puzzle_best_score", 0)), 0)
	puzzle_completed = {}
	var puzzle_completed_value: Variant = data.get("puzzle_completed", {})
	if puzzle_completed_value is Dictionary:
		var puzzle_completed_data: Dictionary = puzzle_completed_value
		for key in puzzle_completed_data.keys():
			puzzle_completed[str(key)] = maxi(int(puzzle_completed_data[key]), 0)
	best_ascension_cleared = clampi(int(data.get("best_ascension_cleared", -1)), -1, ASCENSION_MAX)
	max_deck_size = maxi(int(data.get("max_deck_size", 0)), 0)
	max_relic_count = maxi(int(data.get("max_relic_count", 0)), 0)
	deck_progress = {}
	var deck_progress_value: Variant = data.get("deck_progress", {})
	if deck_progress_value is Dictionary:
		var deck_progress_data: Dictionary = deck_progress_value
		for key in deck_progress_data.keys():
			var deck_key := str(key)
			if deck_key.is_empty():
				continue
			deck_progress[deck_key] = clampi(int(deck_progress_data[key]), -1, ASCENSION_MAX)
	deck_best_scores = {}
	var deck_best_value: Variant = data.get("deck_best_scores", {})
	if deck_best_value is Dictionary:
		var deck_best_data: Dictionary = deck_best_value
		for key in deck_best_data.keys():
			var best_key := str(key)
			if best_key.is_empty():
				continue
			deck_best_scores[best_key] = maxi(int(deck_best_data[key]), 0)
	unlocked_titles = []
	var titles_value: Variant = data.get("unlocked_titles", [])
	if titles_value is Array:
		var raw_titles: Array = titles_value
		for title_value in raw_titles:
			var title_text := str(title_value)
			if not title_text.is_empty() and not unlocked_titles.has(title_text):
				unlocked_titles.append(title_text)
	equipped_title = str(data.get("equipped_title", ""))
	owned_cosmetics = _default_owned_cosmetics()
	var owned_cosmetics_value: Variant = data.get("owned_cosmetics", {})
	if owned_cosmetics_value is Dictionary:
		var owned_data: Dictionary = owned_cosmetics_value
		for category in CosmeticCatalog.CATEGORIES:
			if not owned_data.has(category):
				continue
			var raw_items: Variant = owned_data[category]
			if not raw_items is Array:
				continue
			var parsed: Array[String] = []
			var raw_list: Array = raw_items
			for raw_item in raw_list:
				var item_id := str(raw_item)
				if CosmeticCatalog.is_valid(category, item_id) and not parsed.has(item_id):
					parsed.append(item_id)
			owned_cosmetics[category] = parsed
	equipped_cosmetics = _default_equipped_cosmetics()
	var equipped_cosmetics_value: Variant = data.get("equipped_cosmetics", {})
	if equipped_cosmetics_value is Dictionary:
		var equipped_data: Dictionary = equipped_cosmetics_value
		for category in CosmeticCatalog.CATEGORIES:
			if not equipped_data.has(category):
				continue
			var equipped_id := str(equipped_data[category])
			if CosmeticCatalog.is_valid(category, equipped_id) \
					and is_cosmetic_owned(category, equipped_id):
				equipped_cosmetics[category] = equipped_id
	saved_run = {}
	var saved_run_value: Variant = data.get("saved_run", {})
	if saved_run_value is Dictionary:
		var saved_run_data: Dictionary = saved_run_value
		if saved_run_data.has("run_state"):
			saved_run = saved_run_data.duplicate(true)
	settings = DEFAULT_SETTINGS.duplicate()
	var settings_value: Variant = data.get("settings", {})
	if settings_value is Dictionary:
		var settings_data: Dictionary = settings_value
		for key in DEFAULT_SETTINGS.keys():
			if settings_data.has(key):
				settings[key] = clampi(int(settings_data[key]), 0, 100)
	seen_cards = _strings_to_ids(data.get("seen_cards", []))
	seen_relics = _strings_to_ids(data.get("seen_relics", []))
	card_usage = {}
	var card_usage_value: Variant = data.get("card_usage", {})
	if card_usage_value is Dictionary:
		var card_usage_data: Dictionary = card_usage_value
		for key in card_usage_data.keys():
			card_usage[str(key)] = maxi(int(card_usage_data[key]), 0)
	relic_usage = {}
	var relic_usage_value: Variant = data.get("relic_usage", {})
	if relic_usage_value is Dictionary:
		var relic_usage_data: Dictionary = relic_usage_value
		for key in relic_usage_data.keys():
			relic_usage[str(key)] = maxi(int(relic_usage_data[key]), 0)
	card_wins = _parse_counter_map(data.get("card_wins", {}))
	relic_wins = _parse_counter_map(data.get("relic_wins", {}))
	card_choices = _parse_counter_map(data.get("card_choices", {}))
	relic_choices = _parse_counter_map(data.get("relic_choices", {}))
	_backfill_collection_from_leaderboard()
	for card_id in CardCatalog.get_card_ids():
		if not unlocked_cards.has(card_id):
			unlocked_cards.append(card_id)


func _parse_counter_map(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if raw is Dictionary:
		var source: Dictionary = raw
		for key in source.keys():
			var text := str(key)
			if not text.is_empty():
				result[text] = maxi(int(source[key]), 0)
	return result


func _backfill_collection_from_leaderboard() -> void:
	if not seen_cards.is_empty() or not seen_relics.is_empty():
		return
	if leaderboard.is_empty():
		return
	for entry in leaderboard:
		var deck_list := _string_array(entry.get("deck", []))
		var entry_victory := bool(entry.get("victory", false))
		for card_text in deck_list:
			var card_id := StringName(card_text)
			if not seen_cards.has(card_id):
				seen_cards.append(card_id)
			card_usage[card_text] = int(card_usage.get(card_text, 0)) + 1
			if entry_victory:
				card_wins[card_text] = int(card_wins.get(card_text, 0)) + 1
		var relic_list := _string_array(entry.get("relics", []))
		for relic_text in relic_list:
			var relic_id := StringName(relic_text)
			if not seen_relics.has(relic_id):
				seen_relics.append(relic_id)
			relic_usage[relic_text] = int(relic_usage.get(relic_text, 0)) + 1
			if entry_victory:
				relic_wins[relic_text] = int(relic_wins.get(relic_text, 0)) + 1


func _parse_leaderboard(raw: Variant) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if not raw is Array:
		return entries
	var items: Array = raw
	for item in items:
		if not item is Dictionary:
			continue
		var data: Dictionary = item
		var deck := _string_array(data.get("deck", []))
		var relics := _string_array(data.get("relics", []))
		var deck_id_text := str(data.get("deck_id", "base"))
		if deck_id_text.is_empty():
			deck_id_text = "base"
		entries.append({
			"score": maxi(int(data.get("score", 0)), 0),
			"floors": clampi(int(data.get("floors", 0)), 0, 99),
			"victory": bool(data.get("victory", false)),
			"ascension": clampi(int(data.get("ascension", 0)), 0, ASCENSION_MAX),
			"deck_id": deck_id_text,
			"daily": bool(data.get("daily", false)),
			"daily_date": str(data.get("daily_date", "")),
			"daily_modifier": str(data.get("daily_modifier", "")),
			"weekly": bool(data.get("weekly", false)),
			"weekly_key": str(data.get("weekly_key", "")),
			"puzzle": bool(data.get("puzzle", false)),
			"puzzle_id": str(data.get("puzzle_id", "")),
			"seed": int(data.get("seed", 0)),
			"time": str(data.get("time", "")),
			"timestamp": int(data.get("timestamp", 0)),
			"deck": deck,
			"relics": relics,
		})
	_sort_leaderboard(entries)
	if entries.size() > MAX_LEADERBOARD_ENTRIES:
		entries.resize(MAX_LEADERBOARD_ENTRIES)
	return entries


func _sort_leaderboard(entries: Array[Dictionary]) -> void:
	entries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		var first_score := int(first.get("score", 0))
		var second_score := int(second.get("score", 0))
		if first_score != second_score:
			return first_score > second_score
		var first_victory := bool(first.get("victory", false))
		var second_victory := bool(second.get("victory", false))
		if first_victory != second_victory:
			return first_victory
		return int(first.get("timestamp", 0)) > int(second.get("timestamp", 0))
	)


static func _date_key_to_ordinal(date_key: String) -> int:
	if date_key.is_empty():
		return -1
	var parts := date_key.split("-")
	if parts.size() != 3:
		return -1
	var year := int(parts[0])
	var month := int(parts[1])
	var day := int(parts[2])
	if year <= 0 or month < 1 or month > 12 or day < 1 or day > 31:
		return -1
	var dt := {
		"year": year,
		"month": month,
		"day": day,
		"hour": 12,
		"minute": 0,
		"second": 0,
	}
	return int(Time.get_unix_time_from_datetime_dict(dt) / 86400.0)


static func _string_array(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if raw is Array:
		var items: Array = raw
		for value in items:
			var text := str(value)
			if not text.is_empty():
				result.append(text)
	return result


static func _ids_to_strings(ids: Array[StringName]) -> Array[String]:
	var result: Array[String] = []
	for id in ids:
		result.append(String(id))
	return result


static func _strings_to_ids(raw: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if raw is Array:
		var items: Array = raw
		for value in items:
			var text := str(value)
			if text.is_empty():
				continue
			result.append(StringName(text))
	return result
