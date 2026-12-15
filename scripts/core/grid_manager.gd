class_name GridManager
extends RefCounted

signal piece_changed(position: Vector2i, previous_type: int, current_type: int)
signal cell_status_changed(position: Vector2i)
signal grid_reset()
# Emitted only for a real deletion, before frozen metadata is removed.
signal frozen_piece_cleared(position: Vector2i)

enum PieceType { RED, BLUE, GREEN, YELLOW, PURPLE, ORANGE }

const EMPTY := -1
const DEFAULT_SIZE := Vector2i(9, 9)
const PIECE_TYPES: Array[int] = [
	PieceType.RED,
	PieceType.BLUE,
	PieceType.GREEN,
	PieceType.YELLOW,
	PieceType.PURPLE,
	PieceType.ORANGE,
]
const SPECIAL_KINDS: Array[StringName] = [&"gold", &"bomb", &"rainbow", &"glass"]

var width: int
var height: int

var _cells: Array[PackedInt32Array] = []
var _frozen: Dictionary = {}
var _blocked: Dictionary = {}
var _special_cells: Dictionary = {}


func _init(size: Vector2i = DEFAULT_SIZE) -> void:
	assert(size.x > 0 and size.y > 0, "Grid size must be positive.")
	width = size.x
	height = size.y
	for y in height:
		var row := PackedInt32Array()
		row.resize(width)
		row.fill(EMPTY)
		_cells.append(row)


func is_valid_position(position: Vector2i) -> bool:
	return position.x >= 0 and position.x < width and position.y >= 0 and position.y < height


func is_piece_type(piece_type: int) -> bool:
	return PIECE_TYPES.has(piece_type)


func get_piece(position: Vector2i) -> int:
	if not is_valid_position(position):
		return EMPTY
	return _cells[position.y][position.x]


func set_piece(position: Vector2i, piece_type: int) -> bool:
	if not is_valid_position(position) or not _is_storable(piece_type):
		return false
	var previous_type := _cells[position.y][position.x]
	if previous_type == piece_type:
		return true
	_cells[position.y][position.x] = piece_type
	if piece_type == EMPTY:
		if previous_type != EMPTY and is_frozen(position):
			frozen_piece_cleared.emit(position)
		_clear_status(position)
	piece_changed.emit(position, previous_type, piece_type)
	return true


func clear_piece(position: Vector2i) -> bool:
	return set_piece(position, EMPTY)


func swap(first: Vector2i, second: Vector2i) -> bool:
	if not is_valid_position(first) or not is_valid_position(second):
		return false
	if first == second:
		return true
	var first_type := get_piece(first)
	var second_type := get_piece(second)
	if first_type == second_type:
		return true
	_cells[first.y][first.x] = second_type
	_cells[second.y][second.x] = first_type
	piece_changed.emit(first, first_type, second_type)
	piece_changed.emit(second, second_type, first_type)
	return true


func is_empty(position: Vector2i) -> bool:
	return is_valid_position(position) and _cells[position.y][position.x] == EMPTY


func freeze_cell(position: Vector2i, turns: int) -> bool:
	if not is_valid_position(position) or is_empty(position) or turns <= 0:
		return false
	var previous := int(_frozen.get(position, 0))
	_frozen[position] = maxi(previous, turns)
	cell_status_changed.emit(position)
	return true


func block_cell(position: Vector2i, turns: int) -> bool:
	if not is_valid_position(position) or turns <= 0:
		return false
	var previous := int(_blocked.get(position, 0))
	_blocked[position] = maxi(previous, turns)
	cell_status_changed.emit(position)
	return true


func set_special_cell(position: Vector2i, kind: StringName) -> bool:
	if not is_valid_position(position) or is_empty(position) or not SPECIAL_KINDS.has(kind):
		return false
	if _special_cells.has(position) and _special_cells[position] == kind:
		return true
	_special_cells[position] = kind
	cell_status_changed.emit(position)
	return true


func clear_special_cell(position: Vector2i) -> bool:
	if not _special_cells.erase(position):
		return false
	cell_status_changed.emit(position)
	return true


func has_special_cell(position: Vector2i) -> bool:
	return _special_cells.has(position)


func get_special_cell_kind(position: Vector2i) -> StringName:
	if _special_cells.has(position):
		return _special_cells[position]
	return &""


func is_gold_cell(position: Vector2i) -> bool:
	return _special_cells.get(position, &"") == &"gold"


func is_bomb_cell(position: Vector2i) -> bool:
	return _special_cells.get(position, &"") == &"bomb"


func is_rainbow_cell(position: Vector2i) -> bool:
	return _special_cells.get(position, &"") == &"rainbow"


func is_glass_cell(position: Vector2i) -> bool:
	return _special_cells.get(position, &"") == &"glass"


func get_special_cells() -> Dictionary:
	return _special_cells.duplicate()


func get_special_cells_of_kind(kind: StringName) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for position in _special_cells.keys():
		if _special_cells[position] == kind:
			cells.append(position)
	return cells


