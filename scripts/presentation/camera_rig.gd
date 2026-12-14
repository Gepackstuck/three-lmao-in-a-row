class_name CameraRig
extends Node3D

const CAMERA_POSITION := Vector3(0.0, 8.0, -8.0)
const CAMERA_LOOK_TARGET := Vector3.ZERO
const ORTHOGRAPHIC_SIZE := 9.5

@export var tilt_degrees: float = 6.0
@export var tilt_duration: float = 0.34

@onready var camera: Camera3D = $Camera3D

var _base_position := Vector3.ZERO
var _base_rotation := Vector3.ZERO
var _tilt_tween: Tween
var _shake_tween: Tween


func _ready() -> void:
	_configure_camera()
	_base_position = position
	_base_rotation = rotation


func play_gravity_tilt(direction: GravityController.Direction) -> void:
	if _tilt_tween != null and _tilt_tween.is_valid():
		_tilt_tween.kill()
	rotation = _base_rotation
	_tilt_tween = create_tween()
	var roll := deg_to_rad(tilt_degrees)
	if direction == GravityController.Direction.UP or direction == GravityController.Direction.LEFT:
		roll = -roll
	var tilted_rotation := _base_rotation + Vector3(0.0, 0.0, roll)
	_tilt_tween.tween_property(self, "rotation", tilted_rotation, tilt_duration * 0.4) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)
	_tilt_tween.tween_interval(0.03)
	_tilt_tween.tween_property(self, "rotation", _base_rotation, tilt_duration * 0.6) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)


func shake(intensity: float = 0.06, duration: float = 0.16) -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	position = _base_position
	_shake_tween = create_tween()
	var step_count := 4
	var step_duration := duration / float(step_count + 1)
	for step_index in step_count:
		var offset := Vector3(
			randf_range(-intensity, intensity),
			randf_range(-intensity, intensity) * 0.4,
			randf_range(-intensity, intensity) * 0.4
		)
		_shake_tween.tween_property(self, "position", _base_position + offset, step_duration) \
			.set_trans(Tween.TRANS_SINE)
	_shake_tween.tween_property(self, "position", _base_position, step_duration) \
		.set_trans(Tween.TRANS_SINE)


func _configure_camera() -> void:
	position = CAMERA_POSITION
	look_at(CAMERA_LOOK_TARGET, Vector3.UP)
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ORTHOGRAPHIC_SIZE
	camera.near = 0.1
	camera.far = 100.0
	camera.current = true
