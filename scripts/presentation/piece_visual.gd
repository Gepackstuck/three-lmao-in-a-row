class_name PieceVisual
extends Node3D

const CLEAR_DURATION := 0.28
const PIECE_SHADER: Shader = preload("res://assets/shaders/ink_toon_piece.gdshader")
const OUTLINE_SHADER: Shader = preload("res://assets/shaders/ink_outline.gdshader")

const COLORS := {
	GridManager.PieceType.RED: Color(1.0, 0.16, 0.26),
	GridManager.PieceType.BLUE: Color(0.1, 0.52, 1.0),
	GridManager.PieceType.GREEN: Color(0.16, 0.92, 0.38),
	GridManager.PieceType.YELLOW: Color(1.0, 0.8, 0.14),
	GridManager.PieceType.PURPLE: Color(0.62, 0.26, 1.0),
	GridManager.PieceType.ORANGE: Color(1.0, 0.42, 0.08),
}

const SHADES := {
	GridManager.PieceType.RED: Color(0.36, 0.02, 0.16),
	GridManager.PieceType.BLUE: Color(0.025, 0.07, 0.36),
	GridManager.PieceType.GREEN: Color(0.015, 0.24, 0.14),
	GridManager.PieceType.YELLOW: Color(0.46, 0.14, 0.02),
	GridManager.PieceType.PURPLE: Color(0.16, 0.025, 0.36),
	GridManager.PieceType.ORANGE: Color(0.4, 0.07, 0.02),
}

const RIMS := {
	GridManager.PieceType.RED: Color(1.0, 0.68, 0.32),
	GridManager.PieceType.BLUE: Color(0.42, 0.88, 1.0),
	GridManager.PieceType.GREEN: Color(0.82, 1.0, 0.48),
	GridManager.PieceType.YELLOW: Color(1.0, 0.94, 0.62),
	GridManager.PieceType.PURPLE: Color(1.0, 0.44, 0.94),
	GridManager.PieceType.ORANGE: Color(1.0, 0.8, 0.4),
}

const EYE_DEPTHS := {
	GridManager.PieceType.RED: -0.34,
	GridManager.PieceType.BLUE: -0.38,
	GridManager.PieceType.GREEN: -0.35,
	GridManager.PieceType.YELLOW: -0.33,
	GridManager.PieceType.PURPLE: -0.34,
	GridManager.PieceType.ORANGE: -0.4,
}

static var _mesh_cache: Dictionary = {}
static var _material_cache: Dictionary = {}
static var _outline_material: ShaderMaterial
static var _eye_white_mesh: SphereMesh
static var _eye_pupil_mesh: SphereMesh
static var _eye_glint_mesh: SphereMesh
static var _eye_white_material: StandardMaterial3D
static var _eye_pupil_material: StandardMaterial3D
static var _shadow_mesh: CylinderMesh
static var _shadow_material: StandardMaterial3D

var grid_position: Vector2i = Vector2i.ZERO
var piece_type: int = GridManager.EMPTY

var _tween: Tween
var _face: Node3D

@onready var _mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var _outline_instance: MeshInstance3D = $Outline


func _ready() -> void:
	_build_shadow()
	_build_face()


func initialize(p_piece_type: int, p_grid_position: Vector2i, world_position: Vector3) -> void:
	piece_type = p_piece_type
	grid_position = p_grid_position
	position = world_position
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	if not COLORS.has(piece_type):
		push_error("Unsupported piece type for visual: %d" % piece_type)
		_mesh_instance.mesh = null
		_outline_instance.mesh = null
		if _face != null:
			_face.visible = false
		visible = false
		return
	visible = true
	if _face != null:
		_face.visible = true
		_face.position = Vector3(0.0, 0.0, EYE_DEPTHS[piece_type])
	var mesh := _mesh_for(piece_type)
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = _material_for(piece_type)
	_mesh_instance.rotation = Vector3(0.0, _mesh_yaw(piece_type), 0.0)
	_outline_instance.mesh = mesh
	_outline_instance.material_override = _outline_material_for()
	_outline_instance.rotation = _mesh_instance.rotation
	_set_flash(0.0)
	_set_glow(0.0)


