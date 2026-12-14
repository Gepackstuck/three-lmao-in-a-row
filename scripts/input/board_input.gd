class_name BoardInput
extends Node

signal cell_clicked(cell: Vector2i)
signal swap_requested(from: Vector2i, to: Vector2i)

const INVALID_CELL := Vector2i(-1, -1)

var _camera: Camera3D
var _grid_size: Vector2i = GridManager.DEFAULT_SIZE
var _enabled := true
var _pointer_down := false
var _press_cell := INVALID_CELL


func configure(camera: Camera3D, grid_size: Vector2i) -> void:
	_camera = camera
	_grid_size = grid_size


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		cancel_pointer()


func cancel_pointer() -> void:
	_pointer_down = false
	_press_cell = INVALID_CELL


func screen_to_cell(screen_position: Vector2) -> Vector2i:
	if _camera == null:
		return INVALID_CELL
	var origin := _camera.project_ray_origin(screen_position)
	var direction := _camera.project_ray_normal(screen_position)
	if absf(direction.y) < 0.0001:
		return INVALID_CELL
	var distance := (BoardVisual.BOARD_PICK_Y - origin.y) / direction.y
	if distance < 0.0:
		return INVALID_CELL
	var world_hit := origin + direction * distance
	return BoardVisual.world_to_cell(world_hit, _grid_size)


func _unhandled_input(event: InputEvent) -> void:
	if not _enabled:
		return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_begin_pointer(event.position)
		else:
			_end_pointer(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_begin_pointer(event.position)
		else:
			_end_pointer(event.position)


func _begin_pointer(screen_position: Vector2) -> void:
	var cell := screen_to_cell(screen_position)
	if cell == INVALID_CELL:
		return
	_pointer_down = true
	_press_cell = cell


func _end_pointer(screen_position: Vector2) -> void:
	if not _pointer_down:
		return
	var press_cell := _press_cell
	_pointer_down = false
	_press_cell = INVALID_CELL
	if not _enabled:
		return
	var release_cell := screen_to_cell(screen_position)
	if release_cell == INVALID_CELL:
		return
	if release_cell == press_cell:
		cell_clicked.emit(press_cell)
	elif _are_adjacent(press_cell, release_cell):
		swap_requested.emit(press_cell, release_cell)


func _are_adjacent(first: Vector2i, second: Vector2i) -> bool:
	return absi(first.x - second.x) + absi(first.y - second.y) == 1
