class_name ShockwaveFx
extends Node2D

var color := Color(1.0, 0.9, 0.2)
var start_radius := 12.0
var end_radius := 90.0
var duration := 0.32
var line_width := 6.0

var _elapsed := 0.0


func _ready() -> void:
	z_index = 5


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progress := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	var radius := lerpf(start_radius, end_radius, progress)
	var eased := 1.0 - pow(1.0 - progress, 2.0)
	var alpha := 1.0 - progress
	var width := maxf(line_width * (1.0 - progress), 1.5)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.03, 0.01, 0.06, alpha * 0.85), width + 3.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color.r, color.g, color.b, alpha), width, true)
	draw_arc(Vector2.ZERO, radius * 0.72, 0.0, TAU, 36, Color(1.0, 0.96, 0.8, alpha * eased * 0.65), maxf(width * 0.45, 1.0), true)
