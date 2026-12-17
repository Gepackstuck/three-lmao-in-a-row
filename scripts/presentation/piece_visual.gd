class_name PieceVisual
extends Node3D

const CLEAR_DURATION := 0.28
const PIECE_SHADER: Shader = preload("res://assets/shaders/ink_toon_piece.gdshader")
const OUTLINE_SHADER: Shader = preload("res://assets/shaders/ink_outline.gdshader")
const SurfaceTextures := preload("res://scripts/presentation/surface_textures.gd")
const PieceMeshes := preload("res://scripts/presentation/piece_meshes.gd")

const COLORS := {
	GridManager.PieceType.RED: Color("db3450"),
	GridManager.PieceType.BLUE: Color("309bdc"),
	GridManager.PieceType.GREEN: Color("26bf89"),
	GridManager.PieceType.YELLOW: Color("efc454"),
	GridManager.PieceType.PURPLE: Color("ac68de"),
	GridManager.PieceType.ORANGE: Color("ef9140"),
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
	GridManager.PieceType.RED: -0.3,
	GridManager.PieceType.BLUE: -0.34,
	GridManager.PieceType.GREEN: -0.27,
	GridManager.PieceType.YELLOW: -0.29,
	GridManager.PieceType.PURPLE: -0.28,
	GridManager.PieceType.ORANGE: -0.34,
}

const FACE_HEIGHTS := {
	GridManager.PieceType.RED: 0.07,
	GridManager.PieceType.BLUE: 0.06,
	GridManager.PieceType.GREEN: 0.0,
	GridManager.PieceType.YELLOW: 0.05,
	GridManager.PieceType.PURPLE: 0.07,
	GridManager.PieceType.ORANGE: 0.06,
}

const FACE_TILT_DEGREES := 18.0

static var _palette_colors: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _material_cache: Dictionary = {}
static var _frozen_material_cache: Dictionary = {}
static var _outline_material: ShaderMaterial
static var _match_outline_material: ShaderMaterial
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
var _highlight_tween: Tween
var _hover_tween: Tween
var _details: Node3D
var _face: Node3D
var _face_base_position := Vector3.ZERO
var _shadow: MeshInstance3D
var _eyes: Array[Node3D] = []
var _eye_scales: Array[Vector3] = []
var _drag_active := false
var _hovered := false
var _highlighted := false
var _match_preview_active := false
var _facing_yaw := 0.0
var _elapsed := 0.0
var _blink_timer := 2.0
var _bob_phase := 0.0

var _match_outline: MeshInstance3D
var _special_ring: MeshInstance3D
var _special_kind: StringName = &""
var _frozen := false
var _frost_seed := 0.0

@onready var _mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var _outline_instance: MeshInstance3D = $Outline


func _ready() -> void:
	_build_shadow()
	_build_face()
	_details = Node3D.new()
	_details.name = "CraftedDetails"
	add_child(_details)
	_build_match_outline()


static func special_color_for(kind: StringName) -> Color:
	match kind:
		&"gold":
			return Color(1.0, 0.8, 0.16, 1.0)
		&"bomb":
			return Color(1.0, 0.32, 0.18, 1.0)
		&"rainbow":
			return Color(0.78, 0.48, 1.0, 1.0)
		&"glass":
			return Color(0.42, 0.92, 1.0, 1.0)
	return Color(1.0, 1.0, 1.0, 1.0)


func set_special_kind(kind: StringName) -> void:
	_special_kind = kind
	if kind == &"":
		if _special_ring != null:
			_special_ring.visible = false
		return
	if _special_ring == null:
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.42
		ring_mesh.outer_radius = 0.46
		ring_mesh.rings = 28
		ring_mesh.ring_segments = 8
		_special_ring = MeshInstance3D.new()
		_special_ring.name = "SpecialCellRing"
		_special_ring.mesh = ring_mesh
		_special_ring.position = Vector3(0.0, -0.43, 0.0)
		add_child(_special_ring)
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = special_color_for(kind)
	ring_material.emission_enabled = true
	ring_material.emission = special_color_for(kind)
	ring_material.emission_energy_multiplier = 0.55
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_special_ring.material_override = ring_material
	_special_ring.visible = visible


