class_name ImpactFx
extends Node2D

## One short, directional impact. A clear center survives even at high combo depth.
var links := PackedVector2Array()
var tint := Color.WHITE
var strength := 1.0
var age := 0.0
var duration := 0.38

func _ready() -> void:
	z_index = 1

func _process(delta: float) -> void:
	age += delta
	if age >= duration:
		queue_free()
	queue_redraw()

func _draw() -> void:
	var t := clampf(age / duration, 0.0, 1.0)
	var fade := pow(1.0 - t, 2.0)
	if not links.is_empty():
		for index in range(0, links.size() - 1, 2):
			var start := links[index]
			var end := start.lerp(links[index + 1], minf(t * 7.0, 1.0))
			draw_line(start, end, Color(tint, fade * .25), 18.0 * strength, true)
			draw_line(start, end, Color(tint, fade), 5.0 * strength, true)
			draw_line(start, end, Color(1, 1, 1, fade), 2.0, true)
		return
	var radius := (14.0 + 100.0 * t) * strength
	for index in 12:
		var angle := TAU * float(index) / 12.0
		var direction := Vector2.from_angle(angle)
		var tangent := direction.orthogonal()
		var reach := radius * (1.0 if index % 3 == 0 else .65)
		var tip := direction * reach
		var base := direction * reach * .48
		var width := (3.0 + strength * 2.0) * (1.0 - t)
		draw_colored_polygon(PackedVector2Array([tip, base + tangent * width, base - tangent * width]), Color(tint, fade))
	if t < .3:
		var flash := 1.0 - t / .3
		draw_line(Vector2(-28, 0) * strength, Vector2(28, 0) * strength, Color(1, 1, 1, flash), 3.0)
		draw_line(Vector2(0, -18) * strength, Vector2(0, 18) * strength, Color(tint, flash), 2.0)
