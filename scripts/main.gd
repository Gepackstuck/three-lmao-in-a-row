class_name Main
extends Node3D

const GRID_SIZE := Vector2i(8, 8)
const STARTING_GRAVITY_CHARGES := 3
const MAX_BOARD_GENERATION_ATTEMPTS := 64
const INVALID_CELL := Vector2i(-1, -1)

@onready var _board_visual: BoardVisual = $Board3D
@onready var _board_input: BoardInput = $BoardInput
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _hud: Hud = $HUD

var _grid: GridManager
var _gravity: GravityController
var _logic: MatchThreeLogic
var _selected_cell := INVALID_CELL
var _is_resolving := false


func _ready() -> void:
	_logic = MatchThreeLogic.new()
	_gravity = GravityController.new(STARTING_GRAVITY_CHARGES)
	_grid = _create_playable_grid()
	_board_visual.bind(_grid)
	_board_visual.set_gravity_direction(_gravity.current_dir, false)
	_board_input.configure(_camera_rig.camera, GRID_SIZE)
	_board_input.cell_clicked.connect(_on_cell_clicked)
	_board_input.swap_requested.connect(_on_swap_requested)
	_hud.rotate_gravity_requested.connect(_on_rotate_gravity_requested)
	_refresh_controls()


func get_grid() -> GridManager:
	return _grid


func get_gravity() -> GravityController:
	return _gravity


func is_resolving_animation() -> bool:
	return _is_resolving


func _on_cell_clicked(cell: Vector2i) -> void:
	if _is_resolving or _grid.is_empty(cell):
		return
	if _selected_cell == INVALID_CELL:
		_select_cell(cell)
	elif _selected_cell == cell:
		_clear_selection()
	elif _are_adjacent(_selected_cell, cell):
		var from := _selected_cell
		_clear_selection()
		_attempt_swap(from, cell)
	else:
		_select_cell(cell)


func _on_swap_requested(from: Vector2i, to: Vector2i) -> void:
	if _is_resolving:
		return
	_clear_selection()
	_attempt_swap(from, to)


func _on_rotate_gravity_requested() -> void:
	if _is_resolving:
		return
	if not _gravity.rotate_gravity():
		return
	_set_resolving(true)
	_camera_rig.play_gravity_tilt(_gravity.current_dir)
	_board_visual.set_gravity_direction(_gravity.current_dir, true)
	var moves := _gravity.apply_gravity_to_grid(_grid)
	await _board_visual.animate_gravity(moves)
	await _resolve_board_cascades()
	_ensure_playable_board()
	_set_resolving(false)


func _attempt_swap(from: Vector2i, to: Vector2i) -> void:
	if not _grid.is_valid_position(from) or not _grid.is_valid_position(to):
		return
	if _grid.is_empty(from) or _grid.is_empty(to) or not _are_adjacent(from, to):
		return
	_set_resolving(true)
	_grid.swap(from, to)
	await _board_visual.animate_swap(from, to)
	if MatchThreeLogic.find_matches(_grid).is_empty():
		_grid.swap(from, to)
		await _board_visual.animate_swap(from, to)
	else:
		await _resolve_board_cascades()
		_ensure_playable_board()
	_set_resolving(false)


func _resolve_board_cascades() -> void:
	var gravity_vector := _gravity.get_gravity_vector()
	var step_count := 0
	while step_count < MatchThreeLogic.DEFAULT_MAX_CASCADE_STEPS:
		var step := _logic.resolve_step(_grid, gravity_vector)
		if step == null:
			return
		step_count += 1
		if step_count >= 2:
			_camera_rig.shake(0.05, 0.16)
		await _board_visual.animate_clear(step.cleared_cells)
		await _board_visual.animate_gravity(step.gravity_moves)
		await _board_visual.animate_spawn(step.spawned_cells, _grid)
	push_error(
		"Cascade resolution did not stabilize within %d steps."
		% MatchThreeLogic.DEFAULT_MAX_CASCADE_STEPS
	)


func _create_playable_grid() -> GridManager:
	for attempt in MAX_BOARD_GENERATION_ATTEMPTS:
		var candidate := GridManager.new(GRID_SIZE)
		_logic.refill(candidate)
		_logic.resolve_cascades(candidate, Vector2i(0, 1))
		if not PuzzleStateValidator.is_soft_locked(candidate):
			return candidate
	push_error("Failed to generate a playable board with available moves.")
	var fallback := GridManager.new(GRID_SIZE)
	_logic.refill(fallback)
	_logic.resolve_cascades(fallback, Vector2i(0, 1))
	return fallback


func _ensure_playable_board() -> void:
	if not PuzzleStateValidator.is_soft_locked(_grid):
		return
	var replacement := _create_playable_grid()
	_grid.from_rows(replacement.to_rows())
	_hud.show_message("Ходов нет — поле перемешано")


func _set_resolving(value: bool) -> void:
	_is_resolving = value
	_gravity.set_resolving(value)
	_board_input.set_enabled(not value)
	if value:
		_clear_selection()
	_refresh_controls()


func _refresh_controls() -> void:
	_hud.update_gravity(
		_gravity.current_dir,
		_gravity.charges,
		_gravity.max_charges,
		_is_resolving
	)


func _select_cell(cell: Vector2i) -> void:
	_selected_cell = cell
	_board_visual.set_selected_cell(cell, true)


func _clear_selection() -> void:
	_selected_cell = INVALID_CELL
	_board_visual.set_selected_cell(INVALID_CELL, false)


func _are_adjacent(first: Vector2i, second: Vector2i) -> bool:
	return absi(first.x - second.x) + absi(first.y - second.y) == 1