func _process(delta: float) -> void:
	if _special_ring != null and _special_ring.visible:
		_special_ring.rotate_y(delta * 1.7)
		var special_pulse := 1.0 + sin(_elapsed * 4.0 + _bob_phase) * 0.06
		_special_ring.scale = Vector3(special_pulse, 1.0, special_pulse)
	if _face == null or not visible:
		return
	_elapsed += delta
	var bob_amplitude := 0.034 if _hovered else 0.012
	var bob_speed := 4.8 if _hovered else 2.2
	var bob := sin(_elapsed * bob_speed + _bob_phase) * bob_amplitude
	_face.position = _face_base_position + Vector3(0.0, bob, 0.0)
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(2.2, 5.2)
		_play_blink()


func initialize(
	p_piece_type: int,
	p_grid_position: Vector2i,
	world_position: Vector3,
	facing_yaw: float = 0.0
) -> void:
	piece_type = p_piece_type
	grid_position = p_grid_position
	position = world_position
	_facing_yaw = facing_yaw
	rotation = Vector3(0.0, _facing_yaw, 0.0)
	scale = Vector3.ONE
	_elapsed = 0.0
	# Local visual seed: does not consume any gameplay RNG and travels with the piece.
	_frost_seed = float(posmod(p_grid_position.x * 73 + p_grid_position.y * 151, 997)) + 1.0
	_mesh_instance.set_instance_shader_parameter(&"frost_seed", _frost_seed)
	_bob_phase = float(p_grid_position.x * 1.7 + p_grid_position.y * 2.3)
	_blink_timer = 1.2 + fmod(float(p_grid_position.x * 7 + p_grid_position.y * 13), 2.8)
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
		_face_base_position = Vector3(0.0, FACE_HEIGHTS[piece_type], EYE_DEPTHS[piece_type])
		_face.position = _face_base_position
		_face.rotation = Vector3(deg_to_rad(FACE_TILT_DEGREES), 0.0, 0.0)
		_face.scale = Vector3.ONE
	var mesh := _mesh_for(piece_type)
	UiStyle.clear_children(_details)
	PieceMeshes.add_details(_details, piece_type)
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = _active_material_for(piece_type)
	_mesh_instance.rotation = Vector3(0.0, _mesh_yaw(piece_type), 0.0)
	var seated_y := -.45 - mesh.get_aabb().position.y
	_mesh_instance.position.y = seated_y
	_outline_instance.position.y = seated_y
	_details.position.y = seated_y
	_outline_instance.mesh = mesh
	_outline_instance.material_override = _outline_material_for()
	_outline_instance.rotation = _mesh_instance.rotation
	_update_match_outline(mesh)
	_set_flash(0.0)
	_set_glow(0.0)


func set_frozen(frozen: bool) -> void:
	if _frozen == frozen:
		return
	_frozen = frozen
	if _mesh_instance != null and COLORS.has(piece_type):
		_mesh_instance.material_override = _active_material_for(piece_type)


func is_frozen() -> bool:
	return _frozen


func _active_material_for(type_value: int) -> ShaderMaterial:
	if _frozen:
		return _frozen_material_for(type_value)
	return _material_for(type_value)


func set_piece_type(new_type: int) -> void:
	if not COLORS.has(new_type) or new_type == piece_type:
		return
	piece_type = new_type
	visible = true
	if _face != null:
		_face.visible = true
		_face_base_position = Vector3(0.0, FACE_HEIGHTS[new_type], EYE_DEPTHS[new_type])
		_face.position = _face_base_position
		_face.rotation = Vector3(deg_to_rad(FACE_TILT_DEGREES), 0.0, 0.0)
		_face.scale = Vector3.ONE
	var mesh := _mesh_for(piece_type)
	UiStyle.clear_children(_details)
	PieceMeshes.add_details(_details, piece_type)
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = _active_material_for(piece_type)
	_mesh_instance.rotation = Vector3(0.0, _mesh_yaw(piece_type), 0.0)
	var seated_y := -.45 - mesh.get_aabb().position.y
	_mesh_instance.position.y = seated_y
	_outline_instance.position.y = seated_y
	_details.position.y = seated_y
	_outline_instance.mesh = mesh
	_outline_instance.material_override = _outline_material_for()
	_outline_instance.rotation = _mesh_instance.rotation
	_update_match_outline(mesh)
	_set_flash(0.0)
	_set_glow(0.0)


