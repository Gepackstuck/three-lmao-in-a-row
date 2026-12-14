class_name FloorData
extends RefCounted

enum FloorType { NORMAL, ELITE, BOSS, SHOP, EVENT }

var seed_value: int = 0
var floor_number: int = 1
var floor_type: FloorType = FloorType.NORMAL
var board_size: Vector2i = GridManager.DEFAULT_SIZE
var layout: Array[PackedInt32Array] = []
var modifiers: Array[FloorModifier] = []
var initial_gravity_direction: GravityController.Direction = GravityController.Direction.DOWN
var target_score: int = 0
var turn_limit: int = 0
var reward_options: Array[RewardOffer] = []


func create_grid() -> GridManager:
	var grid := GridManager.new(board_size)
	var loaded := grid.from_rows(layout)
	assert(loaded, "FloorData layout does not match board_size.")
	return grid


func get_modifier_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for modifier in modifiers:
		ids.append(modifier.id)
	return ids


func has_modifier(effect_type: FloorModifier.EffectType) -> bool:
	for modifier in modifiers:
		if modifier.effect_type == effect_type:
			return true
	return false


func get_modifier(effect_type: FloorModifier.EffectType) -> FloorModifier:
	for modifier in modifiers:
		if modifier.effect_type == effect_type:
			return modifier
	return null
