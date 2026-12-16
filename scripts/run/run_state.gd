class_name RunState
extends RefCounted

const DEFAULT_MAX_HP := 30
const DEFAULT_GRAVITY_CHARGES := 3
const MAX_DECK_SIZE := 6
const MAX_RELIC_COUNT := 8

var run_seed: int = 0
var floor_number: int = 1
var floors_cleared: int = 0
var hp: int = DEFAULT_MAX_HP
var max_hp: int = DEFAULT_MAX_HP
var gold: int = 0
var gravity_charges: int = DEFAULT_GRAVITY_CHARGES
var max_gravity_charges: int = DEFAULT_GRAVITY_CHARGES
var deck: Array[StringName] = []
# Per-slot data follows the physical card through reordering/removal and saves.
var card_progress: Array[Dictionary] = []
var discharge_multiplier := 1.0
var relic_ids: Array[StringName] = []
var shard_ids: Array[StringName] = []
var unlocked_cards: Array[StringName] = []
var cheat_death_used: bool = false
var free_rotations_remaining: int = 0
var run_score: int = 0
var is_daily: bool = false
var daily_date: String = ""
var ascension_level: int = 0
var deck_id: StringName = &"base"
var bonus_turns_per_floor: int = 0
var ice_break_bonus_extra: int = 0
var cascade_score_bonus: int = 0
var cascade_charge_perk: int = 0
var free_shop_rerolls_per_shop: int = 0
var endless: bool = false
var pending_route_turns: int = 0
var pending_route_free_levers: int = 0
var pending_route_upgrades: int = 0
var pending_floor_curse_id: StringName = &""
var combo_bonus_multiplier: int = 1
var turn_limit_modifier: int = 0
var free_lever_interval: int = 0
var target_bonus_percent: int = 0
var flat_turns_per_floor: int = 0
var shop_discount_percent: int = 0
var daily_modifier_id: StringName = &""
var daily_modifier_title: String = ""
var daily_modifier_description: String = ""
var is_weekly: bool = false
var weekly_key: String = ""
var weekly_title: String = ""
var weekly_rule_text: String = ""
var is_puzzle: bool = false
var puzzle_id: StringName = &""
var picked_cards: Dictionary = {}
var picked_relics: Dictionary = {}


func record_card_pick(card_id: StringName) -> void:
	var key := String(card_id)
	picked_cards[key] = int(picked_cards.get(key, 0)) + 1


func record_relic_pick(relic_id: StringName) -> void:
	var key := String(relic_id)
	picked_relics[key] = int(picked_relics.get(key, 0)) + 1


func combo_score_bonus(groups: int, colors: int) -> int:
	var base := 15 * (groups - 1) + 25 * (colors - 1)
	if base <= 0:
		return 0
	return base * maxi(combo_bonus_multiplier, 1)


func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount


func spend_gold(amount: int) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	return true