func set_match_preview(active: bool) -> void:
	_match_preview_active = active
	if _match_outline != null:
		_match_outline.visible = active


static func set_match_outline_pulse(value: float) -> void:
	if _match_outline_material == null:
		return
	_match_outline_material.set_shader_parameter(&"width", 0.14 + value * 0.04)


func _build_match_outline() -> void:
	_match_outline = MeshInstance3D.new()
	_match_outline.name = "MatchPreviewOutline"
	_match_outline.material_override = _match_outline_material_for()
	_match_outline.visible = _match_preview_active
	add_child(_match_outline)


func _update_match_outline(mesh: Mesh) -> void:
	if _match_outline == null:
		return
	_match_outline.mesh = mesh
	_match_outline.position = _mesh_instance.position
	_match_outline.rotation = _mesh_instance.rotation
	_match_outline.visible = _match_preview_active


static func _match_outline_material_for() -> ShaderMaterial:
	if _match_outline_material == null:
		_match_outline_material = ShaderMaterial.new()
		_match_outline_material.shader = OUTLINE_SHADER
		_match_outline_material.set_shader_parameter(&"width", 0.14)
		_match_outline_material.set_shader_parameter(&"ink_color", Color(1.0, 0.94, 0.42, 1.0))
	return _match_outline_material


func set_highlight(selected: bool) -> void:
	_highlighted = selected
	if _mesh_instance == null:
		return
	_kill_highlight_tween()
	_kill_hover_tween()
	if selected:
		_set_glow(0.95)
		if _face != null:
			_face.scale = Vector3(1.14, 1.14, 1.14)
		if not _drag_active and (_tween == null or not _tween.is_valid()):
			_highlight_tween = create_tween()
			_highlight_tween.set_loops()
			_highlight_tween.tween_property(self, "scale", Vector3(1.1, 1.08, 1.1), 0.32) \
				.from(Vector3.ONE) \
				.set_trans(Tween.TRANS_SINE) \
				.set_ease(Tween.EASE_IN_OUT)
			_highlight_tween.tween_property(self, "scale", Vector3(1.02, 1.02, 1.02), 0.32) \
				.set_trans(Tween.TRANS_SINE) \
				.set_ease(Tween.EASE_IN_OUT)
		return
	_set_glow(0.6 if _hovered else 0.0)
	if _face != null:
		_face.scale = Vector3(1.14, 1.14, 1.14) if _hovered else Vector3.ONE
	if _drag_active or (_tween != null and _tween.is_valid()):
		return
	if _hovered:
		_start_hover_tween()
	else:
		rotation = Vector3(0.0, _facing_yaw, 0.0)
		scale = Vector3.ONE


func set_hover(hovered: bool) -> void:
	if _drag_active:
		_hovered = false
		return
	if _hovered == hovered:
		return
	_hovered = hovered
	_kill_hover_tween()
	if _highlighted:
		_set_glow(0.95)
		if _face != null:
			_face.scale = Vector3(1.14, 1.14, 1.14)
		return
	if hovered:
		_set_glow(0.6)
		if _face != null:
			_face.scale = Vector3(1.14, 1.14, 1.14)
		if _tween == null or not _tween.is_valid():
			_start_hover_tween()
		return
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3.ONE
	if _tween != null and _tween.is_valid():
		return
	_hover_tween = create_tween()
	_hover_tween.set_parallel(true)
	_hover_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hover_tween.tween_property(self, "scale", Vector3.ONE, 0.18)
	_hover_tween.tween_property(self, "rotation", Vector3(0.0, _facing_yaw, 0.0), 0.18)


func is_hovered() -> bool:
	return _hovered


