extends Node3D

signal pull_requested

const OUTLINE_SHADER: Shader = preload("res://assets/shaders/ink_outline.gdshader")
const SurfaceTextures := preload("res://scripts/presentation/surface_textures.gd")
const RIGHT_AXIS := Vector3(-1.0, 0.0, 0.0)
const UP_AXIS := Vector3(0.0, 0.70710678, 0.70710678)
const VIEW_AXIS := Vector3(0.0, 0.70710678, -0.70710678)
const BASE_OFFSET_RIGHT := 5.05
const BASE_OFFSET_UP := -1.75
const BASE_OFFSET_VIEW := 2.4
const ARM_LENGTH := 2.75
const KNOB_RADIUS := 0.44
const PIVOT_RADIUS := 0.22
const REST_ANGLE := 0.32
const PULL_ANGLE := 1.22
const FULL_PULL_PIXELS := 120.0
const TRIGGER_PULL := 0.18
const RETURN_DURATION := 0.3
const KNOB_OUTLINE_WIDTH := 0.055
const ARM_OUTLINE_WIDTH := 0.045
const COLOR_BALL := Color(1.0, 0.18, 0.14, 1.0)
const COLOR_BALL_DISABLED := Color(0.34, 0.26, 0.36, 1.0)
const COLOR_ARM := Color(0.86, 0.42, 0.16, 1.0)
const COLOR_ARM_DISABLED := Color(0.25, 0.22, 0.33, 1.0)
const COLOR_OUTLINE := Color(1.0, 0.86, 0.32, 1.0)
const COLOR_OUTLINE_DISABLED := Color(0.34, 0.3, 0.46, 1.0)
const COLOR_MOUNT := Color(0.1, 0.085, 0.19, 1.0)

var _camera: Camera3D
var _enabled := true
var _hovered := false
var _dragging := false
var _pull := 0.0
var _drag_start_y := 0.0
var _drag_start_pull := 0.0
var _arm_pivot: Node3D
var _knob_body: Node3D
var _ball_material: StandardMaterial3D
var _arm_material: StandardMaterial3D
var _ball_outline_material: ShaderMaterial
var _arm_outline_material: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	var lever_basis := Basis(RIGHT_AXIS, UP_AXIS, VIEW_AXIS)
	var lever_position := RIGHT_AXIS * BASE_OFFSET_RIGHT + UP_AXIS * BASE_OFFSET_UP + VIEW_AXIS * BASE_OFFSET_VIEW
	transform = Transform3D(lever_basis, lever_position)
	_build_materials()
	_build_geometry()
	_set_pull(0.0)
	_apply_materials()


func configure(camera: Camera3D) -> void:
	_camera = camera


func set_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if not _enabled:
		_hovered = false
		if _dragging:
			_dragging = false
		_animate_pull_to(0.0, 0.18)
	_apply_materials()


func _build_materials() -> void:
	_ball_material = StandardMaterial3D.new()
	_ball_material.roughness = 0.32
	_ball_material.metallic = 0.08
	_ball_material.emission_enabled = true
	_ball_material.emission = Color(0.3, 0.02, 0.015, 1.0)
	_ball_material.emission_energy_multiplier = 0.28
	_ball_material.normal_enabled = true
	_ball_material.normal_texture = SurfaceTextures.normal_map_texture()
	_ball_material.normal_scale = 0.18
	_arm_material = StandardMaterial3D.new()
	_arm_material.roughness = 0.42
	_arm_material.metallic = 0.26
	_arm_material.normal_enabled = true
	_arm_material.normal_texture = SurfaceTextures.normal_map_texture()
	_arm_material.normal_scale = 0.12
	_arm_outline_material = ShaderMaterial.new()
	_arm_outline_material.shader = OUTLINE_SHADER
	_arm_outline_material.set_shader_parameter(&"width", ARM_OUTLINE_WIDTH)
	_ball_outline_material = ShaderMaterial.new()
	_ball_outline_material.shader = OUTLINE_SHADER
	_ball_outline_material.set_shader_parameter(&"width", KNOB_OUTLINE_WIDTH)


