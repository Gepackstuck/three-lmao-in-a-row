extends Node2D

var accent := Color("8be7ff")
var _phase := 0.0

func _ready() -> void:
	get_parent().resized.connect(queue_redraw)
	z_index = 1

func _process(delta: float) -> void:
	if not get_parent().is_visible_in_tree():
		return
	_phase += delta
	queue_redraw()

func _draw() -> void:
	var bounds: Vector2 = get_parent().size
	if bounds.x < 40 or bounds.y < 40:
		return
	var c := Color(accent, 0.55 + 0.14 * sin(_phase * 1.4))
	var shine := Color(accent.lightened(0.6), 0.8)
	for flip in [false, true]:
		var origin := Vector2(5, 5) if not flip else bounds - Vector2(5, 5)
		var sign_value := 1.0 if not flip else -1.0
		draw_polyline(PackedVector2Array([origin + Vector2(0, 28) * sign_value, origin + Vector2(0, 10) * sign_value, origin + Vector2(10, 0) * sign_value, origin + Vector2(54, 0) * sign_value]), c, 1.2, true)
		draw_line(origin + Vector2(14, 3) * sign_value, origin + Vector2(34, 3) * sign_value, shine, 1.0, true)
	var x := bounds.x * 0.5
	draw_line(Vector2(x - 35, 2), Vector2(x - 8, 2), Color(accent, 0.5), 1.0, true)
	draw_line(Vector2(x + 8, 2), Vector2(x + 35, 2), Color(accent, 0.5), 1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(x, -2), Vector2(x + 4, 2), Vector2(x, 6), Vector2(x - 4, 2)]), shine)
	for i in 3:
		var at := Vector2(bounds.x - 20 - i * 6, 9)
		draw_line(at, at + Vector2(-3, 3), Color(accent, 0.6), 1.0, true)