func _start_hover_tween() -> void:
	_kill_hover_tween()
	if _face != null:
		_face.scale = Vector3(1.14, 1.14, 1.14)
	_hover_tween = create_tween()
	_hover_tween.set_loops()
	_hover_tween.tween_property(self, "scale", Vector3(1.12, 1.07, 1.12), 0.16) \
		.from(Vector3(1.02, 1.02, 1.02)) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_hover_tween.parallel().tween_property(self, "rotation:z", 0.055, 0.16) \
		.from(0.0) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	_hover_tween.tween_property(self, "scale", Vector3(1.05, 1.02, 1.05), 0.34) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	_hover_tween.parallel().tween_property(self, "rotation:z", -0.055, 0.34) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	_hover_tween.tween_property(self, "scale", Vector3(1.12, 1.07, 1.12), 0.34) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	_hover_tween.parallel().tween_property(self, "rotation:z", 0.055, 0.34) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)


func begin_drag_pose() -> void:
	_kill_tween()
	_kill_highlight_tween()
	_drag_active = true
	_set_flash(0.16)
	_set_glow(0.65)
	rotation = Vector3(0.0, _facing_yaw, 0.0)
	scale = Vector3(1.2, 0.86, 1.2)
	if _face != null:
		_face.scale = Vector3(1.16, 1.16, 1.16)
	_set_drag_shadow(0.45, 1.02)


func update_drag_pose(base: Vector3, offset: Vector3, lift: float, strength: float) -> void:
	if not _drag_active:
		return
	position = base + offset + Vector3.UP * lift
	rotation = Vector3(
		clampf(offset.z * 0.45, -0.28, 0.28),
		_facing_yaw,
		clampf(-offset.x * 0.4, -0.3, 0.3)
	)
	scale = Vector3(
		1.2 - 0.06 * strength,
		0.86 + 0.18 * strength,
		1.2 - 0.06 * strength
	)
	_set_flash(0.16)
	_set_glow(0.55 + 0.35 * strength)
	if _face != null:
		_face.scale = Vector3.ONE * (1.16 + 0.12 * strength)
	_set_drag_shadow(lift, 1.0 - 0.24 * strength)


func end_drag_pose(snap_back: bool, base: Vector3) -> void:
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.0)
	_set_glow(0.0)
	_kill_tween()
	if _face != null:
		_face.scale = Vector3.ONE
	if snap_back:
		_tween = create_tween()
		_tween.set_parallel(true)
		_tween.set_trans(Tween.TRANS_BACK)
		_tween.set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "position", base, 0.24)
		_tween.tween_property(self, "rotation", Vector3(0.0, _facing_yaw, 0.0), 0.24)
		_tween.tween_property(self, "scale", Vector3.ONE, 0.24)
	else:
		rotation = Vector3(0.0, _facing_yaw, 0.0)
		scale = Vector3.ONE


func cancel_drag_pose(base: Vector3) -> void:
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.0)
	_set_glow(0.0)
	_kill_tween()
	_kill_highlight_tween()
	if _face != null:
		_face.scale = Vector3.ONE
	position = base
	rotation = Vector3(0.0, _facing_yaw, 0.0)
	scale = Vector3.ONE


func nudge_to(target: Vector3, tilt: Vector3) -> void:
	if _drag_active:
		return
	_kill_highlight_tween()
	_kill_tween()
	position = target
	rotation = Vector3(tilt.x, _facing_yaw, tilt.z)
	scale = Vector3(0.88, 1.12, 0.88)
	_set_flash(0.14)
	_set_glow(0.55)
	if _face != null:
		_face.scale = Vector3(1.16, 1.16, 1.16)


func release_nudge(base: Vector3, duration: float = 0.18) -> void:
	_kill_tween()
	_set_flash(0.0)
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3.ONE
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.set_trans(Tween.TRANS_BACK)
	_tween.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", base, duration)
	_tween.tween_property(self, "rotation", Vector3(0.0, _facing_yaw, 0.0), duration)
	_tween.tween_property(self, "scale", Vector3.ONE, duration)


