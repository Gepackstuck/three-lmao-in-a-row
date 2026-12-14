extends Node

const CURRENT_VERSION := 2
const DEFAULT_SAVE_PATH := "user://meta.save"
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
const ASCENSION_MAX := 5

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
	meta_currency += maxi(result.meta_currency_gained, 0)
	runs_played += 1
	if result.victory:
		wins += 1
	best_floor = maxi(best_floor, result.floors_cleared)
	total_floors_cleared += maxi(result.floors_cleared, 0)
	total_gold += maxi(result.final_gold, 0)
	best_run_score = maxi(best_run_score, maxi(result.final_score, 0))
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


func get_daily_seed() -> int:
	var date := Time.get_date_dict_from_system()
	return absi(hash([date.get("year", 2026), date.get("month", 1), date.get("day", 1), "daily"]))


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
