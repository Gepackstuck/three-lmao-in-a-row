class_name BoardVisual
extends Node3D

signal drag_target_changed(from_cell: Vector2i, target_cell: Vector2i)

const CELL_SIZE := 1.0
const PIECE_REST_Y := 0.5
const TILE_TOP_Y := 0.03
const BOARD_PICK_Y := TILE_TOP_Y
const INVALID_CELL := Vector2i(-1, -1)
const SWAP_DURATION := 0.22
const FALL_DURATION := 0.34
const SPAWN_DURATION := 0.36
const SPAWN_HEIGHT := 2.4
const ARROW_MARGIN := 0.42
const ARROW_TWEEN_DURATION := 0.28
const SELECTION_MARKER_Y := TILE_TOP_Y + 0.09
const DRAG_MAX_DISTANCE := 1.08
const DRAG_BLOCKED_DISTANCE := 0.28
const DRAG_LIFT := 0.16
const DRAG_PREVIEW_DISTANCE := 0.16
const NEIGHBOR_PREVIEW_SHIFT := 0.24
const SMART_SWAP_ARC := 0.34
const HOVER_MARKER_Y := TILE_TOP_Y + 0.06
const TABLE_ROTATION_DURATION := 0.46
const SWEEP_OFF_DISTANCE := 5.4
const SWEEP_OFF_DURATION := 0.34

const PIECE_SCENE: PackedScene = preload("res://scenes/piece.tscn")

var _grid: GridManager
var _grid_size: Vector2i = Vector2i.ZERO
var _tiles_size: Vector2i = Vector2i.ZERO
var _piece_nodes: Dictionary = {}
var _tiles_root: Node3D
var _frame_root: Node3D
var _status_root: Node3D
var _status_markers: Dictionary = {}
var _frozen_material: StandardMaterial3D
var _blocked_material: StandardMaterial3D
var _status_mesh: BoxMesh
var _selected_cell: Vector2i = INVALID_CELL
var _selection_marker: MeshInstance3D
var _selection_tween: Tween
var _drag_target_marker: MeshInstance3D
var _drag_cell: Vector2i = INVALID_CELL
var _drag_base_position := Vector3.ZERO
var _drag_target_cell: Vector2i = INVALID_CELL
var _hover_cell := INVALID_CELL
var _hover_marker: MeshInstance3D
var _hover_material: StandardMaterial3D
var _hover_tile: MeshInstance3D
var _hover_tile_material: StandardMaterial3D
var _drag_piece: PieceVisual
var _drag_neighbor: PieceVisual
var _drag_neighbor_base := Vector3.ZERO
var _table_yaw := 0.0
var _table_tween: Tween

@onready var _pieces_root: Node3D = $Pieces


func _ready() -> void:
	_create_selection_marker()
	_create_drag_target_marker()
	_create_hover_marker()
	_build_tiles(GridManager.DEFAULT_SIZE)
	_status_root = Node3D.new()
	_status_root.name = "StatusMarkers"
	add_child(_status_root)


func bind(grid: GridManager) -> void:
	reset_table_rotation()
	if _grid != null and _grid.grid_reset.is_connected(_on_grid_reset):
		_grid.grid_reset.disconnect(_on_grid_reset)
	_grid = grid
	if _grid != null:
		_grid.grid_reset.connect(_on_grid_reset)
		_set_grid_size(Vector2i(_grid.width, _grid.height))
		rebuild()


func rebuild() -> void:
	_clear_pieces()
	if _grid == null:
		return
	_set_grid_size(Vector2i(_grid.width, _grid.height))
	_selected_cell = INVALID_CELL
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			var piece_type := _grid.get_piece(cell)
			if piece_type == GridManager.EMPTY:
				continue
			_piece_nodes[cell] = _create_piece(piece_type, cell, cell_to_world(cell, _grid_size))
	refresh_status_markers()


func _process(delta: float) -> void:
	if _hover_marker == null or not _hover_marker.visible:
		return
	_hover_marker.rotate_y(delta * 1.8)
	var pulse := 1.0 + sin(float(Time.get_ticks_msec()) * 0.0065) * 0.07
	_hover_marker.scale = Vector3(pulse, 1.0, pulse)


func get_piece_count() -> int:
	return _piece_nodes.size()


func is_dragging() -> bool:
	return _drag_cell != INVALID_CELL