func move_to(
	target: Vector3,
	duration: float,
	spin_turns: float = 0.0,
	arc_height: float = 0.0
) -> Tween:
	_kill_tween()
	_kill_highlight_tween()
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.25)
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3.ONE
	var start_position := position
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(_set_flash, 0.25, 0.0, duration * 0.85) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	if arc_height > 0.001:
		_tween.tween_method(
			_set_arc_position.bind(start_position, target, arc_height),
			0.0,
			1.0,
			duration
		).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_tween.tween_property(self, "position", target, duration) \
			.set_trans(Tween.TRANS_BACK if absf(spin_turns) > 0.001 else Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
	if absf(spin_turns) > 0.001:
		_tween.tween_property(self, "rotation", Vector3(0.0, _facing_yaw + spin_turns * TAU, 0.0), duration) \
			.set_trans(Tween.TRANS_BACK if arc_height > 0.001 else Tween.TRANS_CUBIC) \
			.set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "scale", Vector3.ONE, duration * 0.8) \
			.from(Vector3(1.26, 0.76, 1.26)) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
		_tween.chain().tween_callback(_reset_transform)
	else:
		_tween.tween_property(self, "scale", Vector3.ONE, duration * 0.7) \
			.from(Vector3(0.8, 1.3, 0.8)) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
	return _tween


func fall_to(target: Vector3, duration: float, tilt: float = 0.0) -> Tween:
	_kill_tween()
	_kill_highlight_tween()
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.12)
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3.ONE
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(_set_flash, 0.12, 0.0, duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", target, duration) \
		.set_trans(Tween.TRANS_BOUNCE) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "rotation", Vector3(0.0, _facing_yaw, 0.0), duration * 0.85) \
		.from(Vector3(0.0, _facing_yaw, tilt)) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector3.ONE, duration * 0.8) \
		.from(Vector3(0.9, 1.18, 0.9)) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	return _tween


func drop_to(target: Vector3, spawn_height: float, duration: float) -> Tween:
	_kill_tween()
	_kill_highlight_tween()
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.2)
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3.ONE
	position = target + Vector3.UP * spawn_height
	scale = Vector3(0.55, 1.35, 0.55)
	rotation = Vector3(0.0, _facing_yaw + PI * 0.55, 0.22)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(_set_flash, 0.2, 0.0, duration * 0.8) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "position", target, duration) \
		.set_trans(Tween.TRANS_BOUNCE) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector3.ONE, duration * 0.85) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "rotation", Vector3(0.0, _facing_yaw, 0.0), duration * 0.8) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	return _tween


func play_clear(duration_scale: float = 1.0) -> Tween:
	_kill_tween()
	_kill_highlight_tween()
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.9)
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3(1.2, 1.2, 1.2)
	var duration := maxf(CLEAR_DURATION * duration_scale, 0.06)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "scale", Vector3(1.75, 1.75, 1.75), duration * 0.38) \
		.from(Vector3.ONE) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "rotation", Vector3(0.0, _facing_yaw + PI * 1.25, 0.35), duration * 0.38) \
		.from(Vector3(0.0, _facing_yaw, 0.0)) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.chain().tween_property(self, "scale", Vector3(0.02, 0.02, 0.02), duration * 0.62) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, "position:y", position.y + 0.32, duration * 0.62) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_method(_set_flash, 0.85, 0.0, duration)
	return _tween