func _build_geometry() -> void:
	var mount_material := StandardMaterial3D.new()
	mount_material.albedo_color = COLOR_MOUNT
	mount_material.roughness = 0.7
	mount_material.metallic = 0.3
	var mount_mesh := BoxMesh.new()
	mount_mesh.size = Vector3(0.95, 0.24, 0.42)
	var mount := MeshInstance3D.new()
	mount.mesh = mount_mesh
	mount.material_override = mount_material
	mount.position = Vector3(-0.45, -0.06, 0.0)
	add_child(mount)
	var mount_outline := MeshInstance3D.new()
	mount_outline.mesh = mount_mesh
	mount_outline.material_override = _make_outline_material(0.04, Color(0.02, 0.012, 0.05, 1.0))
	mount_outline.position = mount.position
	add_child(mount_outline)
	var pivot_mesh := SphereMesh.new()
	pivot_mesh.radius = PIVOT_RADIUS
	pivot_mesh.height = PIVOT_RADIUS * 2.0
	pivot_mesh.radial_segments = 16
	pivot_mesh.rings = 8
	var pivot := MeshInstance3D.new()
	pivot.mesh = pivot_mesh
	pivot.material_override = _arm_material
	add_child(pivot)
	var pivot_outline := MeshInstance3D.new()
	pivot_outline.mesh = pivot_mesh
	pivot_outline.material_override = _make_outline_material(0.04, Color(0.02, 0.012, 0.05, 1.0))
	add_child(pivot_outline)
	_arm_pivot = Node3D.new()
	_arm_pivot.name = "LeverArmPivot"
	add_child(_arm_pivot)
	var arm_mesh := CylinderMesh.new()
	arm_mesh.top_radius = 0.08
	arm_mesh.bottom_radius = 0.105
	arm_mesh.height = ARM_LENGTH - PIVOT_RADIUS
	arm_mesh.radial_segments = 12
	arm_mesh.rings = 1
	var arm := MeshInstance3D.new()
	arm.mesh = arm_mesh
	arm.material_override = _arm_material
	arm.position = Vector3(0.0, (ARM_LENGTH - PIVOT_RADIUS) * 0.5 + PIVOT_RADIUS * 0.6, 0.0)
	_arm_pivot.add_child(arm)
	var arm_outline := MeshInstance3D.new()
	arm_outline.mesh = arm_mesh
	arm_outline.material_override = _arm_outline_material
	arm_outline.position = arm.position
	_arm_pivot.add_child(arm_outline)
	_knob_body = Node3D.new()
	_knob_body.name = "LeverKnob"
	_knob_body.position = Vector3(0.0, ARM_LENGTH, 0.0)
	_arm_pivot.add_child(_knob_body)
	var knob_mesh := SphereMesh.new()
	knob_mesh.radius = KNOB_RADIUS
	knob_mesh.height = KNOB_RADIUS * 2.0
	knob_mesh.radial_segments = 24
	knob_mesh.rings = 12
	var knob := MeshInstance3D.new()
	knob.name = "LeverKnobMesh"
	knob.mesh = knob_mesh
	knob.material_override = _ball_material
	_knob_body.add_child(knob)
	var knob_outline := MeshInstance3D.new()
	knob_outline.mesh = knob_mesh
	knob_outline.material_override = _ball_outline_material
	_knob_body.add_child(knob_outline)
	var glint_mesh := SphereMesh.new()
	glint_mesh.radius = 0.1
	glint_mesh.height = 0.2
	glint_mesh.radial_segments = 10
	glint_mesh.rings = 5
	var glint_material := StandardMaterial3D.new()
	glint_material.albedo_color = Color(1.0, 0.85, 0.75, 0.8)
	glint_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var glint := MeshInstance3D.new()
	glint.mesh = glint_mesh
	glint.material_override = glint_material
	glint.position = Vector3(-0.18, 0.16, KNOB_RADIUS * 0.72)
	_knob_body.add_child(glint)


