class_name GridManager
extends RefCounted

signal piece_changed(position: Vector2i, previous_type: int, current_type: int)
signal grid_reset()

enum PieceType { RED, BLUE, GREEN, YELLOW, PURPLE, ORANGE }

const EMPTY := -1
const DEFAULT_SIZE := Vector2i(8, 8)
const PIECE_TYPES: Array[int] = [
	PieceType.RED,
	PieceType.BLUE,
	PieceType.GREEN,
	PieceType.YELLOW,
	PieceType.PURPLE,
	PieceType.ORANGE,
]

var width: int
var height: int

var _cells: Array[PackedInt32Array] = []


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
	grid_reset.emit()
	return true


func clear() -> void:
	for y in height:
		_cells[y].fill(EMPTY)
	grid_reset.emit()


func copy() -> GridManager:
	var clone := GridManager.new(Vector2i(width, height))
	clone.from_rows(to_rows())
	return clone


func _is_storable(piece_type: int) -> bool:
	return piece_type == EMPTY or is_piece_type(piece_type)
