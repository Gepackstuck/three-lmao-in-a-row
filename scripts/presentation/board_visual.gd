class_name BoardVisual
extends Node3D

const CELL_SIZE := 1.0
const PIECE_REST_Y := 0.5
const TILE_TOP_Y := 0.03
const BOARD_PICK_Y := TILE_TOP_Y
const INVALID_CELL := Vector2i(-1, -1)
const SWAP_DURATION := 0.16
const FALL_DURATION := 0.32
const SPAWN_DURATION := 0.3
const SPAWN_HEIGHT := 2.2
const ARROW_MARGIN := 0.55
const ARROW_TWEEN_DURATION := 0.28
const SELECTION_MARKER_Y := TILE_TOP_Y + 0.035

const PIECE_SCENE: PackedScene = preload("res://scenes/piece.tscn")

var _grid: GridManager
var _grid_size: Vector2i = Vector2i.ZERO
var _tiles_size: Vector2i = Vector2i.ZERO
var _piece_nodes: Dictionary = {}
var _tiles_root: Node3D

var _selection_marker: MeshInstance3D
var _selection_tween: Tween
var _gravity_arrow: Node3D
var _gravity_arrow_tween: Tween
var _gravity_direction: GravityController.Direction = GravityController.Direction.DOWN

@onready var _pieces_root: Node3D = $Pieces


func _ready() -> void:
	_create_selection_marker()
	_create_gravity_arrow()
	_build_tiles(GridManager.DEFAULT_SIZE)


func bind(grid: GridManager) -> void:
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
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			var piece_type := _grid.get_piece(cell)
			if piece_type == GridManager.EMPTY:
				continue
			_piece_nodes[cell] = _create_piece(piece_type, cell, cell_to_world(cell, _grid_size))


func get_piece_count() -> int:
	return _piece_nodes.size()


func animate_swap(first: Vector2i, second: Vector2i) -> void:
	if not _piece_nodes.has(first) or not _piece_nodes.has(second):
		push_error("Cannot animate swap: missing piece at %s or %s." % [first, second])
		return
	var first_piece: PieceVisual = _piece_nodes[first]
	var second_piece: PieceVisual = _piece_nodes[second]
	_piece_nodes[first] = second_piece
	_piece_nodes[second] = first_piece
	first_piece.grid_position = second
	second_piece.grid_position = first
	var tween := first_piece.move_to(cell_to_world(second, _grid_size), SWAP_DURATION)
	second_piece.move_to(cell_to_world(first, _grid_size), SWAP_DURATION)
	await tween.finished


func animate_clear(cells: Array[Vector2i]) -> void:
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
		last_tween = piece.move_to(cell_to_world(move.to, _grid_size), FALL_DURATION)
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
	if not selected or not _is_valid_cell(cell):
		_selection_marker.visible = false
		return
	_selection_marker.position = cell_to_world(cell, _grid_size, SELECTION_MARKER_Y)
	_selection_marker.visible = true
	_selection_marker.scale = Vector3(0.72, 1.0, 0.72)
	_selection_tween = create_tween()
	_selection_tween.tween_property(_selection_marker, "scale", Vector3.ONE, 0.14) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)


func set_gravity_direction(direction: GravityController.Direction, animated: bool) -> void:
	_gravity_direction = direction
	var world_direction := gravity_direction_to_world(direction)
	var half_extent := maxf(float(_grid_size.x), float(_grid_size.y)) * CELL_SIZE * 0.5
	var target_position := world_direction * (half_extent + ARROW_MARGIN) + Vector3.UP * (TILE_TOP_Y + 0.02)
	var target_yaw := atan2(-world_direction.x, -world_direction.z)
	if _gravity_arrow_tween != null and _gravity_arrow_tween.is_valid():
		_gravity_arrow_tween.kill()
	_gravity_arrow_tween = null
	if not animated:
		_gravity_arrow.position = target_position
		_gravity_arrow.rotation = Vector3(0.0, target_yaw, 0.0)
		return
	var current_yaw := _gravity_arrow.rotation.y
	target_yaw = current_yaw + wrapf(target_yaw - current_yaw, -PI, PI)
	_gravity_arrow_tween = create_tween()
	_gravity_arrow_tween.set_parallel(true)
	_gravity_arrow_tween.set_trans(Tween.TRANS_CUBIC)
	_gravity_arrow_tween.set_ease(Tween.EASE_OUT)
	_gravity_arrow_tween.tween_property(_gravity_arrow, "position", target_position, ARROW_TWEEN_DURATION)
	_gravity_arrow_tween.tween_property(
		_gravity_arrow,
		"rotation",
		Vector3(0.0, target_yaw, 0.0),
		ARROW_TWEEN_DURATION
	)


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
	set_gravity_direction(_gravity_direction, false)


