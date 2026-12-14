class_name BoardInput
extends Node

signal cell_clicked(cell: Vector2i)
signal swap_requested(from: Vector2i, to: Vector2i)
signal drag_started(cell: Vector2i)
signal drag_moved(world_position: Vector3)
signal drag_cancelled
signal hover_changed(cell: Vector2i)

const INVALID_CELL := Vector2i(-1, -1)
const DRAG_FLIP_DISTANCE := 0.3

var _camera: Camera3D
var _board_visual: BoardVisual
var _grid_size: Vector2i = GridManager.DEFAULT_SIZE
var _enabled := true
var _pointer_down := false
var _press_cell := INVALID_CELL
var _press_world := Vector3.ZERO
var _last_drag_world := Vector3.INF
var _hover_cell := INVALID_CELL


func configure(camera: Camera3D, grid_size: Vector2i, board_visual: BoardVisual = null) -> void:
	_camera = camera
	_board_visual = board_visual
	_grid_size = grid_size


func set_enabled(value: bool) -> void:
	_enabled = value
	if not value:
		cancel_pointer()
		_set_hover_cell(INVALID_CELL)


func cancel_pointer() -> void:
	var was_down := _pointer_down
	_pointer_down = false
	_press_cell = INVALID_CELL
	_last_drag_world = Vector3.INF
	if was_down:
		drag_cancelled.emit()


func screen_to_world(screen_position: Vector2) -> Vector3:
	if _camera == null:
		return Vector3.INF
	var origin := _camera.project_ray_origin(screen_position)
	var direction := _camera.project_ray_normal(screen_position)
	if absf(direction.y) < 0.0001:
		return Vector3.INF
	var distance := (BoardVisual.BOARD_PICK_Y - origin.y) / direction.y
	if distance < 0.0:
		return Vector3.INF
	return origin + direction * distance


func screen_to_board_position(screen_position: Vector2) -> Vector3:
	var world_hit := screen_to_world(screen_position)
	if not world_hit.is_finite():
		return Vector3.INF
	if _board_visual == null:
		return world_hit
	return _board_visual.to_local(world_hit)


func screen_to_cell(screen_position: Vector2) -> Vector2i:
	var board_position := screen_to_board_position(screen_position)
	if not board_position.is_finite():
		return INVALID_CELL
	return BoardVisual.world_to_cell(board_position, _grid_size)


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
	elif event is InputEventMouseMotion:
		if _pointer_down:
			_move_pointer(event.position)
		else:
			_update_hover(event.position)
	elif event is InputEventScreenDrag:
		if _pointer_down:
			_move_pointer(event.position)


func _begin_pointer(screen_position: Vector2) -> void:
	var cell := screen_to_cell(screen_position)
	if cell == INVALID_CELL:
		return
	var world_position := screen_to_board_position(screen_position)
	_pointer_down = true
	_press_cell = cell
	_press_world = world_position
	_last_drag_world = world_position
	_set_hover_cell(INVALID_CELL)
	drag_started.emit(cell)


func _move_pointer(screen_position: Vector2) -> void:
	var world_position := screen_to_board_position(screen_position)
	if not world_position.is_finite():
		return
	if world_position.distance_squared_to(_last_drag_world) < 0.0004:
		return
	_last_drag_world = world_position
	drag_moved.emit(world_position)


func _end_pointer(screen_position: Vector2) -> void:
	if not _pointer_down:
		return
	var press_cell := _press_cell
	var press_world := _press_world
	_pointer_down = false
	_press_cell = INVALID_CELL
	_last_drag_world = Vector3.INF
	if not _enabled:
		_set_hover_cell(INVALID_CELL)
		return
	_update_hover(screen_position)
	var release_world := screen_to_board_position(screen_position)
	var drag_delta := Vector3.ZERO
	if release_world.is_finite():
		drag_delta = release_world - press_world
	var drag_length := Vector2(drag_delta.x, drag_delta.z).length()
	if drag_length < DRAG_FLIP_DISTANCE:
		var release_cell := screen_to_cell(screen_position)
		if release_cell == press_cell:
			cell_clicked.emit(press_cell)
		elif _are_adjacent(press_cell, release_cell):
			swap_requested.emit(press_cell, release_cell)
		else:
			drag_cancelled.emit()
		return
	var target_cell := adjacent_cell_for_world_delta(press_cell, drag_delta, _grid_size)
	if target_cell == INVALID_CELL:
		drag_cancelled.emit()
		return
	swap_requested.emit(press_cell, target_cell)


func _update_hover(screen_position: Vector2) -> void:
	if not _enabled:
		_set_hover_cell(INVALID_CELL)
		return
	_set_hover_cell(screen_to_cell(screen_position))


func _set_hover_cell(cell: Vector2i) -> void:
	if cell == _hover_cell:
		return
	_hover_cell = cell
	hover_changed.emit(cell)


static func adjacent_cell_for_world_delta(
	from: Vector2i,
	world_delta: Vector3,
	grid_size: Vector2i
) -> Vector2i:
	if absf(world_delta.x) < 0.0001 and absf(world_delta.z) < 0.0001:
		return INVALID_CELL
	var grid_step: Vector2i
	if absf(world_delta.x) >= absf(world_delta.z):
		grid_step = Vector2i(-1 if world_delta.x > 0.0 else 1, 0)
	else:
		grid_step = Vector2i(0, -1 if world_delta.z > 0.0 else 1)
	var target := from + grid_step
	if target.x < 0 or target.x >= grid_size.x or target.y < 0 or target.y >= grid_size.y:
		return INVALID_CELL
	return target


func _are_adjacent(first: Vector2i, second: Vector2i) -> bool:
	return absi(first.x - second.x) + absi(first.y - second.y) == 1