func heal(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous := hp
	hp = mini(hp + amount, max_hp)
	return hp - previous


func increase_max_hp(amount: int) -> int:
	if amount <= 0:
		return 0
	max_hp += amount
	hp = mini(hp + amount, max_hp)
	return amount


func take_damage(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous := hp
	hp = maxi(hp - amount, 0)
	return previous - hp


func is_dead() -> bool:
	return hp <= 0


func add_card(card_id: StringName) -> bool:
	sync_card_progress()
	if card_id == &"" or is_deck_full():
		return false
	deck.append(card_id)
	card_progress.append({"id": String(card_id)})
	return true


func is_deck_full() -> bool:
	return deck.size() >= MAX_DECK_SIZE


func replace_card(from_id: StringName, to_id: StringName) -> bool:
	sync_card_progress()
	if to_id == &"":
		return false
	var index := deck.find(from_id)
	if index < 0:
		return false
	deck[index] = to_id
	card_progress[index] = {"id": String(to_id)}
	return true


func remove_card(card_id: StringName) -> bool:
	sync_card_progress()
	var index := deck.find(card_id)
	if index < 0:
		return false
	deck.remove_at(index)
	card_progress.remove_at(index)
	return true


func remove_card_at(index: int) -> StringName:
	sync_card_progress()
	if index < 0 or index >= deck.size():
		return &""
	var card_id := deck[index]
	deck.remove_at(index)
	card_progress.remove_at(index)
	return card_id


func move_card(from_index: int, to_index: int) -> bool:
	sync_card_progress()
	if from_index < 0 or from_index >= deck.size():
		return false
	if to_index < 0 or to_index >= deck.size():
		return false
	if from_index == to_index:
		return false
	var progress := card_progress[from_index]
	card_progress.remove_at(from_index)
	card_progress.insert(to_index, progress)
	var card_id := deck[from_index]
	deck.remove_at(from_index)
	deck.insert(to_index, card_id)
	return true


func merge_cards(from_id: StringName, to_id: StringName) -> bool:
	sync_card_progress()
	if from_id == &"":
		return false
	if to_id != &"":
		var first_index := deck.find(from_id)
		if first_index < 0:
			return false
		var second_index := deck.find(from_id, first_index + 1)
		if second_index < 0:
			return false
		deck[first_index] = to_id
		card_progress[first_index] = {"id": String(to_id)}
		card_progress.remove_at(second_index)
		deck.remove_at(second_index)
		return true
	var indices := _merge_pair_indices(from_id)
	if indices.size() < 2:
		return false
	var first := indices[0]
	var second := indices[1]
	var merged: Dictionary = card_progress[first].duplicate(true)
	merged["id"] = String(from_id)
	merged["merge_level"] = int(merged.get("merge_level", 0)) + 1
	card_progress[first] = merged
	card_progress.remove_at(second)
	deck.remove_at(second)
	return true


func has_merge_pair(card_id: StringName) -> bool:
	sync_card_progress()
	return _merge_pair_indices(card_id).size() >= 2


func _merge_pair_indices(card_id: StringName) -> Array[int]:
	var indices: Array[int] = []
	var first_by_level: Dictionary = {}
	for index in deck.size():
		if deck[index] != card_id:
			continue
		var level := int(card_progress[index].get("merge_level", 0))
		if first_by_level.has(level):
			indices.append(int(first_by_level[level]))
			indices.append(index)
			return indices
		first_by_level[level] = index
	return indices


func add_shard(shard_id: StringName) -> bool:
	if shard_id == &"":
		return false
	shard_ids.append(shard_id)
	return true


func remove_shard(shard_id: StringName) -> bool:
	var index := shard_ids.find(shard_id)
	if index < 0:
		return false
	shard_ids.remove_at(index)
	return true


func add_relic(relic_id: StringName) -> bool:
	if relic_id == &"" or relic_ids.has(relic_id) or relic_ids.size() >= MAX_RELIC_COUNT:
		return false
	relic_ids.append(relic_id)
	return true


func is_relic_full() -> bool:
	return relic_ids.size() >= MAX_RELIC_COUNT


func add_gravity_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous := gravity_charges
	gravity_charges = mini(gravity_charges + amount, max_gravity_charges)
	var overflow := maxi(amount - (gravity_charges - previous), 0)
	if overflow > 0:
		sync_card_progress()
		for index in deck.size():
			if deck[index] == &"condenser":
				var previous_reserve := int(card_progress[index].get("reserve", 0))
				card_progress[index]["reserve"] = mini(previous_reserve + overflow, 12)
				card_progress[index]["charged_total"] = int(card_progress[index].get("charged_total", 0)) + int(card_progress[index]["reserve"]) - previous_reserve
	return gravity_charges - previous


func increase_max_gravity_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	max_gravity_charges += amount
	gravity_charges = mini(gravity_charges + amount, max_gravity_charges)
	return amount


func drain_gravity_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous := gravity_charges
	gravity_charges = maxi(gravity_charges - amount, 0)
	return previous - gravity_charges


func to_dict() -> Dictionary:
	sync_card_progress()
	return {
		"seed": run_seed,
		"floor_number": floor_number,
		"floors_cleared": floors_cleared,
		"hp": hp,
		"max_hp": max_hp,
		"gold": gold,
		"gravity_charges": gravity_charges,
		"max_gravity_charges": max_gravity_charges,
		"deck": _ids_to_strings(deck),
		"card_progress": card_progress.duplicate(true),
		"discharge_multiplier": discharge_multiplier,
		"relic_ids": _ids_to_strings(relic_ids),
		"shard_ids": _ids_to_strings(shard_ids),
		"unlocked_cards": _ids_to_strings(unlocked_cards),
		"cheat_death_used": cheat_death_used,
		"free_rotations_remaining": free_rotations_remaining,
		"run_score": run_score,
		"is_daily": is_daily,
		"daily_date": daily_date,
		"ascension_level": ascension_level,
		"deck_id": String(deck_id),
		"bonus_turns_per_floor": bonus_turns_per_floor,
		"ice_break_bonus_extra": ice_break_bonus_extra,
		"cascade_score_bonus": cascade_score_bonus,
		"cascade_charge_perk": cascade_charge_perk,
		"free_shop_rerolls_per_shop": free_shop_rerolls_per_shop,
		"endless": endless,
		"pending_route_turns": pending_route_turns,
		"pending_route_free_levers": pending_route_free_levers,
		"pending_route_upgrades": pending_route_upgrades,
		"pending_floor_curse_id": String(pending_floor_curse_id),
		"combo_bonus_multiplier": combo_bonus_multiplier,
		"turn_limit_modifier": turn_limit_modifier,
		"free_lever_interval": free_lever_interval,
		"target_bonus_percent": target_bonus_percent,
		"flat_turns_per_floor": flat_turns_per_floor,
		"shop_discount_percent": shop_discount_percent,
		"daily_modifier_id": String(daily_modifier_id),
		"daily_modifier_title": daily_modifier_title,
		"daily_modifier_description": daily_modifier_description,
		"is_weekly": is_weekly,
		"weekly_key": weekly_key,
		"weekly_title": weekly_title,
		"weekly_rule_text": weekly_rule_text,
		"is_puzzle": is_puzzle,
		"puzzle_id": String(puzzle_id),
		"picked_cards": picked_cards.duplicate(true),
		"picked_relics": picked_relics.duplicate(true),
	}


func restore_from_dict(data: Dictionary) -> void:
	var restored := RunState.from_dict(data)
	run_seed = restored.run_seed
	floor_number = restored.floor_number
	floors_cleared = restored.floors_cleared
	hp = restored.hp
	max_hp = restored.max_hp
	gold = restored.gold
	gravity_charges = restored.gravity_charges
	max_gravity_charges = restored.max_gravity_charges
	deck = restored.deck
	card_progress = restored.card_progress
	discharge_multiplier = restored.discharge_multiplier
	relic_ids = restored.relic_ids
	shard_ids = restored.shard_ids
	unlocked_cards = restored.unlocked_cards
	cheat_death_used = restored.cheat_death_used
	free_rotations_remaining = restored.free_rotations_remaining
	run_score = restored.run_score
	is_daily = restored.is_daily
	daily_date = restored.daily_date
	ascension_level = restored.ascension_level
	deck_id = restored.deck_id
	bonus_turns_per_floor = restored.bonus_turns_per_floor
	ice_break_bonus_extra = restored.ice_break_bonus_extra
	cascade_score_bonus = restored.cascade_score_bonus
	cascade_charge_perk = restored.cascade_charge_perk
	free_shop_rerolls_per_shop = restored.free_shop_rerolls_per_shop
	endless = restored.endless
	pending_route_turns = restored.pending_route_turns
	pending_route_free_levers = restored.pending_route_free_levers
	pending_route_upgrades = restored.pending_route_upgrades
	pending_floor_curse_id = restored.pending_floor_curse_id
	combo_bonus_multiplier = restored.combo_bonus_multiplier
	turn_limit_modifier = restored.turn_limit_modifier
	free_lever_interval = restored.free_lever_interval
	target_bonus_percent = restored.target_bonus_percent
	flat_turns_per_floor = restored.flat_turns_per_floor
	shop_discount_percent = restored.shop_discount_percent
	daily_modifier_id = restored.daily_modifier_id
	daily_modifier_title = restored.daily_modifier_title
	daily_modifier_description = restored.daily_modifier_description
	is_weekly = restored.is_weekly
	weekly_key = restored.weekly_key
	weekly_title = restored.weekly_title
	weekly_rule_text = restored.weekly_rule_text
	is_puzzle = restored.is_puzzle
	puzzle_id = restored.puzzle_id
	picked_cards = restored.picked_cards
	picked_relics = restored.picked_relics


static func from_dict(data: Dictionary) -> RunState:
	var state := RunState.new()
	state.run_seed = int(data.get("seed", 0))
	state.floor_number = maxi(int(data.get("floor_number", 1)), 1)
	state.floors_cleared = maxi(int(data.get("floors_cleared", 0)), 0)
	state.max_hp = maxi(int(data.get("max_hp", DEFAULT_MAX_HP)), 1)
	state.hp = clampi(int(data.get("hp", state.max_hp)), 0, state.max_hp)
	state.gold = maxi(int(data.get("gold", 0)), 0)
	state.max_gravity_charges = maxi(
		int(data.get("max_gravity_charges", DEFAULT_GRAVITY_CHARGES)),
		0
	)
	state.gravity_charges = clampi(
		int(data.get("gravity_charges", state.max_gravity_charges)),
		0,
		state.max_gravity_charges
	)
	state.deck = _strings_to_ids(data.get("deck", []))
	var raw_progress: Variant = data.get("card_progress", [])
	if raw_progress is Array:
		for entry in raw_progress:
			state.card_progress.append(entry.duplicate(true) if entry is Dictionary else {})
	state.sync_card_progress()
	state.discharge_multiplier = clampf(float(data.get("discharge_multiplier", 1.0)), 1.0, 4096.0)
	state.relic_ids = _strings_to_ids(data.get("relic_ids", []))
	state.shard_ids = _strings_to_ids(data.get("shard_ids", []))
	state.unlocked_cards = _strings_to_ids(data.get("unlocked_cards", []))
	state.cheat_death_used = bool(data.get("cheat_death_used", false))
	state.free_rotations_remaining = maxi(int(data.get("free_rotations_remaining", 0)), 0)
	state.run_score = maxi(int(data.get("run_score", 0)), 0)
	state.is_daily = bool(data.get("is_daily", false))
	state.daily_date = str(data.get("daily_date", ""))
	state.ascension_level = clampi(int(data.get("ascension_level", 0)), 0, RunSetupCatalog.max_stake_level())
	var deck_text := str(data.get("deck_id", "base"))
	state.deck_id = StringName(deck_text) if not deck_text.is_empty() else &"base"
	state.bonus_turns_per_floor = maxi(int(data.get("bonus_turns_per_floor", 0)), 0)
	state.ice_break_bonus_extra = maxi(int(data.get("ice_break_bonus_extra", 0)), 0)
	state.cascade_score_bonus = maxi(int(data.get("cascade_score_bonus", 0)), 0)
	state.cascade_charge_perk = maxi(int(data.get("cascade_charge_perk", 0)), 0)
	state.free_shop_rerolls_per_shop = maxi(int(data.get("free_shop_rerolls_per_shop", 0)), 0)
	state.endless = bool(data.get("endless", false))
	state.pending_route_turns = maxi(int(data.get("pending_route_turns", 0)), 0)
	state.pending_route_free_levers = maxi(int(data.get("pending_route_free_levers", 0)), 0)
	state.pending_route_upgrades = maxi(int(data.get("pending_route_upgrades", 0)), 0)
	var pending_curse_text := str(data.get("pending_floor_curse_id", ""))
	state.pending_floor_curse_id = StringName(pending_curse_text) if not pending_curse_text.is_empty() else &""
	state.combo_bonus_multiplier = maxi(int(data.get("combo_bonus_multiplier", 1)), 1)
	state.turn_limit_modifier = clampi(int(data.get("turn_limit_modifier", 0)), -2, 2)
	state.free_lever_interval = maxi(int(data.get("free_lever_interval", 0)), 0)
	state.target_bonus_percent = clampi(int(data.get("target_bonus_percent", 0)), 0, 100)
	state.flat_turns_per_floor = clampi(int(data.get("flat_turns_per_floor", 0)), 0, 4)
	state.shop_discount_percent = clampi(int(data.get("shop_discount_percent", 0)), 0, 50)
	var daily_id_text := str(data.get("daily_modifier_id", ""))
	state.daily_modifier_id = StringName(daily_id_text) if not daily_id_text.is_empty() else &""
	state.daily_modifier_title = str(data.get("daily_modifier_title", ""))
	state.daily_modifier_description = str(data.get("daily_modifier_description", ""))
	state.is_weekly = bool(data.get("is_weekly", false))
	state.weekly_key = str(data.get("weekly_key", ""))
	state.weekly_title = str(data.get("weekly_title", ""))
	state.weekly_rule_text = str(data.get("weekly_rule_text", ""))
	state.is_puzzle = bool(data.get("is_puzzle", false))
	var puzzle_id_text := str(data.get("puzzle_id", ""))
	state.puzzle_id = StringName(puzzle_id_text) if not puzzle_id_text.is_empty() else &""
	state.picked_cards = _parse_counter_dict(data.get("picked_cards", {}))
	state.picked_relics = _parse_counter_dict(data.get("picked_relics", {}))
	return state


static func _parse_counter_dict(raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if raw is Dictionary:
		var source: Dictionary = raw
		for key in source.keys():
			var text := str(key)
			if not text.is_empty():
				result[text] = maxi(int(source[key]), 0)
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


func sync_card_progress() -> void:
	card_progress.resize(deck.size())
	for index in deck.size():
		var entry: Dictionary = card_progress[index] if card_progress[index] != null else {}
		if str(entry.get("id", "")) != String(deck[index]):
			entry = {"id": String(deck[index])}
		entry["ice_chips"] = maxi(int(entry.get("ice_chips", 0)), 0)
		entry["reserve"] = clampi(int(entry.get("reserve", 0)), 0, 12)
		entry["merge_level"] = maxi(int(entry.get("merge_level", 0)), 0)
		card_progress[index] = entry


func record_frozen_clear(_position: Vector2i) -> void:
	sync_card_progress()
	for index in deck.size():
		if deck[index] == &"ice_bank":
			card_progress[index]["ice_chips"] = int(card_progress[index].get("ice_chips", 0)) + 2


func begin_engine_turn() -> void:
	discharge_multiplier = 1.0


func discharge_condenser() -> float:
	# Called only AFTER an allowed lever activation. Does not grant another use.
	sync_card_progress()
	discharge_multiplier = 1.0
	for index in deck.size():
		if deck[index] != &"condenser":
			continue
		var reserve := int(card_progress[index].get("reserve", 0))
		if reserve > 0:
			card_progress[index]["discharges"] = int(card_progress[index].get("discharges", 0)) + 1
			card_progress[index]["spent_total"] = int(card_progress[index].get("spent_total", 0)) + reserve
		discharge_multiplier *= 1.0 + 0.25 * float(reserve)
		card_progress[index]["reserve"] = 0
	return discharge_multiplier


func engine_status_text() -> String:
	sync_card_progress()
	var lines: Array[String] = []
	for index in deck.size():
		if deck[index] == &"thermal_reactor":
			lines.append("РЕАКТОР: ×1 + 0.15 ЗА ВОЛНУ С 4-Й")
		elif deck[index] == &"ice_bank":
			lines.append("ЛЕДЯНОЙ БАНК %d: +%d СИЛЫ" % [index + 1, int(card_progress[index].get("ice_chips", 0))])
		elif deck[index] == &"condenser":
			var reserve := int(card_progress[index].get("reserve", 0))
			lines.append("КОНДЕНСАТОР %d: %d/12 / РАЗРЯД ×%.2f" % [index + 1, reserve, 1.0 + 0.25 * float(reserve)])
	if discharge_multiplier > 1.0:
		lines.append("АКТИВНЫЙ РАЗРЯД ×%.2f" % discharge_multiplier)
	return "\n".join(lines)


func engine_score_multiplier(cascade_step: int) -> float:
	var factor := discharge_multiplier if deck.has(&"condenser") else 1.0
	var heat := 1.0 + 0.15 * float(maxi(cascade_step - 3, 0))
	for card_id in deck:
		if card_id == &"thermal_reactor":
			factor *= heat
	return factor


func condenser_reserve_total() -> int:
	if not deck.has(&"condenser"):
		return 0
	sync_card_progress()
	var total := 0
	for index in deck.size():
		if deck[index] == &"condenser":
			total += int(card_progress[index].get("reserve", 0))
	return total
