class_name PieceVisual
extends Node3D

const CLEAR_DURATION := 0.22

const COLORS := {
	GridManager.PieceType.RED: Color(1.0, 0.35, 0.36),
	GridManager.PieceType.BLUE: Color(0.27, 0.62, 1.0),
	GridManager.PieceType.GREEN: Color(0.33, 0.85, 0.52),
	GridManager.PieceType.YELLOW: Color(1.0, 0.83, 0.3),
	GridManager.PieceType.PURPLE: Color(0.7, 0.48, 1.0),
	GridManager.PieceType.ORANGE: Color(1.0, 0.58, 0.24),
}

static var _mesh_cache: Dictionary = {}
static var _material_cache: Dictionary = {}

var grid_position: Vector2i = Vector2i.ZERO
var piece_type: int = GridManager.EMPTY

var _tween: Tween

@onready var _mesh_instance: MeshInstance3D = $MeshInstance3D


func initialize(p_piece_type: int, p_grid_position: Vector2i, world_position: Vector3) -> void:
	piece_type = p_piece_type
	grid_position = p_grid_position
	position = world_position
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	if not COLORS.has(piece_type):
		push_error("Unsupported piece type for visual: %d" % piece_type)
		_mesh_instance.mesh = null
		visible = false
		return
	_mesh_instance.mesh = _mesh_for(piece_type)
	_mesh_instance.material_override = _material_for(piece_type)
	_mesh_instance.rotation = Vector3(0.0, _mesh_yaw(piece_type), 0.0)


func move_to(target: Vector3, duration: float) -> Tween:
	_kill_tween()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", target, duration)
	return _tween


func drop_to(target: Vector3, spawn_height: float, duration: float) -> Tween:
	_kill_tween()
	position = target + Vector3.UP * spawn_height
	scale = Vector3(0.72, 1.18, 0.72)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "position", target, duration) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector3.ONE, duration) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	return _tween


func play_clear() -> Tween:
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(self, "scale", Vector3(1.22, 1.22, 1.22), CLEAR_DURATION * 0.35) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector3.ZERO, CLEAR_DURATION * 0.65) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_IN)
	return _tween


func stop_animation() -> void:
	_kill_tween()


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


static func _mesh_for(type_value: int) -> Mesh:
	if _mesh_cache.has(type_value):
		return _mesh_cache[type_value]
	var mesh: PrimitiveMesh
	match type_value:
		GridManager.PieceType.RED:
			var sphere := SphereMesh.new()
			sphere.radius = 0.36
			sphere.height = 0.72
			sphere.radial_segments = 10
			sphere.rings = 5
			mesh = sphere
		GridManager.PieceType.BLUE:
			var box := BoxMesh.new()
			box.size = Vector3(0.64, 0.64, 0.64)
			mesh = box
		GridManager.PieceType.GREEN:
			var pyramid := CylinderMesh.new()
			pyramid.top_radius = 0.0
			pyramid.bottom_radius = 0.46
			pyramid.height = 0.78
			pyramid.radial_segments = 4
			pyramid.rings = 1
			mesh = pyramid
		GridManager.PieceType.YELLOW:
			var hex_prism := CylinderMesh.new()
			hex_prism.top_radius = 0.34
			hex_prism.bottom_radius = 0.34
			hex_prism.height = 0.68
			hex_prism.radial_segments = 6
			hex_prism.rings = 1
			mesh = hex_prism
		GridManager.PieceType.PURPLE:
			var crystal := SphereMesh.new()
			crystal.radius = 0.34
			crystal.height = 0.94
			crystal.radial_segments = 4
			crystal.rings = 2
			mesh = crystal
		GridManager.PieceType.ORANGE:
			var torus := TorusMesh.new()
			torus.inner_radius = 0.17
			torus.outer_radius = 0.4
			torus.rings = 12
			torus.ring_segments = 6
			mesh = torus
		_:
			return null
	_mesh_cache[type_value] = mesh
	return mesh


static func _mesh_yaw(type_value: int) -> float:
	match type_value:
		GridManager.PieceType.BLUE:
			return PI * 0.25
		GridManager.PieceType.GREEN:
			return PI * 0.25
		GridManager.PieceType.YELLOW:
			return PI / 6.0
	return 0.0


static func _material_for(type_value: int) -> StandardMaterial3D:
	if _material_cache.has(type_value):
		return _material_cache[type_value]
	var color: Color = COLORS[type_value]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.52
	material.metallic = 0.0
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.22
	material.rim_enabled = true
	material.rim = 0.35
	material.rim_tint = 0.4
	_material_cache[type_value] = material
	return material
