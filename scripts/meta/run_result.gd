class_name RunResult
extends RefCounted

const META_CURRENCY_PER_FLOOR := 5
const VICTORY_META_BONUS := 25

var run_seed: int = 0
var victory: bool = false
var floors_cleared: int = 0
var final_gold: int = 0
var final_score: int = 0
var meta_currency_gained: int = 0
var ascension_level: int = 0
var deck_id: StringName = &"base"
var is_daily: bool = false
var daily_date: String = ""
var daily_modifier_id: StringName = &""
var is_weekly: bool = false
var weekly_key: String = ""
var is_puzzle: bool = false
var puzzle_id: StringName = &""
var leaderboard_rank: int = 0
var is_new_best_score: bool = false
var unlocked_ids: Array[StringName] = []
var discovered_mutations: Array[StringName] = []
var mutation_observations: Dictionary = {}
var final_state: Dictionary = {}


func _init(p_run_state: RunState = null, p_victory: bool = false) -> void:
	if p_run_state == null:
		return
	run_seed = p_run_state.run_seed
	victory = p_victory
	floors_cleared = p_run_state.floors_cleared
	final_gold = p_run_state.gold
	final_score = p_run_state.run_score
	ascension_level = p_run_state.ascension_level
	deck_id = p_run_state.deck_id
	is_daily = p_run_state.is_daily
	daily_date = p_run_state.daily_date
	daily_modifier_id = p_run_state.daily_modifier_id
	is_weekly = p_run_state.is_weekly
	weekly_key = p_run_state.weekly_key
	is_puzzle = p_run_state.is_puzzle
	puzzle_id = p_run_state.puzzle_id
	meta_currency_gained = calculate_meta_currency(final_gold, floors_cleared, victory)
	final_state = p_run_state.to_dict()


static func calculate_meta_currency(
	p_final_gold: int,
	p_floors_cleared: int,
	p_victory: bool
) -> int:
	var gold_value := maxi(p_final_gold, 0)
	var floor_value := maxi(p_floors_cleared, 0) * META_CURRENCY_PER_FLOOR
	var victory_bonus := VICTORY_META_BONUS if p_victory else 0
	return gold_value + floor_value + victory_bonus


func to_dict() -> Dictionary:
	var unlocked_strings: Array[String] = []
	for id in unlocked_ids:
		unlocked_strings.append(String(id))
	var discovered_strings: Array[String] = []
	for id in discovered_mutations:
		discovered_strings.append(String(id))
	return {
		"seed": run_seed,
		"victory": victory,
		"floors_cleared": floors_cleared,
		"final_gold": final_gold,
		"final_score": final_score,
		"meta_currency_gained": meta_currency_gained,
		"ascension_level": ascension_level,
		"deck_id": String(deck_id),
		"is_daily": is_daily,
		"daily_date": daily_date,
		"daily_modifier_id": String(daily_modifier_id),
		"is_weekly": is_weekly,
		"weekly_key": weekly_key,
		"is_puzzle": is_puzzle,
		"puzzle_id": String(puzzle_id),
		"leaderboard_rank": leaderboard_rank,
		"is_new_best_score": is_new_best_score,
		"unlocked_ids": unlocked_strings,
		"discovered_mutations": discovered_strings,
		"mutation_observations": mutation_observations.duplicate(true),
		"final_state": final_state.duplicate(true),
	}