func get_hover_cell() -> Vector2i:
	return _hover_cell


func get_dragged_piece_type() -> int:
	if _drag_piece == null:
		return GridManager.EMPTY
	return _drag_piece.piece_type


func get_dragged_world_position() -> Vector3:
	if _drag_piece == null:
		return Vector3.ZERO
	return _drag_piece.global_position


func set_hover_cell(cell: Vector2i) -> void:
	if cell == _hover_cell:
		return
	if _piece_nodes.has(_hover_cell):
		var old_piece: PieceVisual = _piece_nodes[_hover_cell]
		old_piece.set_hover(false)
	_hover_cell = INVALID_CELL
	_set_hover_markers_visible(false)
	if cell == INVALID_CELL or _grid == null or _drag_cell != INVALID_CELL:
		return
	if not _is_valid_cell(cell) or not _piece_nodes.has(cell):
		return
	_hover_cell = cell
	var piece: PieceVisual = _piece_nodes[cell]
	piece.set_hover(true)
	var color := PieceVisual.color_for(piece.piece_type)
	var glow_color := Color(
		minf(color.r + 0.35, 1.0),
		minf(color.g + 0.35, 1.0),
		minf(color.b + 0.35, 1.0),
		0.95
	)
	if _hover_material != null:
		_hover_material.albedo_color = glow_color
	if _hover_tile_material != null:
		_hover_tile_material.albedo_color = Color(glow_color.r, glow_color.g, glow_color.b, 0.32)
	_hover_marker.position = cell_to_world(cell, _grid_size, HOVER_MARKER_Y)
	_hover_marker.scale = Vector3.ONE
	if _hover_tile != null:
		_hover_tile.position = cell_to_world(cell, _grid_size, TILE_TOP_Y + 0.015)
	_set_hover_markers_visible(true)


func _set_hover_markers_visible(value: bool) -> void:
	if _hover_marker != null:
		_hover_marker.visible = value
	if _hover_tile != null:
		_hover_tile.visible = value


func _create_hover_marker() -> void:
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.38
	ring_mesh.outer_radius = 0.54
	ring_mesh.rings = 30
	ring_mesh.ring_segments = 8
	_hover_marker = MeshInstance3D.new()
	_hover_marker.name = "HoverMarker"
	_hover_marker.mesh = ring_mesh
	_hover_material = StandardMaterial3D.new()
	_hover_material.albedo_color = Color(0.55, 0.95, 1.0, 0.95)
	_hover_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_marker.material_override = _hover_material
	_hover_marker.position = Vector3(0.0, HOVER_MARKER_Y, 0.0)
	_hover_marker.visible = false
	add_child(_hover_marker)
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(0.86, 0.02, 0.86)
	_hover_tile = MeshInstance3D.new()
	_hover_tile.name = "HoverTileGlow"
	_hover_tile.mesh = tile_mesh
	_hover_tile_material = StandardMaterial3D.new()
	_hover_tile_material.albedo_color = Color(0.55, 0.95, 1.0, 0.32)
	_hover_tile_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_tile_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hover_tile_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_hover_tile.material_override = _hover_tile_material
	_hover_tile.position = Vector3(0.0, TILE_TOP_Y + 0.015, 0.0)
	_hover_tile.visible = false
	add_child(_hover_tile)


func begin_drag(cell: Vector2i) -> void:
	if _grid == null or not _is_valid_cell(cell) or not _piece_nodes.has(cell):
		return
	if _grid.is_immovable(cell):
		return
	cancel_drag()
	set_hover_cell(INVALID_CELL)
	drag_target_changed.emit(INVALID_CELL, INVALID_CELL)
	_drag_cell = cell
	var piece: PieceVisual = _piece_nodes[cell]
	_drag_piece = piece
	_drag_base_position = cell_to_world(cell, _grid_size)
	_drag_piece.begin_drag_pose()


