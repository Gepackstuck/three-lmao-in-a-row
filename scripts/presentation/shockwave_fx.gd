class_name ShockwaveFx
extends Node2D

var color := Color(1.0, 0.9, 0.2)
var start_radius := 12.0
var end_radius := 90.0
var duration := 0.32
var line_width := 6.0
var active := false

var _elapsed := 0.0


func _ready() -> void:
	z_index = 5
	visible = false
	set_process(false)


func start(
	new_position: Vector2,
	new_color: Color,
	new_size_scale: float,
	new_duration: float
) -> void:
	position = new_position
	color = new_color
	start_radius = 10.0 * new_size_scale
	end_radius = 92.0 * new_size_scale
	duration = new_duration
	line_width = 7.0 * new_size_scale
	_elapsed = 0.0
	active = true
	visible = true
	set_process(true)
	queue_redraw()


func stop() -> void:
	active = false
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	if not active:
		return
	_elapsed += delta
	if _elapsed >= duration:
		active = false
		visible = false
		set_process(false)
		return
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var radius := lerpf(start_radius, end_radius, progress)
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	var alpha := 1.0 - progress
	var width := maxf(line_width * (1.0 - progress), 1.5)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.03, 0.01, 0.06, alpha * 0.85), width + 3.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color.r, color.g, color.b, alpha), width, true)
	draw_arc(Vector2.ZERO, radius * 0.72, 0.0, TAU, 36, Color(1.0, 0.96, 0.8, alpha * eased * 0.65), maxf(width * 0.45, 1.0), true)