func get_cell_score_multiplier(position: Vector2i) -> int:
	if not is_rainbow_cell(position):
		return 1
	return 2


func is_frozen(position: Vector2i) -> bool:
	return _frozen.has(position)


func is_blocked(position: Vector2i) -> bool:
	return _blocked.has(position)


func is_immovable(position: Vector2i) -> bool:
	return is_blocked(position)


func get_frozen_turns(position: Vector2i) -> int:
	return int(_frozen.get(position, 0))


func get_blocked_turns(position: Vector2i) -> int:
	return int(_blocked.get(position, 0))


func get_immovable_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in height:
		for x in width:
			var position := Vector2i(x, y)
			if is_immovable(position):
				cells.append(position)
	return cells


func get_frosted_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y in height:
		for x in width:
			var position := Vector2i(x, y)
			if is_frozen(position):
				cells.append(position)
	return cells


func tick_cell_statuses() -> Array[Vector2i]:
	var changed: Array[Vector2i] = []
	for position in _frozen.keys():
		var turns := int(_frozen[position]) - 1
		if turns <= 0:
			_frozen.erase(position)
		else:
			_frozen[position] = turns
		changed.append(position)
	for position in _blocked.keys():
		var turns := int(_blocked[position]) - 1
		if turns <= 0:
			_blocked.erase(position)
		else:
			_blocked[position] = turns
		changed.append(position)
	for position in changed:
		cell_status_changed.emit(position)
	return changed


func get_empty_cells() -> Array[Vector2i]:
	var empty_cells: Array[Vector2i] = []
	for y in height:
		for x in width:
			if _cells[y][x] == EMPTY:
				empty_cells.append(Vector2i(x, y))
	return empty_cells


func to_rows() -> Array[PackedInt32Array]:
	var rows: Array[PackedInt32Array] = []
	for y in height:
		rows.append(_cells[y].duplicate())
	return rows


func from_rows(rows: Array[PackedInt32Array]) -> bool:
	if rows.size() != height:
		return false
	for row in rows:
		if row.size() != width:
			return false
		for piece_type in row:
			if not _is_storable(piece_type):
				return false
	for y in height:
		_cells[y] = rows[y].duplicate()
	_clear_all_statuses()
	grid_reset.emit()
	return true


func clear() -> void:
	for y in height:
		_cells[y].fill(EMPTY)
	_clear_all_statuses()
	grid_reset.emit()


func copy() -> GridManager:
	var clone := GridManager.new(Vector2i(width, height))
	clone.from_rows(to_rows())
	clone._frozen = _frozen.duplicate()
	clone._blocked = _blocked.duplicate()
	clone._special_cells = _special_cells.duplicate()
	return clone


func capture_state() -> Dictionary:
	return {
		"rows": to_rows(),
		"frozen": _frozen.duplicate(),
		"blocked": _blocked.duplicate(),
		"special_cells": _special_cells.duplicate(),
	}


func restore_state(data: Dictionary) -> bool:
	var rows_value: Variant = data.get("rows", [])
	if not rows_value is Array:
		return false
	var raw_rows: Array = rows_value
	if raw_rows.size() != height:
		return false
	var typed_rows: Array[PackedInt32Array] = []
	for row_value in raw_rows:
		if not row_value is PackedInt32Array:
			return false
		var row: PackedInt32Array = row_value
		if row.size() != width:
			return false
		typed_rows.append(row.duplicate())
	for y in height:
		_cells[y] = typed_rows[y]
	_clear_all_statuses()
	var frozen_value: Variant = data.get("frozen", {})
	if frozen_value is Dictionary:
		var frozen_data: Dictionary = frozen_value
		for cell in frozen_data.keys():
			if cell is Vector2i and is_valid_position(cell) and not is_empty(cell):
				_frozen[cell] = maxi(int(frozen_data[cell]), 1)
	var blocked_value: Variant = data.get("blocked", {})
	if blocked_value is Dictionary:
		var blocked_data: Dictionary = blocked_value
		for cell in blocked_data.keys():
			if cell is Vector2i and is_valid_position(cell):
				_blocked[cell] = maxi(int(blocked_data[cell]), 1)
	var special_value: Variant = data.get("special_cells", {})
	if special_value is Dictionary:
		var special_data: Dictionary = special_value
		for cell in special_data.keys():
			if not cell is Vector2i or not is_valid_position(cell) or is_empty(cell):
				continue
			var kind := StringName(str(special_data[cell]))
			if SPECIAL_KINDS.has(kind):
				_special_cells[cell] = kind
	grid_reset.emit()
	return true


func _is_storable(piece_type: int) -> bool:
	return piece_type == EMPTY or is_piece_type(piece_type)


func _clear_status(position: Vector2i) -> void:
	var changed := false
	if _frozen.erase(position):
		changed = true
	if _blocked.erase(position):
		changed = true
	if _special_cells.erase(position):
		changed = true
	if changed:
		cell_status_changed.emit(position)


func _clear_all_statuses() -> void:
	_frozen.clear()
	_blocked.clear()
	_special_cells.clear()