func update_drag(world_position: Vector3) -> void:
	if _drag_cell == INVALID_CELL or _drag_piece == null:
		return
	var raw_offset := Vector3(
		world_position.x - _drag_base_position.x,
		0.0,
		world_position.z - _drag_base_position.z
	)
	var planar := Vector2(raw_offset.x, raw_offset.z)
	var distance := planar.length()
	if distance > DRAG_MAX_DISTANCE:
		planar = planar / distance * DRAG_MAX_DISTANCE
		distance = DRAG_MAX_DISTANCE
	var offset := Vector3(planar.x, 0.0, planar.y)
	var next_target := INVALID_CELL
	if distance >= DRAG_PREVIEW_DISTANCE:
		var candidate := BoardInput.adjacent_cell_for_world_delta(_drag_cell, offset, _grid_size)
		if _can_preview_drag_target(candidate):
			next_target = candidate
		else:
			var direction := planar / maxf(distance, 0.001)
			distance = minf(distance, DRAG_BLOCKED_DISTANCE)
			planar = direction * distance
			offset = Vector3(planar.x, 0.0, planar.y)
	var strength := clampf(distance / 0.55, 0.0, 1.0)
	var lift := DRAG_LIFT + 0.1 * strength + sin(float(Time.get_ticks_msec()) * 0.008) * 0.015
	_drag_piece.update_drag_pose(_drag_base_position, offset, lift, strength)
	if next_target != _drag_target_cell:
		_set_drag_target(next_target)
	if _drag_neighbor != null:
		var direction := planar / maxf(distance, 0.001)
		var shift := Vector2(direction.x, direction.y) * (NEIGHBOR_PREVIEW_SHIFT * strength)
		_drag_neighbor.nudge_to(
			_drag_neighbor_base - Vector3(shift.x, 0.0, shift.y) + Vector3.UP * 0.025,
			Vector3(shift.y * 0.65, 0.0, -shift.x * 0.65)
		)
	if _drag_target_marker.visible:
		var pulse := 0.92 + sin(float(Time.get_ticks_msec()) * 0.012) * 0.06
		_drag_target_marker.scale = Vector3(pulse, 1.0, pulse)


func end_drag(snap_back: bool) -> void:
	if _drag_cell == INVALID_CELL:
		return
	var drag_from := _drag_cell
	var piece := _drag_piece
	var base := _drag_base_position
	if _drag_neighbor != null:
		_drag_neighbor.release_nudge(_drag_neighbor_base)
		_drag_neighbor = null
	if piece != null:
		if snap_back and piece.position.distance_to(base) <= 0.04:
			piece.cancel_drag_pose(base)
		else:
			piece.end_drag_pose(snap_back, base)
	_drag_cell = INVALID_CELL
	_drag_piece = null
	_drag_target_cell = INVALID_CELL
	_drag_target_marker.visible = false
	drag_target_changed.emit(drag_from, INVALID_CELL)


func cancel_drag() -> void:
	if _drag_cell == INVALID_CELL:
		return
	var drag_from := _drag_cell
	if _drag_neighbor != null:
		_drag_neighbor.cancel_drag_pose(_drag_neighbor_base)
		_drag_neighbor = null
	if _drag_piece != null:
		_drag_piece.cancel_drag_pose(_drag_base_position)
	_drag_piece = null
	_drag_cell = INVALID_CELL
	_drag_target_cell = INVALID_CELL
	if _drag_target_marker != null:
		_drag_target_marker.visible = false
	drag_target_changed.emit(drag_from, INVALID_CELL)


func update_piece_type(cell: Vector2i, piece_type: int) -> void:
	if _piece_nodes.has(cell):
		var piece: PieceVisual = _piece_nodes[cell]
		piece.set_piece_type(piece_type)
		return
	if piece_type != GridManager.EMPTY and _is_valid_cell(cell):
		_piece_nodes[cell] = _create_piece(piece_type, cell, cell_to_world(cell, _grid_size))


func refresh_status_markers() -> void:
	if _status_root == null:
		return
	for marker in _status_markers.values():
		var marker_node: MeshInstance3D = marker
		_status_root.remove_child(marker_node)
		marker_node.queue_free()
	_status_markers.clear()
	if _grid == null:
		return
	_ensure_status_resources()
	for cell in _grid.get_immovable_cells():
		var marker := MeshInstance3D.new()
		marker.mesh = _status_mesh
		if _grid.is_frozen(cell):
			marker.material_override = _frozen_material
		else:
			marker.material_override = _blocked_material
		marker.position = cell_to_world(cell, _grid_size, TILE_TOP_Y + 0.05)
		_status_root.add_child(marker)
		_status_markers[cell] = marker


func get_table_yaw() -> float:
	return _table_yaw


