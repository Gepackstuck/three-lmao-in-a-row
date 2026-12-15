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
var boss_name: String = ""
var boss_id: StringName = &""
var boss_mechanic: StringName = &""
var boss_description: String = ""
var boss_color: int = -1
var boss_param: int = 0
var special_cells: Array[Dictionary] = []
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


func to_dict() -> Dictionary:
	var rows: Array = []
	for row in layout:
		var row_values: Array[int] = []
		for value in row:
			row_values.append(int(value))
		rows.append(row_values)
	var modifier_ids: Array[String] = []
	for modifier in modifiers:
		modifier_ids.append(String(modifier.id))
	var special_list: Array = []
	for entry in special_cells:
		special_list.append({
			"x": int(entry.get("x", 0)),
			"y": int(entry.get("y", 0)),
			"kind": str(entry.get("kind", "")),
		})
	var reward_dicts: Array = []
	for offer in reward_options:
		reward_dicts.append(offer.to_dict())
	return {
		"seed_value": seed_value,
		"floor_number": floor_number,
		"floor_type": int(floor_type),
		"board_width": board_size.x,
		"board_height": board_size.y,
		"layout": rows,
		"modifier_ids": modifier_ids,
		"initial_gravity_direction": int(initial_gravity_direction),
		"target_score": target_score,
		"turn_limit": turn_limit,
		"boss_name": boss_name,
		"boss_id": String(boss_id),
		"boss_mechanic": String(boss_mechanic),
		"boss_description": boss_description,
		"boss_color": boss_color,
		"boss_param": boss_param,
		"special_cells": special_list,
		"reward_options": reward_dicts,
	}


static func from_dict(data: Dictionary) -> FloorData:
	var floor_data := FloorData.new()
	floor_data.seed_value = int(data.get("seed_value", 0))
	floor_data.floor_number = maxi(int(data.get("floor_number", 1)), 1)
	floor_data.floor_type = _floor_type_from_value(int(data.get("floor_type", 0)))
	floor_data.board_size = Vector2i(
		maxi(int(data.get("board_width", GridManager.DEFAULT_SIZE.x)), 1),
		maxi(int(data.get("board_height", GridManager.DEFAULT_SIZE.y)), 1)
	)
	floor_data.layout = []
	var layout_value: Variant = data.get("layout", [])
	if layout_value is Array:
		var raw_layout: Array = layout_value
		for row_value in raw_layout:
			var row := PackedInt32Array()
			if row_value is Array:
				var raw_row: Array = row_value
				for cell_value in raw_row:
					row.append(int(cell_value))
			floor_data.layout.append(row)
	var modifiers_value: Variant = data.get("modifier_ids", [])
	if modifiers_value is Array:
		var raw_modifiers: Array = modifiers_value
		for modifier_value in raw_modifiers:
			var modifier := FloorGenerator.modifier_by_id(StringName(str(modifier_value)))
			if modifier != null:
				floor_data.modifiers.append(modifier)
	floor_data.initial_gravity_direction = _gravity_from_value(
		int(data.get("initial_gravity_direction", 0))
	)
	floor_data.target_score = maxi(int(data.get("target_score", 0)), 0)
	floor_data.turn_limit = maxi(int(data.get("turn_limit", 0)), 0)
	floor_data.boss_name = str(data.get("boss_name", ""))
	var boss_id_text := str(data.get("boss_id", ""))
	floor_data.boss_id = StringName(boss_id_text) if not boss_id_text.is_empty() else &""
	var boss_mechanic_text := str(data.get("boss_mechanic", ""))
	floor_data.boss_mechanic = StringName(boss_mechanic_text) \
		if not boss_mechanic_text.is_empty() else &""
	floor_data.boss_description = str(data.get("boss_description", ""))
	floor_data.boss_color = int(data.get("boss_color", -1))
	floor_data.boss_param = maxi(int(data.get("boss_param", 0)), 0)
	var special_value: Variant = data.get("special_cells", [])
	if special_value is Array:
		var raw_specials: Array = special_value
		for entry_value in raw_specials:
			if not entry_value is Dictionary:
				continue
			var entry: Dictionary = entry_value
			var kind_text := str(entry.get("kind", ""))
			if kind_text.is_empty():
				continue
			floor_data.special_cells.append({
				"x": int(entry.get("x", 0)),
				"y": int(entry.get("y", 0)),
				"kind": kind_text,
			})
	var rewards_value: Variant = data.get("reward_options", [])
	if rewards_value is Array:
		var raw_rewards: Array = rewards_value
		for reward_value in raw_rewards:
			if reward_value is Dictionary:
				var reward_data: Dictionary = reward_value
				floor_data.reward_options.append(RewardOffer.from_dict(reward_data))
	return floor_data


static func _floor_type_from_value(value: int) -> FloorType:
	match value:
		1:
			return FloorType.ELITE
		2:
			return FloorType.BOSS
		3:
			return FloorType.SHOP
		4:
			return FloorType.EVENT
	return FloorType.NORMAL


static func _gravity_from_value(value: int) -> GravityController.Direction:
	match posmod(value, 4):
		1:
			return GravityController.Direction.RIGHT
		2:
			return GravityController.Direction.UP
		3:
			return GravityController.Direction.LEFT
	return GravityController.Direction.DOWN