func _make_outline_material(width_value: float, outline_color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.set_shader_parameter(&"width", width_value)
	material.set_shader_parameter(&"ink_color", outline_color)
	return material


func _apply_materials() -> void:
	if _ball_material == null:
		return
	_ball_material.albedo_color = COLOR_BALL if _enabled else COLOR_BALL_DISABLED
	_arm_material.albedo_color = COLOR_ARM if _enabled else COLOR_ARM_DISABLED
	_ball_material.emission_enabled = _enabled
	var outline_color := COLOR_OUTLINE if _enabled else COLOR_OUTLINE_DISABLED
	_ball_outline_material.set_shader_parameter(&"ink_color", outline_color)
	_arm_outline_material.set_shader_parameter(&"ink_color", outline_color)
	if _ball_outline_material != null:
		var hover_scale := 1.0 + (0.08 if _hovered and _enabled else 0.0) + _pull * 0.05
		_knob_body.scale = Vector3.ONE * hover_scale


func _set_pull(value: float) -> void:
	_pull = clampf(value, 0.0, 1.0)
	if _arm_pivot != null:
		var angle := lerpf(REST_ANGLE, PULL_ANGLE, _pull)
		_arm_pivot.rotation.z = -angle
	_apply_materials()


func _process(_delta: float) -> void:
	if _camera == null:
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var mouse_position := viewport.get_mouse_position()
	var hovered := _enabled and not _dragging and _is_pointer_on_lever(mouse_position)
	if hovered != _hovered:
		_hovered = hovered
		_apply_materials()


func _is_pointer_on_lever(pointer: Vector2) -> bool:
	if _camera == null or _knob_body == null:
		return false
	var viewport_height := get_viewport().get_visible_rect().size.y
	var pixels_per_world := viewport_height / maxf(_camera.size, 0.001)
	var knob_screen := _camera.unproject_position(_knob_body.global_position)
	var hit_radius := maxf(34.0, KNOB_RADIUS * pixels_per_world * 1.65)
	if pointer.distance_to(knob_screen) <= hit_radius:
		return true
	var pivot_screen := _camera.unproject_position(global_position)
	var segment := knob_screen - pivot_screen
	var segment_length_sq := segment.length_squared()
	if segment_length_sq <= 0.001:
		return false
	var t := clampf((pointer - pivot_screen).dot(segment) / segment_length_sq, 0.0, 1.0)
	var closest := pivot_screen + segment * t
	return pointer.distance_to(closest) <= maxf(22.0, pixels_per_world * 0.16)


func _unhandled_input(event: InputEvent) -> void:
	if _camera == null:
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse_event.pressed:
			if not _enabled:
				return
			if _is_pointer_on_lever(mouse_event.position):
				_kill_tween()
				_dragging = true
				_hovered = true
				_drag_start_y = mouse_event.position.y
				_drag_start_pull = _pull
				_apply_materials()
				get_viewport().set_input_as_handled()
		elif _dragging:
			_dragging = false
			var dragged := absf(_pull - _drag_start_pull) > 0.02
			var should_trigger := _pull >= TRIGGER_PULL or not dragged
			_release_lever(should_trigger)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if not _dragging:
			return
		var motion_event: InputEventMouseMotion = event
		var next_pull := clampf(
			_drag_start_pull + (motion_event.position.y - _drag_start_y) / FULL_PULL_PIXELS,
			0.0,
			1.0
		)
		_set_pull(next_pull)
		get_viewport().set_input_as_handled()


func _release_lever(trigger: bool) -> void:
	_kill_tween()
	if trigger and _enabled:
		pull_requested.emit()
		_tween = create_tween()
		_tween.tween_method(_set_pull, _pull, 1.0, 0.08) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
		_tween.tween_interval(0.05)
		_tween.tween_method(_set_pull, 1.0, 0.0, RETURN_DURATION) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
		return
	_animate_pull_to(0.0, 0.22)


func _animate_pull_to(target: float, duration: float) -> void:
	_kill_tween()
	if is_equal_approx(_pull, target):
		_set_pull(target)
		return
	_tween = create_tween()
	_tween.tween_method(_set_pull, _pull, target, duration) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func get_pull() -> float:
	return _pull

func is_dragging() -> bool:
	return _dragging

func get_knob_screen_position() -> Vector2:
	if _camera == null or _knob_body == null:
		return Vector2.ZERO
	return _camera.unproject_position(_knob_body.global_position)
