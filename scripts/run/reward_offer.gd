class_name RewardOffer
extends RefCounted

enum Type { CARD, RELIC, UPGRADE, GOLD, SHARD }
enum Rarity { COMMON, UNCOMMON, RARE }

const GOLD_ID := &"gold"
const UPGRADE_HEAL_ID := &"heal"
const UPGRADE_MAX_HP_ID := &"max_hp"
const UPGRADE_GRAVITY_CHARGE_ID := &"gravity_charge"
const UPGRADE_CARD_ID := &"upgrade_card"

var type: Type = Type.GOLD
var id: StringName
var display_name: String = ""
var description: String = ""
var value: int = 0
var rarity: Rarity = Rarity.COMMON
var payload: Dictionary = {}


static func from_dict(data: Dictionary) -> RewardOffer:
	var offer := RewardOffer.new()
	offer.type = _type_from_int(int(data.get("type", 0)))
	offer.id = StringName(str(data.get("id", "")))
	offer.display_name = str(data.get("display_name", ""))
	offer.description = str(data.get("description", ""))
	offer.value = int(data.get("value", 0))
	offer.rarity = _rarity_from_int(int(data.get("rarity", 0)))
	var payload_value: Variant = data.get("payload", {})
	if payload_value is Dictionary:
		var payload_data: Dictionary = payload_value
		offer.payload = payload_data.duplicate(true)
	return offer


static func _type_from_int(value: int) -> Type:
	match value:
		1:
			return Type.RELIC
		2:
			return Type.UPGRADE
		3:
			return Type.GOLD
		4:
			return Type.SHARD
	return Type.CARD


static func _rarity_from_int(value: int) -> Rarity:
	match value:
		1:
			return Rarity.UNCOMMON
		2:
			return Rarity.RARE
	return Rarity.COMMON


func is_safe() -> bool:
	if type == Type.GOLD:
		return true
	if type != Type.UPGRADE:
		return false
	return id == UPGRADE_HEAL_ID or id == UPGRADE_MAX_HP_ID


func to_dict() -> Dictionary:
	return {
		"type": type,
		"id": String(id),
		"display_name": display_name,
		"description": description,
		"value": value,
		"rarity": rarity,
		"payload": payload.duplicate(true),
	}
