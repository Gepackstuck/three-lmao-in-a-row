class_name CameraRig
extends Node3D

const CAMERA_POSITION := Vector3(0.0, 8.0, -8.0)
const CAMERA_LOOK_TARGET := Vector3.ZERO
const ORTHOGRAPHIC_SIZE := 11.5
const AIM_ORTHOGRAPHIC_SIZE := 12.7
const FOCUS_TRANSITION_DURATION := 0.3
const GRAVITY_ZOOM_OUT := 0.55
const CAMERA_LOCAL_POSITION := Vector3(0.0, -0.15, 0.0)
const POINTER_PARALLAX := Vector2(0.2, 0.12)
const ORBIT_YAW := 0.055
const ORBIT_PITCH := 0.028

@export var tilt_degrees: float = 8.0
@export var tilt_duration: float = 0.36
@export var zoom_punch_size: float = 0.28

@onready var camera: Camera3D = $Camera3D

var _tilt_tween: Tween
var _shake_tween: Tween
var _zoom_tween: Tween
var _focus_tween: Tween
var _aim_mode := false
var _terminal_console := true
var _pointer_offset := Vector2.ZERO
var _tilt_roll := 0.0
var _shake_offset := Vector3.ZERO
var _shake_scale := 1.0
var _layout_viewport := Vector2.ZERO


func _ready() -> void:
	_configure_camera()
	_apply_rig_transform()


func _process(delta: float) -> void:
	if camera == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	if viewport_size != _layout_viewport:
		_layout_viewport = viewport_size
		if _focus_tween != null and _focus_tween.is_valid(): _focus_tween.kill()
		if _zoom_tween != null and _zoom_tween.is_valid(): _zoom_tween.kill()
		camera.size = _base_orthographic_size()
	var mouse_position := get_viewport().get_mouse_position()
	var board_area := HudLayout.board_rect(viewport_size, _aim_mode)
	var screen_shift := board_area.get_center() - viewport_size * 0.5
	var target := Vector2(
		(mouse_position.x / viewport_size.x) * 2.0 - 1.0,
		(mouse_position.y / viewport_size.y) * 2.0 - 1.0
	)
	target = Vector2(clampf(target.x, -1.0, 1.0), clampf(target.y, -1.0, 1.0))
	_pointer_offset = _pointer_offset.lerp(target, clampf(delta * 6.0, 0.0, 1.0))
	camera.position = CAMERA_LOCAL_POSITION + Vector3(
		-_pointer_offset.x * POINTER_PARALLAX.x - screen_shift.x * camera.size / maxf(viewport_size.y, 1.0),
		_pointer_offset.y * POINTER_PARALLAX.y + screen_shift.y * camera.size / maxf(viewport_size.y, 1.0),
		0.0
	)
	_apply_rig_transform()


func _apply_rig_transform() -> void:
	var yaw := _pointer_offset.x * ORBIT_YAW
	var pitch := -_pointer_offset.y * ORBIT_PITCH
	var orbit_position := CAMERA_POSITION.rotated(Vector3.UP, yaw).rotated(Vector3.RIGHT, pitch)
	position = orbit_position + _shake_offset
	look_at(CAMERA_LOOK_TARGET, Vector3.UP)
	rotation = rotation + Vector3(0.0, 0.0, _tilt_roll)


func _set_tilt_roll(value: float) -> void:
	_tilt_roll = value
	_apply_rig_transform()


func _set_shake_offset(value: Vector3) -> void:
	_shake_offset = value
	_apply_rig_transform()


func play_gravity_tilt(direction: GravityController.Direction) -> void:
	if _tilt_tween != null and _tilt_tween.is_valid():
		_tilt_tween.kill()
	_tilt_roll = 0.0
	_tilt_tween = create_tween()
	var roll := deg_to_rad(tilt_degrees)
	if direction == GravityController.Direction.UP or direction == GravityController.Direction.LEFT:
		roll = -roll
	_tilt_tween.tween_method(_set_tilt_roll, 0.0, roll, tilt_duration * 0.38) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_tilt_tween.tween_interval(0.04)
	_tilt_tween.tween_method(_set_tilt_roll, roll, 0.0, tilt_duration * 0.62) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	play_zoom_punch(-GRAVITY_ZOOM_OUT, tilt_duration)


func set_aim_mode(active: bool) -> void:
	if _aim_mode == active:
		return
	_aim_mode = active
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_focus_tween = create_tween()
	_focus_tween.tween_property(camera, "size", _base_orthographic_size(), FOCUS_TRANSITION_DURATION) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)


func set_terminal_console(enabled: bool) -> void:
	if _terminal_console == enabled: return
	_terminal_console = enabled
	_layout_viewport = Vector2.ZERO


func _base_orthographic_size() -> float:
	var viewport_size := get_viewport().get_visible_rect().size
	var area := HudLayout.board_rect(viewport_size, _aim_mode)
	var fit := maxf(11.25 * viewport_size.y / area.size.x, (10.1 if _terminal_console else 9.2) * viewport_size.y / area.size.y)
	return maxf(AIM_ORTHOGRAPHIC_SIZE if _aim_mode else ORTHOGRAPHIC_SIZE, fit)


func play_zoom_punch(amount: float = 0.24, duration: float = 0.28) -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	if _focus_tween != null and _focus_tween.is_valid():
		_focus_tween.kill()
	var base_size := _base_orthographic_size()
	camera.size = base_size
	_zoom_tween = create_tween()
	_zoom_tween.tween_property(camera, "size", base_size - amount, duration * 0.28) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_property(camera, "size", base_size, duration * 0.72) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


func set_shake_scale(scale: float) -> void:
	_shake_scale = clampf(scale, 0.0, 2.0)


func shake(intensity: float = 0.16, duration: float = 0.22) -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	intensity *= _shake_scale
	_shake_offset = Vector3.ZERO
	if intensity <= 0.0001:
		_apply_rig_transform()
		return
	_shake_tween = create_tween()
	var step_count := 5
	var step_duration := duration / float(step_count + 1)
	var current := Vector3.ZERO
	for step_index in step_count:
		var offset := Vector3(
			randf_range(-intensity, intensity),
			randf_range(-intensity, intensity) * 0.45,
			randf_range(-intensity, intensity) * 0.45
		)
		_shake_tween.tween_method(_set_shake_offset, current, offset, step_duration) \
			.set_trans(Tween.TRANS_SINE)
		current = offset
	_shake_tween.tween_method(_set_shake_offset, current, Vector3.ZERO, step_duration) \
		.set_trans(Tween.TRANS_SINE)


func _configure_camera() -> void:
	camera.position = CAMERA_LOCAL_POSITION
	camera.rotation = Vector3.ZERO
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ORTHOGRAPHIC_SIZE
	camera.near = 0.1
	camera.far = 100.0
	camera.current = true