func set_table_yaw(yaw: float) -> void:
	if _table_tween != null and _table_tween.is_valid():
		_table_tween.kill()
	_table_tween = null
	_table_yaw = yaw
	rotation.y = yaw
	for node in _piece_nodes.values():
		var piece: PieceVisual = node
		piece.set_facing_yaw(-_table_yaw)


func reset_table_rotation() -> void:
	set_table_yaw(0.0)


func animate_table_rotation(steps: int, duration: float = TABLE_ROTATION_DURATION) -> Tween:
	return _animate_table_yaw(_table_yaw - float(steps) * PI * 0.5, duration)


func set_table_rotation_for_gravity(direction: GravityController.Direction) -> void:
	set_table_yaw(table_yaw_for_gravity(direction))


func animate_to_gravity(
	direction: GravityController.Direction,
	duration: float = TABLE_ROTATION_DURATION
) -> Tween:
	var base_target := table_yaw_for_gravity(direction)
	var target_yaw := base_target + roundf((_table_yaw - base_target) / TAU) * TAU
	if absf(target_yaw - _table_yaw) < 0.001:
		return null
	return _animate_table_yaw(target_yaw, duration)


static func table_yaw_for_gravity(direction: GravityController.Direction) -> float:
	return -float(int(direction)) * PI * 0.5


func _animate_table_yaw(target_yaw: float, duration: float) -> Tween:
	if _table_tween != null and _table_tween.is_valid():
		_table_tween.kill()
	_table_yaw = target_yaw
	_table_tween = create_tween()
	_table_tween.tween_property(self, "rotation:y", target_yaw, duration) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	for cell_key in _piece_nodes.keys():
		if not _piece_nodes.has(cell_key):
			continue
		var cell: Vector2i = cell_key
		var piece: PieceVisual = _piece_nodes[cell_key]
		if piece == null or not is_instance_valid(piece):
			continue
		var delay := float((cell.x + cell.y) % 4) * 0.012
		var hop_height := 0.48 + float((cell.x * 3 + cell.y * 5) % 3) * 0.04
		piece.play_jelly_spin(self, maxf(0.2, duration - delay), delay, hop_height)
	return _table_tween


func animate_sweep_off(cells: Array[Vector2i], direction: GravityController.Direction) -> void:
	set_hover_cell(INVALID_CELL)
	var doomed: Array[PieceVisual] = []
	for cell in cells:
		if not _piece_nodes.has(cell):
			continue
		var piece: PieceVisual = _piece_nodes[cell]
		_piece_nodes.erase(cell)
		doomed.append(piece)
	if doomed.is_empty():
		return
	var outward := gravity_direction_to_world(direction)
	var last_tween: Tween = null
	for index in doomed.size():
		var piece := doomed[index]
		var spin := 1.0 if index % 2 == 0 else -1.0
		var delay := float(index % 4) * 0.012
		last_tween = piece.sweep_off(outward, SWEEP_OFF_DISTANCE, SWEEP_OFF_DURATION, spin, delay)
	if last_tween != null:
		await last_tween.finished
	for piece in doomed:
		if piece.get_parent() == _pieces_root:
			_pieces_root.remove_child(piece)
		piece.queue_free()


func cell_to_world_global(cell: Vector2i, height: float = PIECE_REST_Y) -> Vector3:
	return to_global(cell_to_world(cell, _grid_size, height))


func animate_swap(first: Vector2i, second: Vector2i) -> void:
	set_hover_cell(INVALID_CELL)
	if not _piece_nodes.has(first) or not _piece_nodes.has(second):
		push_error("Cannot animate swap: missing piece at %s or %s." % [first, second])
		return
	var first_piece: PieceVisual = _piece_nodes[first]
	var second_piece: PieceVisual = _piece_nodes[second]
	_piece_nodes[first] = second_piece
	_piece_nodes[second] = first_piece
	first_piece.grid_position = second
	second_piece.grid_position = first
	var tween := first_piece.move_to(
		cell_to_world(second, _grid_size),
		SWAP_DURATION,
		1.0,
		SMART_SWAP_ARC
	)
	second_piece.move_to(cell_to_world(first, _grid_size), SWAP_DURATION, -1.0, SMART_SWAP_ARC)
	await tween.finished