func sweep_off(
	direction: Vector3,
	distance: float,
	duration: float,
	spin_sign: float,
	delay: float = 0.0
) -> Tween:
	_kill_tween()
	_kill_highlight_tween()
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.32)
	_set_glow(0.0)
	var start := position
	var flat := Vector3(direction.x, 0.0, direction.z).normalized()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_method(_set_sweep_progress.bind(start, flat, distance), 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN) \
		.set_delay(delay)
	_tween.tween_property(
		self,
		"rotation",
		Vector3(
			spin_sign * TAU * 1.1,
			_facing_yaw + spin_sign * TAU * 1.5,
			spin_sign * TAU * 0.8
		),
		duration
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(delay)
	_tween.tween_property(self, "scale", Vector3.ONE * 0.18, duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN) \
		.set_delay(delay)
	_tween.tween_method(_set_flash, 0.32, 0.0, duration).set_delay(delay)
	return _tween


func _set_sweep_progress(
	progress: float,
	start: Vector3,
	direction: Vector3,
	distance: float
) -> void:
	var clamped := clampf(progress, 0.0, 1.0)
	var arc := sin(clamped * PI) * 0.32
	position = Vector3(
		start.x + direction.x * distance * clamped,
		start.y + arc - clamped * clamped * 2.0,
		start.z + direction.z * distance * clamped
	)


func set_facing_yaw(yaw: float) -> void:
	_kill_tween()
	_kill_highlight_tween()
	_facing_yaw = yaw
	rotation = Vector3(0.0, _facing_yaw, 0.0)
	scale = Vector3.ONE
	_set_flash(0.0)
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3.ONE
	_restore_drag_shadow()


func prepare_jelly_spin() -> void:
	_kill_tween()
	_kill_highlight_tween()
	_drag_active = false
	_restore_drag_shadow()
	_set_flash(0.0)
	_set_glow(0.0)
	if _face != null:
		_face.scale = Vector3.ONE


func apply_jelly_spin_pose(
	progress: float,
	start_position: Vector3,
	board_yaw: float,
	hop_height: float
) -> void:
	var clamped := clampf(progress, 0.0, 1.0)
	var hop := sin(clamped * PI)
	var wobble := sin(clamped * PI * 2.0) * (1.0 - clamped * 0.55)
	var stretch_y := 1.0 + 0.2 * wobble
	var stretch_xz := 1.0 - 0.12 * wobble
	var jump := hop * hop_height
	position = start_position + Vector3.UP * jump
	scale = Vector3(stretch_xz, stretch_y, stretch_xz)
	rotation = Vector3(
		sin(clamped * PI * 2.0) * 0.1 * (1.0 - clamped),
		-board_yaw,
		sin(clamped * PI * 3.0) * 0.08 * (1.0 - clamped)
	)
	_set_drag_shadow(jump, 1.0 - 0.22 * hop)


func finish_jelly_spin(start_position: Vector3, board_yaw: float) -> void:
	_facing_yaw = -board_yaw
	position = start_position
	rotation = Vector3(0.0, _facing_yaw, 0.0)
	scale = Vector3.ONE
	_restore_drag_shadow()


func stop_animation() -> void:
	_kill_tween()
	_kill_highlight_tween()


static func set_palette(palette_id: String) -> void:
	_palette_colors = CosmeticCatalog.palette_colors(palette_id)
	_material_cache.clear()
	_frozen_material_cache.clear()


static func color_for(type_value: int) -> Color:
	if _palette_colors.has(type_value):
		return _palette_colors[type_value]
	if COLORS.has(type_value):
		return COLORS[type_value]
	return Color.WHITE


func refresh_palette() -> void:
	if _mesh_instance == null or not COLORS.has(piece_type):
		return
	_mesh_instance.material_override = _active_material_for(piece_type)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_kill_hover_tween()
	_hovered = false
	if _face != null:
		_face.scale = Vector3.ONE


func _kill_hover_tween() -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()
	_hover_tween = null


func _set_arc_position(
	progress: float,
	start: Vector3,
	target: Vector3,
	arc_height: float
) -> void:
	var clamped := clampf(progress, 0.0, 1.0)
	position = start.lerp(target, progress) + Vector3.UP * sin(clamped * PI) * arc_height


func _kill_highlight_tween() -> void:
	if _highlight_tween != null and _highlight_tween.is_valid():
		_highlight_tween.kill()
	_highlight_tween = null


func _reset_transform() -> void:
	rotation = Vector3(0.0, _facing_yaw, 0.0)
	scale = Vector3.ONE


func _set_drag_shadow(lift: float, shadow_scale: float) -> void:
	if _shadow == null:
		return
	_shadow.position = Vector3(0.0, -0.43 - lift, 0.0)
	_shadow.scale = Vector3.ONE * shadow_scale


func _restore_drag_shadow() -> void:
	if _shadow == null:
		return
	_shadow.position = Vector3(0.0, -0.43, 0.0)
	_shadow.scale = Vector3.ONE


func _play_blink() -> void:
	if _eyes.is_empty() or _drag_active or _face == null or not _face.visible:
		return
	for index in _eyes.size():
		var eye := _eyes[index]
		var base_scale := _eye_scales[index]
		var blink_tween := eye.create_tween()
		blink_tween.tween_property(eye, "scale", Vector3(base_scale.x, base_scale.y * 0.12, base_scale.z), 0.06) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN)
		blink_tween.tween_property(eye, "scale", base_scale, 0.09) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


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
	_eyes.clear()
	_eye_scales.clear()
	# Tokens have sculpted crowns and inlays rather than floating cartoon eyes.


