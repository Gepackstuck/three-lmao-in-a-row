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
	var radius := minf(size.x, size.y) * 0.5
	draw_circle(center, radius, Color(0.12, 0.17, 0.34, 0.95))
	draw_arc(center, radius - 1.0, 0.0, TAU, 48, Color(0.45, 0.62, 0.95, 0.55), 2.0, true)
	var direction := _direction_vector()
	var perpendicular := Vector2(-direction.y, direction.x)
	var tail := center - direction * radius * 0.44
	var neck := center + direction * radius * 0.08
	var tip := center + direction * radius * 0.54
	var arrow_color := Color(1.0, 0.84, 0.38)
	draw_line(tail, neck, arrow_color, 5.0, true)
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
