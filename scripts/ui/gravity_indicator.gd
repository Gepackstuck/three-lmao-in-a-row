class_name GravityIndicator
extends Control

var _direction: GravityController.Direction = GravityController.Direction.DOWN


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func set_direction(direction: GravityController.Direction) -> void:
	if _direction == direction:
		return
	_direction = direction
	queue_redraw()


func get_turn_steps() -> int:
	return int(_direction)


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(center + Vector2(2.5, 3.5), radius, Color(0.01, 0.008, 0.03, 0.75))
	draw_circle(center, radius, Color(0.08, 0.065, 0.17, 1.0))
	draw_arc(center, radius - 1.5, 0.0, TAU, 48, Color(0.97, 0.78, 0.42, 0.95), 2.5, true)
	draw_arc(center, radius * 0.7, 0.0, TAU, 36, Color(0.6, 0.55, 0.9, 0.14), 1.5, true)
	var angle := float(get_turn_steps()) * PI * 0.5
	var half := radius * 0.44
	var local_corners: Array[Vector2] = [
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
	]
	var corners := PackedVector2Array()
	for corner in local_corners:
		corners.append(center + corner.rotated(angle))
	draw_colored_polygon(corners, Color(0.11, 0.09, 0.23, 1.0))
	var outline := PackedVector2Array([corners[0], corners[1], corners[2], corners[3], corners[0]])
	draw_polyline(outline, Color(0.55, 0.86, 1.0, 0.85), 2.0, true)
	draw_circle(corners[0], radius * 0.1, Color(1.0, 0.42, 0.72, 1.0))
	var arrow_color := Color(0.98, 0.8, 0.44, 1.0)
	var shadow_color := Color(0.01, 0.008, 0.03, 0.85)
	var shadow_offset := Vector2(2.2, 2.8)
	var tail := center + Vector2(0.0, -radius * 0.38)
	var neck := center + Vector2(0.0, radius * 0.04)
	var tip := center + Vector2(0.0, radius * 0.44)
	var perpendicular := Vector2(1.0, 0.0)
	draw_line(tail + shadow_offset, neck + shadow_offset, shadow_color, 6.0, true)
	draw_colored_polygon(PackedVector2Array([
		tip + shadow_offset,
		neck + shadow_offset + perpendicular * radius * 0.3,
		neck + shadow_offset - perpendicular * radius * 0.3,
	]), shadow_color)
	draw_line(tail, neck, arrow_color, 5.5, true)
	draw_colored_polygon(PackedVector2Array([
		tip,
		neck + perpendicular * radius * 0.28,
		neck - perpendicular * radius * 0.28,
	]), arrow_color)
