class_name ImpactFx
extends Node2D

## A layered detonation: hot core, shock fronts, rotating arcs and ember trails.
## Echoes share one node, so long cascades cannot bypass the director's budget.
var links := PackedVector2Array()
var tint := Color.WHITE
var strength := 1.0
var age := 0.0
var duration := 0.48
var ring_count := 0
var rings_only := false
var phase := 0.0

func _ready() -> void:
	z_index = 1
	phase = randf() * TAU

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
	for echo in ring_count:
		var p := (t - float(echo) * .13) / (1.0 - float(echo) * .13)
		if p < 0.0 or p >= 1.0: continue
		var radius := (9.0 + 145.0 * (1.0 - pow(1.0 - p, 3.0))) * strength
		var alpha := pow(1.0 - p, 1.5)
		var color := tint.lerp(Color(1.0, .8, .35), float(echo) * .18)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color(color, alpha * .12), 16.0 * (1.0 - p) + 2.0, true)
		draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color(color, alpha * .85), 3.5 * (1.0 - p) + .5, true)
		draw_arc(Vector2.ZERO, radius - 2.0, 0, TAU, 96, Color(1, 1, 1, alpha * .75), 1.0, true)
		for segment in 3:
			var angle := phase + float(segment) * TAU / 3.0 + p * (1.5 if echo % 2 == 0 else -1.5)
			draw_arc(Vector2.ZERO, radius * .83, angle, angle + .65, 20, Color(color, alpha), 2.0, true)
	if rings_only: return
	# Unequal rays and drifting comet trails avoid a repeated static sunburst.
	var travel := 1.0 - pow(1.0 - t, 2.5)
	for index in 22:
		var angle := phase + TAU * float(index) / 22.0 + sin(float(index) * 7.1) * .12
		var direction := Vector2.from_angle(angle)
		var tangent := direction.orthogonal()
		var reach := (24.0 + (100.0 + 65.0 * sin(float(index) * 4.7)) * travel) * strength
		var tip := direction * reach + tangent * t * t * 32.0 * strength
		var base := tip - direction * (12.0 + 38.0 * (1.0 - t)) * strength
		var width := (2.0 + strength * 2.0) * (1.0 - t)
		draw_line(base, tip, Color(tint, fade * .2), width * 4.0, true)
		draw_colored_polygon(PackedVector2Array([tip, base + tangent * width, base - tangent * width]), Color(tint, fade))
		draw_line(base.lerp(tip, .6), tip, Color(1, 1, 1, fade), maxf(width * .5, .5), true)
		if index % 3 == 0:
			var sparkle := 5.0 * sin(PI * t) * strength
			draw_line(tip - Vector2(sparkle, 0), tip + Vector2(sparkle, 0), Color(1, 1, 1, fade), 1.5, true)
			draw_line(tip - Vector2(0, sparkle), tip + Vector2(0, sparkle), Color(tint, fade), 1.5, true)
	if t < .45:
		var flash := pow(1.0 - t / .45, 2.0)
		draw_circle(Vector2.ZERO, (12.0 + 28.0 * t) * strength, Color(tint, flash * .3))
		draw_circle(Vector2.ZERO, 9.0 * strength * flash, Color(1, 1, 1, flash))
		draw_line(Vector2(-48, 0) * strength, Vector2(48, 0) * strength, Color(1, 1, 1, flash), 3.0, true)
