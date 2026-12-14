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
@onready var _screen_fx: ScreenFx = $ScreenFx
@onready var _fx: FxDirector = $FxDirector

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
	_fx.bind(_camera_rig.camera)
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
	_play_lever_fx()
	var edge_cells := _gravity.get_bottom_edge_cells(_grid)
	var edge_colors: Array[int] = []
	for cell in edge_cells:
		edge_colors.append(_grid.get_piece(cell))
	var swept_cells := _gravity.clear_bottom_edge(_grid)
	_play_sweep_fx(swept_cells, edge_colors)
	await _board_visual.animate_clear(swept_cells)
	var moves := _gravity.apply_gravity_to_grid(_grid)
	await _board_visual.animate_gravity(moves)
	var spawned_cells := _logic.refill(_grid)
	await _board_visual.animate_spawn(spawned_cells, _grid)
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
		_play_miss_fx(from, to)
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
		_play_cascade_fx(step, step_count)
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
	_hud.show_message("Ходов нет - поле перемешано")
	_fx.show_banner("ПЕРЕМЕШАЛИ!", Color(0.35, 1.0, 0.45, 1.0))
	_screen_fx.pulse_warp(0.55, 0.45)
	_camera_rig.shake(0.18, 0.22)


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


func _play_lever_fx() -> void:
	var yellow := Color(1.0, 0.93, 0.16, 1.0)
	var pink := Color(1.0, 0.16, 0.9, 1.0)
	_fx.show_banner("РЫЧАГ!", yellow)
	_fx.float_text_at_world(Vector3(-1.8, 0.9, 2.4), "КРУТИ!", pink, 24, 0.75, 60.0)
	_fx.float_text_at_world(Vector3(1.8, 0.9, 2.4), "ДАВАЙ!", yellow, 24, 0.75, 60.0)
	_fx.spawn_ring(Vector3(0.0, 0.6, 0.0), yellow, 2.6, 0.46)
	_fx.spawn_burst(Vector3(0.0, 0.7, 0.0), yellow, 1.4)
	_fx.spawn_burst(Vector3(0.0, 0.7, 0.0), pink, 1.2)
	_screen_fx.pulse_flash(yellow, 0.24, 0.32)
	_screen_fx.pulse_aberration(0.007, 0.36)
	_screen_fx.pulse_warp(0.75, 0.5)
	_camera_rig.shake(0.2, 0.24)


func _play_sweep_fx(cells: Array[Vector2i], piece_types: Array[int]) -> void:
	if cells.is_empty():
		return
	var center := Vector3.ZERO
	for index in cells.size():
		var world_position := BoardVisual.cell_to_world(cells[index], GRID_SIZE)
		center += world_position
		if piece_types[index] == GridManager.EMPTY:
			continue
		var color := PieceVisual.color_for(piece_types[index])
		_fx.spawn_burst(world_position + Vector3.UP * 0.2, color, 0.9)
		_fx.spawn_burst(world_position + Vector3.UP * 0.2, Color(1.0, 0.92, 0.25, 1.0), 0.3)
	center /= float(cells.size())
	var pink := Color(1.0, 0.25, 0.9, 1.0)
	_fx.float_text_at_world(Vector3(center.x, 1.0, center.z), "СДУЛО!", pink, 32, 0.78, 60.0)
	_fx.spawn_ring(Vector3(center.x, 0.5, center.z), pink, 1.5, 0.34)
	_camera_rig.shake(0.2, 0.24)
	_screen_fx.pulse_flash(pink, 0.18, 0.24)
	_screen_fx.pulse_aberration(0.006, 0.3)


func _play_miss_fx(from: Vector2i, to: Vector2i) -> void:
	var from_world := BoardVisual.cell_to_world(from, GRID_SIZE)
	var to_world := BoardVisual.cell_to_world(to, GRID_SIZE)
	var midpoint := (from_world + to_world) * 0.5
	midpoint.y = 0.95
	_fx.float_text_at_world(midpoint, "МИМО!", Color(1.0, 0.94, 0.9, 1.0), 24, 0.62, 38.0)
	_camera_rig.shake(0.07, 0.12)


func _play_cascade_fx(step: MatchThreeLogic.CascadeStep, step_count: int) -> void:
	var total_cells := step.cleared_cells.size()
	var rare_cleared := false
	for match_group in step.matches:
		var color := PieceVisual.color_for(match_group.piece_type)
		var center := Vector3.ZERO
		for cell in match_group.cells:
			center += BoardVisual.cell_to_world(cell, GRID_SIZE)
		center /= float(match_group.cells.size())
		center.y += 0.85
		var text := _match_popup_text(match_group)
		var font_size := 32
		if match_group.tier != MatchThreeLogic.Tier.BASE:
			font_size = 40
		_fx.float_text_at_world(center, text, color, font_size, 0.82, 84.0)
		var ring_scale := 1.0
		if match_group.tier == MatchThreeLogic.Tier.ENHANCED:
			ring_scale = 1.3
		elif match_group.tier == MatchThreeLogic.Tier.RARE:
			ring_scale = 1.65
			rare_cleared = true
		_fx.spawn_ring(center, color, ring_scale, 0.34)
		for cell in match_group.cells:
			var burst_center := BoardVisual.cell_to_world(cell, GRID_SIZE)
			burst_center.y += 0.2
			_fx.spawn_burst(burst_center, color, 0.82)
			_fx.spawn_burst(burst_center, Color(1.0, 0.92, 0.25, 1.0), 0.34)
	_camera_rig.shake(0.14 + 0.07 * float(step_count) + 0.012 * float(total_cells), 0.22 + 0.04 * float(step_count))
	_camera_rig.play_zoom_punch(0.16 + 0.06 * float(step_count), 0.25)
	_screen_fx.pulse_aberration(0.004 + 0.0025 * float(step_count), 0.28)
	_screen_fx.pulse_flash(Color(1.0, 0.92, 0.3, 1.0), 0.08 + 0.035 * float(step_count), 0.2)
	if rare_cleared:
		_screen_fx.pulse_flash(Color(1.0, 0.25, 0.9, 1.0), 0.22, 0.28)
		_screen_fx.pulse_warp(0.55, 0.42)
	if step_count >= 2:
		_fx.show_banner("КАСКАД x%d" % step_count, Color(1.0, 0.3, 0.95, 1.0))
		_screen_fx.pulse_flash(Color(1.0, 0.25, 0.9, 1.0), 0.2, 0.26)
		_screen_fx.pulse_warp(0.6, 0.4)


func _match_popup_text(match_group: MatchThreeLogic.MatchGroup) -> String:
	match match_group.tier:
		MatchThreeLogic.Tier.ENHANCED:
			return "ЖИРНО!"
		MatchThreeLogic.Tier.RARE:
			return "ЛЕГЕНДА!"
	return "ЧПОК!"