func set_piece_type(new_type: int) -> void:
	if not COLORS.has(new_type) or new_type == piece_type:
		return
	piece_type = new_type
	visible = true
	if _face != null:
		_face.visible = true
		_face.position = Vector3(0.0, 0.0, EYE_DEPTHS[new_type])
	var mesh := _mesh_for(piece_type)
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = _material_for(piece_type)
	_mesh_instance.rotation = Vector3(0.0, _mesh_yaw(piece_type), 0.0)
	_outline_instance.mesh = mesh
	_outline_instance.material_override = _outline_material_for()
	_outline_instance.rotation = _mesh_instance.rotation
	_set_flash(0.0)
	_set_glow(0.0)


func set_highlight(selected: bool) -> void:
	if _mesh_instance == null:
		return
	_set_glow(0.9 if selected else 0.0)


func move_to(target: Vector3, duration: float, spin_turns: float = 0.0) -> Tween:
	_kill_tween()
	_set_flash(0.0)
	_tween = create_tween()
	_tween.set_parallel(true)
	if absf(spin_turns) > 0.001:
		_tween.tween_property(self, "position", target, duration) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "rotation", Vector3(0.0, spin_turns * TAU, 0.0), duration) \
			.set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "scale", Vector3.ONE, duration * 0.8) \
			.from(Vector3(1.18, 0.82, 1.18)) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
		_tween.chain().tween_callback(_reset_transform)
	else:
		_tween.tween_property(self, "position", target, duration) \
			.set_trans(Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "scale", Vector3.ONE, duration * 0.7) \
			.from(Vector3(0.86, 1.24, 0.86)) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	return _tween


func drop_to(target: Vector3, spawn_height: float, duration: float) -> Tween:
	_kill_tween()
	_set_flash(0.0)
	position = target + Vector3.UP * spawn_height
	scale = Vector3(0.55, 1.35, 0.55)
	rotation = Vector3(0.0, PI * 0.55, 0.22)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "position", target, duration) \
		.set_trans(Tween.TRANS_BOUNCE) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector3.ONE, duration * 0.85) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "rotation", Vector3.ZERO, duration * 0.8) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	return _tween


func play_clear() -> Tween:
	_kill_tween()
	_set_flash(0.85)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector3(1.6, 1.6, 1.6), CLEAR_DURATION * 0.38) \
		.from(Vector3.ONE) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "rotation", Vector3(0.0, PI * 1.25, 0.35), CLEAR_DURATION * 0.38) \
		.from(Vector3.ZERO) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.chain().tween_property(self, "scale", Vector3(0.02, 0.02, 0.02), CLEAR_DURATION * 0.62) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "position:y", position.y + 0.32, CLEAR_DURATION * 0.62) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_set_flash, 0.85, 0.0, CLEAR_DURATION)
	return _tween


func stop_animation() -> void:
	_kill_tween()


static func color_for(type_value: int) -> Color:
	if COLORS.has(type_value):
		return COLORS[type_value]
	return Color.WHITE


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _reset_transform() -> void:
	rotation = Vector3.ZERO
	scale = Vector3.ONE


func _set_flash(value: float) -> void:
	if _mesh_instance != null:
		_mesh_instance.set_instance_shader_parameter(&"flash", value)


func _set_glow(value: float) -> void:
	if _mesh_instance != null:
		_mesh_instance.set_instance_shader_parameter(&"glow", value)


func _build_face() -> void:
	_face = Node3D.new()
	_face.name = "Face"
	add_child(_face)
	_face.add_child(_make_eye(Vector3(-0.145, 0.1, 0.0), 1.06))
	_face.add_child(_make_eye(Vector3(0.145, 0.055, -0.02), 0.84))


func _build_shadow() -> void:
	_ensure_eye_resources()
	var shadow := MeshInstance3D.new()
	shadow.name = "BlobShadow"
	shadow.mesh = _shadow_mesh
	shadow.material_override = _shadow_material
	shadow.position = Vector3(0.0, -0.43, 0.0)
	add_child(shadow)


