class_name GravityController
extends RefCounted

enum Direction { DOWN, RIGHT, UP, LEFT }

signal direction_changed(direction: Direction)
signal charges_changed(charges: int)
signal resolving_changed(is_resolving: bool)

class Move extends RefCounted:
	var from: Vector2i
	var to: Vector2i
	var piece_type: int

	func _init(p_from: Vector2i, p_to: Vector2i, p_piece_type: int) -> void:
		from = p_from
		to = p_to
		piece_type = p_piece_type

var current_dir: Direction = Direction.DOWN
var charges: int
var max_charges: int
var is_resolving: bool = false


func _init(p_max_charges: int = 3, initial_direction: Direction = Direction.DOWN) -> void:
	max_charges = maxi(p_max_charges, 0)
	charges = max_charges
	current_dir = initial_direction


func rotate_gravity(bias_steps: int = 0, free_rotation: bool = false) -> bool:
	if is_resolving:
		return false
	if charges <= 0 and not free_rotation:
		return false
	if not free_rotation:
		charges -= 1
	var steps := 1 + bias_steps
	for step_index in absi(steps):
		if steps > 0:
			current_dir = _next_direction(current_dir)
		else:
			current_dir = _previous_direction(current_dir)
	if not free_rotation:
		charges_changed.emit(charges)
	direction_changed.emit(current_dir)
	return true


func get_gravity_vector() -> Vector2i:
	return vector_for_direction(current_dir)


func set_resolving(value: bool) -> void:
	if is_resolving == value:
		return
	is_resolving = value
	resolving_changed.emit(is_resolving)


func restore_state(direction: Direction, p_charges: int) -> void:
	current_dir = direction
	charges = clampi(p_charges, 0, max_charges)
	set_resolving(false)
	direction_changed.emit(current_dir)
	charges_changed.emit(charges)


func force_direction(direction: Direction) -> void:
	if current_dir == direction:
		return
	current_dir = direction
	direction_changed.emit(current_dir)


func add_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous := charges
	charges = mini(charges + amount, max_charges)
	if charges != previous:
		charges_changed.emit(charges)
	return charges - previous


func drain_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	var previous := charges
	charges = maxi(charges - amount, 0)
	if charges != previous:
		charges_changed.emit(charges)
	return previous - charges


func apply_gravity_to_grid(grid: GridManager) -> Array[Move]:
	return compact_grid(grid, get_gravity_vector())


func get_bottom_edge_cells(grid: GridManager) -> Array[Vector2i]:
	var gravity := get_gravity_vector()
	var cells: Array[Vector2i] = []
	if gravity.x > 0:
		var edge_x := grid.width - 1
		for y in grid.height:
			cells.append(Vector2i(edge_x, y))
	elif gravity.x < 0:
		for y in grid.height:
			cells.append(Vector2i(0, y))
	elif gravity.y > 0:
		var edge_y := grid.height - 1
		for x in grid.width:
			cells.append(Vector2i(x, edge_y))
	else:
		for x in grid.width:
			cells.append(Vector2i(x, 0))
	return cells


func clear_bottom_edge(grid: GridManager) -> Array[Vector2i]:
	var cleared: Array[Vector2i] = []
	for cell in get_bottom_edge_cells(grid):
		if grid.is_empty(cell):
			continue
		grid.set_piece(cell, GridManager.EMPTY)
		cleared.append(cell)
	return cleared


static func vector_for_direction(direction: Direction) -> Vector2i:
	match direction:
		Direction.DOWN:
			return Vector2i(0, 1)
		Direction.RIGHT:
			return Vector2i(1, 0)
		Direction.UP:
			return Vector2i(0, -1)
		Direction.LEFT:
			return Vector2i(-1, 0)
	return Vector2i.ZERO


static func compact_grid(grid: GridManager, gravity: Vector2i) -> Array[Move]:
	var moves: Array[Move] = []
	if not _is_cardinal(gravity):
		push_error("Gravity must be a unit cardinal vector, got %s." % gravity)
		return moves
	if gravity.x != 0:
		for y in grid.height:
			var positions: Array[Vector2i] = []
			if gravity.x > 0:
				for x in range(grid.width - 1, -1, -1):
					positions.append(Vector2i(x, y))
			else:
				for x in grid.width:
					positions.append(Vector2i(x, y))
			_compact_line(grid, positions, moves)
	else:
		for x in grid.width:
			var positions: Array[Vector2i] = []
			if gravity.y > 0:
				for y in range(grid.height - 1, -1, -1):
					positions.append(Vector2i(x, y))
			else:
				for y in grid.height:
					positions.append(Vector2i(x, y))
			_compact_line(grid, positions, moves)
	return moves


static func _next_direction(direction: Direction) -> Direction:
	match direction:
		Direction.DOWN:
			return Direction.RIGHT
		Direction.RIGHT:
			return Direction.UP
		Direction.UP:
			return Direction.LEFT
	return Direction.DOWN


static func _previous_direction(direction: Direction) -> Direction:
	match direction:
		Direction.DOWN:
			return Direction.LEFT
		Direction.LEFT:
			return Direction.UP
		Direction.UP:
			return Direction.RIGHT
	return Direction.DOWN


static func _is_cardinal(gravity: Vector2i) -> bool:
	return absi(gravity.x) + absi(gravity.y) == 1


static func _compact_line(
	grid: GridManager,
	positions: Array[Vector2i],
	moves: Array[Move]
) -> void:
	var segment: Array[Vector2i] = []
	for position in positions:
		if grid.is_immovable(position):
			if not segment.is_empty():
				_compact_segment(grid, segment, moves)
				segment = []
		else:
			segment.append(position)
	if not segment.is_empty():
		_compact_segment(grid, segment, moves)


static func _compact_segment(
	grid: GridManager,
	positions: Array[Vector2i],
	moves: Array[Move]
) -> void:
	var write_index := 0
	for read_index in positions.size():
		var source := positions[read_index]
		var piece_type := grid.get_piece(source)
		if piece_type == GridManager.EMPTY:
			continue
		var target := positions[write_index]
		if target != source:
			grid.set_piece(target, piece_type)
			moves.append(Move.new(source, target, piece_type))
		write_index += 1
	for index in range(write_index, positions.size()):
		var empty_position := positions[index]
		if not grid.is_empty(empty_position):
			grid.set_piece(empty_position, GridManager.EMPTY)
