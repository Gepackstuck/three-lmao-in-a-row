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


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 2.0
	draw_circle(center + Vector2(2.5, 3.5), radius, Color(0.01, 0.008, 0.03, 0.75))
	draw_circle(center, radius, Color(0.08, 0.065, 0.17, 1.0))
	draw_arc(center, radius - 1.5, 0.0, TAU, 48, Color(0.97, 0.78, 0.42, 0.95), 2.5, true)
	draw_arc(center, radius * 0.7, 0.0, TAU, 36, Color(0.6, 0.55, 0.9, 0.14), 1.5, true)
	var direction := _direction_vector()
	var perpendicular := Vector2(-direction.y, direction.x)
	var tail := center - direction * radius * 0.42
	var neck := center + direction * radius * 0.1
	var tip := center + direction * radius * 0.56
	var arrow_color := Color(0.98, 0.8, 0.44, 1.0)
	var shadow_color := Color(0.01, 0.008, 0.03, 0.85)
	var shadow_offset := Vector2(2.5, 3.0)
	draw_line(tail + shadow_offset, neck + shadow_offset, shadow_color, 7.0, true)
	draw_colored_polygon(PackedVector2Array([
		tip + shadow_offset,
		neck + shadow_offset + perpendicular * radius * 0.38,
		neck + shadow_offset - perpendicular * radius * 0.38,
	]), shadow_color)
	draw_line(tail, neck, arrow_color, 6.0, true)
	draw_colored_polygon(PackedVector2Array([
		tip,
		neck + perpendicular * radius * 0.34,
		neck - perpendicular * radius * 0.34,
	]), arrow_color)


func _direction_vector() -> Vector2:
	match _direction:
		GravityController.Direction.RIGHT:
			return Vector2.RIGHT
		GravityController.Direction.UP:
			return Vector2.UP
		GravityController.Direction.LEFT:
			return Vector2.LEFT
	return Vector2.DOWN