func animate_clear(cells: Array[Vector2i]) -> void:
	set_hover_cell(INVALID_CELL)
	var doomed: Array[PieceVisual] = []
	for cell in cells:
		if not _piece_nodes.has(cell):
			continue
		var piece: PieceVisual = _piece_nodes[cell]
		_piece_nodes.erase(cell)
		doomed.append(piece)
	if doomed.is_empty():
		return
	var last_tween: Tween = null
	for piece in doomed:
		last_tween = piece.play_clear()
	if last_tween != null:
		await last_tween.finished
	for piece in doomed:
		if piece.get_parent() == _pieces_root:
			_pieces_root.remove_child(piece)
		piece.queue_free()


func animate_gravity(moves: Array[GravityController.Move]) -> void:
	var pending_moves: Array[GravityController.Move] = []
	var pending_pieces: Array[PieceVisual] = []
	for move in moves:
		if not _piece_nodes.has(move.from):
			push_error("Cannot animate gravity move: no piece at %s." % move.from)
			continue
		var piece: PieceVisual = _piece_nodes[move.from]
		pending_moves.append(move)
		pending_pieces.append(piece)
	if pending_moves.is_empty():
		return
	for move in pending_moves:
		_piece_nodes.erase(move.from)
	var last_tween: Tween = null
	for index in pending_moves.size():
		var move := pending_moves[index]
		var piece := pending_pieces[index]
		piece.grid_position = move.to
		_piece_nodes[move.to] = piece
		var horizontal_shift := float(move.from.x - move.to.x)
		var vertical_shift := float(move.from.y - move.to.y)
		var tilt := clampf((horizontal_shift + vertical_shift) * 0.12, -0.2, 0.2)
		last_tween = piece.fall_to(cell_to_world(move.to, _grid_size), FALL_DURATION, tilt)
	if last_tween != null:
		await last_tween.finished


func animate_spawn(cells: Array[Vector2i], grid: GridManager) -> void:
	var last_tween: Tween = null
	for cell in cells:
		if not grid.is_valid_position(cell):
			continue
		var piece_type := grid.get_piece(cell)
		if piece_type == GridManager.EMPTY:
			continue
		if _piece_nodes.has(cell):
			var old_piece: PieceVisual = _piece_nodes[cell]
			old_piece.stop_animation()
			if old_piece.get_parent() == _pieces_root:
				_pieces_root.remove_child(old_piece)
			old_piece.queue_free()
		var target := cell_to_world(cell, _grid_size)
		var piece := _create_piece(piece_type, cell, target)
		_piece_nodes[cell] = piece
		last_tween = piece.drop_to(target, SPAWN_HEIGHT, SPAWN_DURATION)
	if last_tween != null:
		await last_tween.finished


func set_selected_cell(cell: Vector2i, selected: bool) -> void:
	if _selection_tween != null and _selection_tween.is_valid():
		_selection_tween.kill()
	_selection_tween = null
	if _piece_nodes.has(_selected_cell):
		var old_piece: PieceVisual = _piece_nodes[_selected_cell]
		old_piece.set_highlight(false)
	_selected_cell = INVALID_CELL
	if not selected or not _is_valid_cell(cell):
		_selection_marker.visible = false
		return
	_selected_cell = cell
	if _piece_nodes.has(cell):
		var new_piece: PieceVisual = _piece_nodes[cell]
		new_piece.set_highlight(true)
	_selection_marker.position = cell_to_world(cell, _grid_size, SELECTION_MARKER_Y)
	_selection_marker.visible = true
	_selection_marker.scale = Vector3(0.7, 1.0, 0.7)
	_selection_tween = create_tween()
	_selection_tween.set_loops()
	_selection_tween.tween_property(_selection_marker, "scale", Vector3(1.12, 1.0, 1.12), 0.32) \
		.from(Vector3(0.74, 1.0, 0.74)) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	_selection_tween.tween_property(_selection_marker, "scale", Vector3(0.78, 1.0, 0.78), 0.32) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	_selection_tween.tween_property(_selection_marker, "rotation:y", TAU, 0.64) \
		.from(0.0) \
		.set_trans(Tween.TRANS_LINEAR)


static func cell_to_world(cell: Vector2i, grid_size: Vector2i, height: float = PIECE_REST_Y) -> Vector3:
	return Vector3(
		(float(grid_size.x - 1) * 0.5 - float(cell.x)) * CELL_SIZE,
		height,
		(float(grid_size.y - 1) * 0.5 - float(cell.y)) * CELL_SIZE
	)


