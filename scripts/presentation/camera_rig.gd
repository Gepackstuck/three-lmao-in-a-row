class_name CameraRig
extends Node3D

const CAMERA_POSITION := Vector3(0.0, 10.5, -5.2)
const CAMERA_LOOK_TARGET := Vector3.ZERO
const ORTHOGRAPHIC_SIZE := 11.8

@export var tilt_degrees: float = 3.5
@export var tilt_duration: float = 0.36
@export var zoom_punch_size: float = 0.28

@onready var camera: Camera3D = $Camera3D

var _base_position := Vector3.ZERO
var _base_rotation := Vector3.ZERO
var _tilt_tween: Tween
var _shake_tween: Tween
var _zoom_tween: Tween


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
	_tilt_tween.tween_property(self, "rotation", tilted_rotation, tilt_duration * 0.38) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_tilt_tween.tween_interval(0.04)
	_tilt_tween.tween_property(self, "rotation", _base_rotation, tilt_duration * 0.62) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	play_zoom_punch(zoom_punch_size, tilt_duration)


func play_zoom_punch(amount: float = 0.24, duration: float = 0.28) -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	camera.size = ORTHOGRAPHIC_SIZE
	_zoom_tween = create_tween()
	_zoom_tween.tween_property(camera, "size", ORTHOGRAPHIC_SIZE - amount, duration * 0.28) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_property(camera, "size", ORTHOGRAPHIC_SIZE, duration * 0.72) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


func shake(intensity: float = 0.16, duration: float = 0.22) -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	position = _base_position
	_shake_tween = create_tween()
	var step_count := 5
	var step_duration := duration / float(step_count + 1)
	for step_index in step_count:
		var offset := Vector3(
			randf_range(-intensity, intensity),
			randf_range(-intensity, intensity) * 0.45,
			randf_range(-intensity, intensity) * 0.45
		)
		_shake_tween.tween_property(self, "position", _base_position + offset, step_duration) \
			.set_trans(Tween.TRANS_SINE)
	_shake_tween.tween_property(self, "position", _base_position, step_duration) \
		.set_trans(Tween.TRANS_SINE)


func _configure_camera() -> void:
	position = CAMERA_POSITION
	look_at(CAMERA_LOOK_TARGET, Vector3.UP)
	camera.position = Vector3(0.0, -0.22, 0.0)
	camera.rotation = Vector3.ZERO
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ORTHOGRAPHIC_SIZE
	camera.near = 0.1
	camera.far = 100.0
	camera.current = true