func _make_eye(local_position: Vector3, eye_scale: float) -> Node3D:
	_ensure_eye_resources()
	var eye := Node3D.new()
	eye.position = local_position
	eye.scale = Vector3.ONE * eye_scale
	var white := MeshInstance3D.new()
	white.mesh = _eye_white_mesh
	white.material_override = _eye_white_material
	white.scale = Vector3(1.0, 1.06, 0.7)
	eye.add_child(white)
	var pupil := MeshInstance3D.new()
	pupil.mesh = _eye_pupil_mesh
	pupil.material_override = _eye_pupil_material
	pupil.position = Vector3(0.016, -0.012, -0.076)
	eye.add_child(pupil)
	var glint := MeshInstance3D.new()
	glint.mesh = _eye_glint_mesh
	glint.material_override = _eye_white_material
	glint.position = Vector3(0.036, 0.008, -0.108)
	eye.add_child(glint)
	return eye


static func _ensure_eye_resources() -> void:
	if _eye_white_mesh != null:
		return
	_eye_white_mesh = SphereMesh.new()
	_eye_white_mesh.radius = 0.092
	_eye_white_mesh.height = 0.184
	_eye_white_mesh.radial_segments = 10
	_eye_white_mesh.rings = 5
	_eye_pupil_mesh = SphereMesh.new()
	_eye_pupil_mesh.radius = 0.046
	_eye_pupil_mesh.height = 0.092
	_eye_pupil_mesh.radial_segments = 10
	_eye_pupil_mesh.rings = 5
	_eye_glint_mesh = SphereMesh.new()
	_eye_glint_mesh.radius = 0.015
	_eye_glint_mesh.height = 0.03
	_eye_glint_mesh.radial_segments = 6
	_eye_glint_mesh.rings = 3
	_eye_white_material = StandardMaterial3D.new()
	_eye_white_material.albedo_color = Color(1.0, 0.96, 0.88)
	_eye_white_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_eye_pupil_material = StandardMaterial3D.new()
	_eye_pupil_material.albedo_color = Color(0.015, 0.01, 0.03)
	_eye_pupil_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mesh = CylinderMesh.new()
	_shadow_mesh.top_radius = 0.31
	_shadow_mesh.bottom_radius = 0.31
	_shadow_mesh.height = 0.012
	_shadow_mesh.radial_segments = 18
	_shadow_mesh.rings = 1
	_shadow_material = StandardMaterial3D.new()
	_shadow_material.albedo_color = Color(0.0, 0.0, 0.025, 0.36)
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


static func _outline_material_for() -> ShaderMaterial:
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = OUTLINE_SHADER
		_outline_material.set_shader_parameter(&"width", 0.052)
		_outline_material.set_shader_parameter(&"ink_color", Color(0.02, 0.01, 0.035))
	return _outline_material


static func _mesh_for(type_value: int) -> Mesh:
	if _mesh_cache.has(type_value):
		return _mesh_cache[type_value]
	var mesh: PrimitiveMesh
	match type_value:
		GridManager.PieceType.RED:
			var sphere := SphereMesh.new()
			sphere.radius = 0.37
			sphere.height = 0.74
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
			pyramid.height = 0.8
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


static func _material_for(type_value: int) -> ShaderMaterial:
	if _material_cache.has(type_value):
		return _material_cache[type_value]
	var material := ShaderMaterial.new()
	material.shader = PIECE_SHADER
	material.set_shader_parameter(&"base_color", COLORS[type_value])
	material.set_shader_parameter(&"shade_color", SHADES[type_value])
	material.set_shader_parameter(&"rim_color", RIMS[type_value])
	material.set_shader_parameter(&"ink_color", Color(0.025, 0.012, 0.045))
	material.set_shader_parameter(&"light_dir", Vector3(-0.35, 0.78, 0.52))
	_material_cache[type_value] = material
	return material