func _add_eye(local_position: Vector3, eye_scale: float) -> void:
	var eye := _make_eye(local_position, eye_scale)
	_face.add_child(eye)
	_eyes.append(eye)
	_eye_scales.append(Vector3.ONE * eye_scale)


func _build_shadow() -> void:
	_ensure_eye_resources()
	_shadow = MeshInstance3D.new()
	_shadow.name = "BlobShadow"
	_shadow.mesh = _shadow_mesh
	_shadow.material_override = _shadow_material
	_shadow.position = Vector3(0.0, -0.43, 0.0)
	add_child(_shadow)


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
	_eye_white_mesh.radial_segments = 20
	_eye_white_mesh.rings = 10
	_eye_pupil_mesh = SphereMesh.new()
	_eye_pupil_mesh.radius = 0.046
	_eye_pupil_mesh.height = 0.092
	_eye_pupil_mesh.radial_segments = 16
	_eye_pupil_mesh.rings = 8
	_eye_glint_mesh = SphereMesh.new()
	_eye_glint_mesh.radius = 0.015
	_eye_glint_mesh.height = 0.03
	_eye_glint_mesh.radial_segments = 10
	_eye_glint_mesh.rings = 5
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
	_shadow_material.albedo_color = Color(0.0, 0.0, 0.025, 0.18)
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


static func _outline_material_for() -> ShaderMaterial:
	if _outline_material == null:
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = OUTLINE_SHADER
		_outline_material.set_shader_parameter(&"width", 0.009)
		_outline_material.set_shader_parameter(&"ink_color", Color(0.02, 0.01, 0.035))
	return _outline_material


static func _mesh_for(type_value: int) -> Mesh:
	if _mesh_cache.has(type_value):
		return _mesh_cache[type_value]
	var mesh := PieceMeshes.mesh_for(type_value)
	if mesh == null:
		return null
	_mesh_cache[type_value] = mesh
	return mesh


static func _mesh_yaw(_type_value: int) -> float:
	return 0.0


static func _material_for(type_value: int) -> ShaderMaterial:
	if _material_cache.has(type_value):
		return _material_cache[type_value]
	var material := ShaderMaterial.new()
	material.shader = PIECE_SHADER
	var base_color := color_for(type_value)
	material.set_shader_parameter(&"base_color", base_color)
	material.set_shader_parameter(&"shade_color", base_color.darkened(0.64))
	material.set_shader_parameter(&"rim_color", base_color.lightened(0.52))
	material.set_shader_parameter(&"ink_color", Color(0.025, 0.012, 0.045))
	material.set_shader_parameter(&"metalness", .55 if type_value == GridManager.PieceType.YELLOW else .22)
	_material_cache[type_value] = material
	return material


static func _frozen_material_for(type_value: int) -> ShaderMaterial:
	if _frozen_material_cache.has(type_value):
		return _frozen_material_cache[type_value]
	var material := ShaderMaterial.new()
	material.shader = PIECE_SHADER
	var icy_base := color_for(type_value)
	material.set_shader_parameter(&"base_color", icy_base)
	material.set_shader_parameter(&"frost", 1.0)
	material.set_shader_parameter(&"shade_color", Color(0.12, 0.28, 0.48))
	material.set_shader_parameter(&"rim_color", Color(0.9, 0.98, 1.0))
	material.set_shader_parameter(&"ink_color", Color(0.04, 0.08, 0.2))
	material.set_shader_parameter(&"metalness", 0.38)
	_frozen_material_cache[type_value] = material
	return material
