class_name CardIcon
extends Control

var piece_type: int = -1


func setup(p_piece_type: int, icon_size: float = 44.0) -> CardIcon:
	piece_type = p_piece_type
	custom_minimum_size = Vector2(icon_size, icon_size)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 3.0
	var fill := Color(1.0, 0.81, 0.46, 1.0)
	if piece_type >= 0:
		fill = PieceVisual.color_for(piece_type)
	var ink := Color(0.02, 0.012, 0.045, 0.95)
	draw_circle(center + Vector2(2.0, 3.0), radius, Color(0.0, 0.0, 0.02, 0.55))
	match piece_type:
		GridManager.PieceType.RED:
			draw_circle(center, radius * 0.82, ink)
			draw_circle(center, radius * 0.72, fill)
			draw_circle(center + Vector2(-radius * 0.2, -radius * 0.22), radius * 0.22, fill.lightened(0.45))
		GridManager.PieceType.BLUE:
			_draw_polygon_rotated(center, radius * 0.72, 4, PI * 0.25, ink)
			_draw_polygon_rotated(center, radius * 0.6, 4, PI * 0.25, fill)
		GridManager.PieceType.GREEN:
			_draw_polygon_centered(center, radius * 0.78, 3, ink)
			_draw_polygon_centered(center, radius * 0.62, 3, fill)
		GridManager.PieceType.YELLOW:
			_draw_polygon_centered(center, radius * 0.76, 6, ink)
			_draw_polygon_centered(center, radius * 0.62, 6, fill)
		GridManager.PieceType.PURPLE:
			_draw_polygon_rotated(center, radius * 0.8, 4, 0.0, ink)
			_draw_polygon_rotated(center, radius * 0.68, 4, 0.0, fill)
		GridManager.PieceType.ORANGE:
			draw_circle(center, radius * 0.78, ink)
			draw_circle(center, radius * 0.56, fill)
			draw_circle(center, radius * 0.32, Color(0.05, 0.04, 0.1, 1.0))
		_:
			_draw_polygon_centered(center, radius * 0.82, 8, ink)
			_draw_polygon_centered(center, radius * 0.66, 8, fill)
			draw_circle(center, radius * 0.24, Color(0.98, 0.95, 1.0, 0.9))


func _draw_polygon_centered(center: Vector2, radius: float, sides: int, color: Color) -> void:
	_draw_polygon_rotated(center, radius, sides, -PI * 0.5, color)


func _draw_polygon_rotated(
	center: Vector2,
	radius: float,
	sides: int,
	start_angle: float,
	color: Color
) -> void:
	var points := PackedVector2Array()
	for index in sides:
		var angle := start_angle + TAU * float(index) / float(sides)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, color)
