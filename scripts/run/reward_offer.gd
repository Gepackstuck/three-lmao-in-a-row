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