static func world_to_cell(world_position: Vector3, grid_size: Vector2i) -> Vector2i:
	var x := roundi(float(grid_size.x - 1) * 0.5 - world_position.x / CELL_SIZE)
	var y := roundi(float(grid_size.y - 1) * 0.5 - world_position.z / CELL_SIZE)
	if x < 0 or x >= grid_size.x or y < 0 or y >= grid_size.y:
		return INVALID_CELL
	return Vector2i(x, y)


func _on_grid_reset() -> void:
	rebuild()


func _set_grid_size(size: Vector2i) -> void:
	if _grid_size == size:
		return
	_grid_size = size
	if _tiles_size != size:
		_build_tiles(size)
	_build_frame(size)


func _is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < _grid_size.x and cell.y >= 0 and cell.y < _grid_size.y


static func gravity_direction_to_world(direction: GravityController.Direction) -> Vector3:
	var grid_direction := GravityController.vector_for_direction(direction)
	return Vector3(-float(grid_direction.x), 0.0, -float(grid_direction.y))


func _can_preview_drag_target(cell: Vector2i) -> bool:
	if cell == INVALID_CELL or _grid == null:
		return false
	if not _is_valid_cell(cell) or not _piece_nodes.has(cell):
		return false
	if _grid.is_empty(cell) or _grid.is_immovable(cell):
		return false
	if _drag_piece != null and _grid.get_piece(cell) == _drag_piece.piece_type:
		return false
	return true


func _set_drag_target(target: Vector2i) -> void:
	if _drag_neighbor != null:
		_drag_neighbor.release_nudge(_drag_neighbor_base)
		_drag_neighbor = null
	_drag_target_cell = target
	if target == INVALID_CELL:
		_drag_target_marker.visible = false
		drag_target_changed.emit(_drag_cell, INVALID_CELL)
		return
	if _piece_nodes.has(target):
		var candidate: PieceVisual = _piece_nodes[target]
		_drag_neighbor = candidate
		_drag_neighbor_base = cell_to_world(target, _grid_size)
	_drag_target_marker.position = cell_to_world(target, _grid_size, SELECTION_MARKER_Y)
	_drag_target_marker.visible = true
	_drag_target_marker.scale = Vector3(0.92, 1.0, 0.92)
	drag_target_changed.emit(_drag_cell, target)


func _create_piece(piece_type: int, cell: Vector2i, world_position: Vector3) -> PieceVisual:
	var piece: PieceVisual = PIECE_SCENE.instantiate()
	_pieces_root.add_child(piece)
	piece.initialize(piece_type, cell, world_position, -_table_yaw)
	return piece


func _clear_pieces() -> void:
	set_hover_cell(INVALID_CELL)
	cancel_drag()
	for node in _piece_nodes.values():
		var piece: PieceVisual = node
		piece.stop_animation()
		if piece.get_parent() == _pieces_root:
			_pieces_root.remove_child(piece)
		piece.queue_free()
	_piece_nodes.clear()
	for marker in _status_markers.values():
		var marker_node: MeshInstance3D = marker
		if marker_node.get_parent() == _status_root:
			_status_root.remove_child(marker_node)
		marker_node.queue_free()
	_status_markers.clear()
	_selected_cell = INVALID_CELL
	if _selection_marker != null:
		if _selection_tween != null and _selection_tween.is_valid():
			_selection_tween.kill()
		_selection_tween = null
		_selection_marker.visible = false


func _build_tiles(size: Vector2i) -> void:
	_tiles_size = size
	if _tiles_root != null:
		remove_child(_tiles_root)
		_tiles_root.queue_free()
	_tiles_root = Node3D.new()
	_tiles_root.name = "Tiles"
	add_child(_tiles_root)
	var underlay_mesh := PlaneMesh.new()
	underlay_mesh.size = Vector2(float(size.x) * CELL_SIZE, float(size.y) * CELL_SIZE)
	var underlay_material := StandardMaterial3D.new()
	underlay_material.albedo_color = Color(0.3, 0.11, 0.58, 1.0)
	underlay_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var underlay := MeshInstance3D.new()
	underlay.name = "GlowUnderlay"
	underlay.mesh = underlay_mesh
	underlay.material_override = underlay_material
	underlay.position = Vector3(0.0, TILE_TOP_Y - 0.018, 0.0)
	_tiles_root.add_child(underlay)
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(0.9, 0.05, 0.9)
	var material_a := _make_tile_material(Color(0.055, 0.045, 0.13))
	var material_b := _make_tile_material(Color(0.088, 0.068, 0.195))
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			var tile := MeshInstance3D.new()
			tile.mesh = tile_mesh
			tile.material_override = material_a if (x + y) % 2 == 0 else material_b
			tile.position = cell_to_world(cell, size, TILE_TOP_Y - 0.025)
			_tiles_root.add_child(tile)


