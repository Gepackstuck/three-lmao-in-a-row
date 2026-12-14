class_name RunState
extends RefCounted

const DEFAULT_MAX_HP := 30
const DEFAULT_GRAVITY_CHARGES := 3

var run_seed: int = 0
var floor_number: int = 1
var floors_cleared: int = 0
var hp: int = DEFAULT_MAX_HP
var max_hp: int = DEFAULT_MAX_HP
var gold: int = 0
var gravity_charges: int = DEFAULT_GRAVITY_CHARGES
var max_gravity_charges: int = DEFAULT_GRAVITY_CHARGES
var deck: Array[StringName] = []
var relic_ids: Array[StringName] = []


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
	if card_id == &"":
		return false
	deck.append(card_id)
	return true


func replace_card(from_id: StringName, to_id: StringName) -> bool:
	if to_id == &"":
		return false
	var index := deck.find(from_id)
	if index < 0:
		return false
	deck[index] = to_id
	return true


func add_relic(relic_id: StringName) -> bool:
	if relic_id == &"" or relic_ids.has(relic_id):
		return false
	relic_ids.append(relic_id)
	return true


func add_gravity_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous := gravity_charges
	gravity_charges = mini(gravity_charges + amount, max_gravity_charges)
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
		"relic_ids": _ids_to_strings(relic_ids),
	}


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
	state.relic_ids = _strings_to_ids(data.get("relic_ids", []))
	return state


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