func _is_valid_cell(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < _grid_size.x and cell.y >= 0 and cell.y < _grid_size.y


static func gravity_direction_to_world(direction: GravityController.Direction) -> Vector3:
	var grid_direction := GravityController.vector_for_direction(direction)
	return Vector3(-float(grid_direction.x), 0.0, -float(grid_direction.y))


func _create_piece(piece_type: int, cell: Vector2i, world_position: Vector3) -> PieceVisual:
	var piece: PieceVisual = PIECE_SCENE.instantiate()
	_pieces_root.add_child(piece)
	piece.initialize(piece_type, cell, world_position)
	return piece


func _clear_pieces() -> void:
	for node in _piece_nodes.values():
		var piece: PieceVisual = node
		piece.stop_animation()
		if piece.get_parent() == _pieces_root:
			_pieces_root.remove_child(piece)
		piece.queue_free()
	_piece_nodes.clear()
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
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(0.94, 0.04, 0.94)
	var material_a := _make_tile_material(Color(0.13, 0.17, 0.33))
	var material_b := _make_tile_material(Color(0.16, 0.21, 0.39))
	for y in size.y:
		for x in size.x:
			var cell := Vector2i(x, y)
			var tile := MeshInstance3D.new()
			tile.mesh = tile_mesh
			tile.material_override = material_a if (x + y) % 2 == 0 else material_b
			tile.position = cell_to_world(cell, size, TILE_TOP_Y - 0.02)
			_tiles_root.add_child(tile)


func _make_tile_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	material.metallic = 0.0
	return material


func _create_selection_marker() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.36
	mesh.outer_radius = 0.47
	mesh.rings = 24
	mesh.ring_segments = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.92, 0.62)
	material.roughness = 0.4
	material.emission_enabled = true
	material.emission = Color(1.0, 0.8, 0.32)
	material.emission_energy_multiplier = 1.5
	_selection_marker = MeshInstance3D.new()
	_selection_marker.name = "SelectionMarker"
	_selection_marker.mesh = mesh
	_selection_marker.material_override = material
	_selection_marker.visible = false
	add_child(_selection_marker)


func _create_gravity_arrow() -> void:
	_gravity_arrow = Node3D.new()
	_gravity_arrow.name = "GravityArrow"
	add_child(_gravity_arrow)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.82, 0.35)
	material.roughness = 0.45
	material.emission_enabled = true
	material.emission = Color(1.0, 0.72, 0.22)
	material.emission_energy_multiplier = 0.85
	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(0.16, 0.07, 0.58)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.16, 0.07, 0.52)
	_add_arrow_part("Shaft", shaft_mesh, Vector3(0.0, 0.0, 0.12), 0.0, material)
	_add_arrow_part("HeadLeft", head_mesh, Vector3(-0.17, 0.0, -0.24), -0.675, material)
	_add_arrow_part("HeadRight", head_mesh, Vector3(0.17, 0.0, -0.24), 0.675, material)


func _add_arrow_part(
	part_name: String,
	mesh: Mesh,
	local_position: Vector3,
	yaw: float,
	material: Material
) -> void:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.material_override = material
	part.position = local_position
	part.rotation = Vector3(0.0, yaw, 0.0)
	_gravity_arrow.add_child(part)