func _make_tile_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.68
	material.metallic = 0.0
	material.emission_enabled = true
	material.emission = Color(color.r * 0.5, color.g * 0.32, color.b * 0.85)
	material.emission_energy_multiplier = 0.3
	return material


func _ensure_status_resources() -> void:
	if _status_mesh != null:
		return
	_status_mesh = BoxMesh.new()
	_status_mesh.size = Vector3(0.92, 0.05, 0.92)
	_frozen_material = StandardMaterial3D.new()
	_frozen_material.albedo_color = Color(0.1, 0.85, 1.0, 0.5)
	_frozen_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_frozen_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blocked_material = StandardMaterial3D.new()
	_blocked_material.albedo_color = Color(1.0, 0.15, 0.3, 0.5)
	_blocked_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blocked_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


func _build_frame(size: Vector2i) -> void:
	if _frame_root != null:
		remove_child(_frame_root)
		_frame_root.queue_free()
	_frame_root = Node3D.new()
	_frame_root.name = "NeonFrame"
	add_child(_frame_root)
	var rail_material := StandardMaterial3D.new()
	rail_material.albedo_color = Color(1.0, 0.78, 0.34)
	rail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var corner_material := StandardMaterial3D.new()
	corner_material.albedo_color = Color(0.95, 0.22, 0.58)
	corner_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var half_x := float(size.x) * CELL_SIZE * 0.5 + 0.08
	var half_z := float(size.y) * CELL_SIZE * 0.5 + 0.08
	var thickness := 0.1
	var height := 0.11
	var horizontal_mesh := BoxMesh.new()
	horizontal_mesh.size = Vector3(float(size.x) * CELL_SIZE + 0.28, height, thickness)
	var vertical_mesh := BoxMesh.new()
	vertical_mesh.size = Vector3(thickness, height, float(size.y) * CELL_SIZE + 0.28)
	_add_frame_part(horizontal_mesh, Vector3(0.0, 0.1, half_z), rail_material)
	_add_frame_part(horizontal_mesh, Vector3(0.0, 0.1, -half_z), rail_material)
	_add_frame_part(vertical_mesh, Vector3(half_x, 0.1, 0.0), rail_material)
	_add_frame_part(vertical_mesh, Vector3(-half_x, 0.1, 0.0), rail_material)
	var corner_mesh := BoxMesh.new()
	corner_mesh.size = Vector3(0.24, 0.2, 0.24)
	for corner_x in [-half_x, half_x]:
		for corner_z in [-half_z, half_z]:
			_add_frame_part(corner_mesh, Vector3(corner_x, 0.11, corner_z), corner_material)


func _add_frame_part(mesh: Mesh, local_position: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = local_position
	_frame_root.add_child(part)


func _create_selection_marker() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.4
	mesh.outer_radius = 0.56
	mesh.rings = 20
	mesh.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.92, 1.0)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(0.4, 0.85, 1.0)
	material.emission_energy_multiplier = 1.6
	_selection_marker = MeshInstance3D.new()
	_selection_marker.name = "SelectionMarker"
	_selection_marker.mesh = mesh
	_selection_marker.material_override = material
	_selection_marker.visible = false
	add_child(_selection_marker)


func _create_drag_target_marker() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.38
	mesh.outer_radius = 0.5
	mesh.rings = 20
	mesh.ring_segments = 8
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.82, 0.42)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(1.0, 0.68, 0.24)
	material.emission_energy_multiplier = 1.4
	_drag_target_marker = MeshInstance3D.new()
	_drag_target_marker.name = "DragTargetMarker"
	_drag_target_marker.mesh = mesh
	_drag_target_marker.material_override = material
	_drag_target_marker.visible = false
	add_child(_drag_target_marker)
