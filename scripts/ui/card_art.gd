class_name CardArt
extends Control

var _card_id: StringName = &""
var _piece_type: int = -1
var _tier: int = 0
var _effect_type: StringName = &""
var _accent: Color = Color(1.0, 0.81, 0.46, 1.0)
var _seed: int = 1
var _illustration: Texture2D
var _relic := false


func setup(
	card_id: StringName,
	piece_type: int,
	tier: int,
	effect_type: StringName,
	accent: Color,
	art_height: float = 112.0
) -> CardArt:
	clip_contents = true
	_card_id = card_id
	_relic = RelicEffects.get_relic(card_id) != null
	var art_path := "res://assets/cards/%s.svg" % String(card_id)
	if ResourceLoader.exists(art_path):
		_illustration = load(art_path)
	_piece_type = piece_type
	_tier = tier
	_effect_type = effect_type
	_accent = accent if piece_type < 0 else PieceVisual.color_for(piece_type).lightened(0.12)
	custom_minimum_size = Vector2(0.0, art_height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seed = absi(hash(String(card_id)))
	resized.connect(queue_redraw)
	queue_redraw()
	return self


func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	if _illustration != null:
		var texture_size := _illustration.get_size()
		var fit := minf(size.x / texture_size.x, size.y / texture_size.y)
		var art_size := texture_size * fit
		draw_rect(Rect2(Vector2.ZERO, size), Color("242135"))
		draw_texture_rect(_illustration, Rect2((size - art_size) * 0.5, art_size), false)
		return
	var rect := Rect2(Vector2.ZERO, size)
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var base_color := _base_color()
	_draw_backdrop(rect, base_color, rng)
	_draw_rays(rect, base_color)
	_draw_pattern(rect, base_color, rng)
	_draw_emblem(rect, base_color, rng)
	_draw_sparkles(rect, base_color, rng)
	_draw_frame(rect, base_color)


func _base_color() -> Color:
	if _piece_type == CardResource.ANY_COLOR:
		return Color(0.72, 0.58, 1.0, 1.0)
	if _piece_type >= 0:
		return PieceVisual.color_for(_piece_type)
	return _accent


func _draw_backdrop(rect: Rect2, color: Color, rng: RandomNumberGenerator) -> void:
	var deep := Color(color.r * 0.1, color.g * 0.08, color.b * 0.16, 1.0).lerp(
		Color(0.045, 0.035, 0.105, 1.0),
		0.45
	)
	draw_rect(rect, deep)
	var bands := 10
	for band in bands:
		var t := float(band) / float(bands - 1)
		var band_rect := Rect2(0.0, rect.size.y * t, rect.size.x, rect.size.y / float(bands) + 1.0)
		var mixed := deep.lerp(color * 0.42, 1.0 - absf(t - 0.55) * 1.35)
		mixed.a = 1.0
		draw_rect(band_rect, mixed)
	var shift := rng.randf_range(-0.16, 0.16)
	var blob_center := Vector2(rect.size.x * (0.5 + shift), rect.size.y * 0.44)
	draw_circle(blob_center, rect.size.y * 0.46, Color(color.r, color.g, color.b, 0.22))
	draw_circle(blob_center, rect.size.y * 0.28, Color(color.r, color.g, color.b, 0.18))


func _draw_rays(rect: Rect2, color: Color) -> void:
	var center := Vector2(rect.size.x * 0.5, rect.size.y * 0.46)
	var ray_count := 10 + _tier * 3
	var length := maxf(rect.size.x, rect.size.y) * 0.9
	for index in ray_count:
		var angle := TAU * float(index) / float(ray_count) + float(_seed % 13) * 0.08
		var alpha := 0.06 + 0.03 * float(index % 3)
		var dir := Vector2(cos(angle), sin(angle))
		var side := Vector2(-dir.y, dir.x)
		var width := length * 0.04
		draw_colored_polygon(PackedVector2Array([
			center,
			center + dir * length + side * width,
			center + dir * length - side * width,
		]), Color(color.r, color.g, color.b, alpha))


func _draw_pattern(rect: Rect2, color: Color, rng: RandomNumberGenerator) -> void:
	var variant := absi(_seed) % 4
	match variant:
		0:
			var spacing := 16.0 + float(absi(_seed) % 7)
			var x := spacing * 0.5
			while x < rect.size.x:
				draw_line(Vector2(x, 0.0), Vector2(x, rect.size.y), Color(1.0, 1.0, 1.0, 0.045), 1.0)
				x += spacing
		1:
			var y := 12.0
			while y < rect.size.y:
				draw_line(
					Vector2(0.0, y),
					Vector2(rect.size.x, y + rng.randf_range(-4.0, 4.0)),
					Color(color.r, color.g, color.b, 0.12),
					1.0
				)
				y += 14.0
		2:
			for index in 5:
				var radius := minf(rect.size.x, rect.size.y) * (0.12 + 0.09 * float(index))
				draw_arc(
					Vector2(rect.size.x * 0.5, rect.size.y * 0.5),
					radius,
					0.0,
					TAU,
					28,
					Color(color.r, color.g, color.b, 0.15),
					1.0,
					true
				)
		3:
			for index in 7:
				var px := rng.randf_range(0.0, rect.size.x)
				var py := rng.randf_range(0.0, rect.size.y)
				var point_size := rng.randf_range(1.0, 2.5)
				draw_circle(Vector2(px, py), point_size, Color(1.0, 1.0, 1.0, 0.28))


func _draw_emblem(rect: Rect2, color: Color, rng: RandomNumberGenerator) -> void:
	var center := Vector2(rect.size.x * 0.5, rect.size.y * 0.48)
	var radius := minf(rect.size.x, rect.size.y) * 0.3
	var ink := Color(0.02, 0.012, 0.05, 0.92)
	draw_circle(center + Vector2(2.0, 3.0), radius * 1.16, Color(0.0, 0.0, 0.02, 0.42))
	draw_circle(center, radius * 1.08, Color(color.r * 0.25, color.g * 0.25, color.b * 0.3, 0.62))
	draw_arc(center, radius * 1.08, 0.0, TAU, 32, color.lightened(0.2), 1.6, true)
	if _relic:
		_draw_relic(center, radius, color)
		return
	_draw_piece_shape(center, radius * 0.78, color, ink)
	_draw_effect_motif(center, radius * 0.95, color, rng)


func _draw_piece_shape(center: Vector2, radius: float, color: Color, ink: Color) -> void:
	draw_circle(center, radius * 0.84, ink)
	match _piece_type:
		GridManager.PieceType.RED:
			draw_circle(center, radius * 0.7, color)
			draw_circle(center + Vector2(-radius * 0.2, -radius * 0.22), radius * 0.22, color.lightened(0.5))
		GridManager.PieceType.BLUE:
			_draw_polygon(center, radius * 0.68, 4, PI * 0.25, color)
		GridManager.PieceType.GREEN:
			_draw_polygon(center, radius * 0.66, 3, -PI * 0.5, color)
		GridManager.PieceType.YELLOW:
			_draw_polygon(center, radius * 0.68, 6, -PI * 0.5, color)
		GridManager.PieceType.PURPLE:
			_draw_polygon(center, radius * 0.7, 4, 0.0, color)
		GridManager.PieceType.ORANGE:
			draw_circle(center, radius * 0.68, color)
			draw_circle(center, radius * 0.34, Color(0.05, 0.04, 0.1, 1.0))
		CardResource.ANY_COLOR:
			for index in 6:
				var arc_color := ColorText.RAINBOW_COLORS[index % ColorText.RAINBOW_COLORS.size()]
				var start := float(index) * TAU / 6.0
				draw_arc(center, radius * 0.56, start, start + TAU / 6.0, 8, arc_color, radius * 0.2, true)
			draw_circle(center, radius * 0.2, Color(0.98, 0.96, 1.0, 0.95))
		_:
			_draw_polygon(center, radius * 0.66, 8, -PI * 0.5, color)
			draw_circle(center, radius * 0.22, Color(0.98, 0.96, 1.0, 0.92))


func _draw_effect_motif(center: Vector2, radius: float, color: Color, rng: RandomNumberGenerator) -> void:
	var bright := color.lightened(0.42)
	match _effect_type:
		&"freeze_random":
			for index in 6:
				var angle := float(index) * PI / 3.0
				var dir := Vector2(cos(angle), sin(angle))
				draw_line(
					center + dir * radius * 1.22,
					center + dir * radius * 1.52,
					bright,
					2.0,
					true
				)
				draw_line(
					center + dir * radius * 1.44,
					center + dir * radius * 1.44 + dir.rotated(PI * 0.5) * 3.0,
					bright,
					1.5,
					true
				)
		&"spawn_pieces":
			for index in 4:
				var angle := float(index) * TAU / 4.0 + PI * 0.25 + rng.randf_range(-0.2, 0.2)
				var point := center + Vector2(cos(angle), sin(angle)) * radius * 1.42
				draw_circle(point, 3.2, bright)
				draw_line(center + Vector2(cos(angle), sin(angle)) * radius * 1.1, point, bright, 1.5, true)
		&"restore_charge":
			var bolt := PackedVector2Array([
				center + Vector2(radius * 0.3, -radius * 1.55),
				center + Vector2(-radius * 0.28, -radius * 1.12),
				center + Vector2(radius * 0.16, -radius * 1.12),
				center + Vector2(-radius * 0.3, -radius * 0.72),
			])
			draw_polyline(bolt, bright, 2.2, true)
			draw_polyline(PackedVector2Array([
				center + Vector2(radius * 0.3, radius * 1.55),
				center + Vector2(-radius * 0.28, radius * 1.12),
				center + Vector2(radius * 0.16, radius * 1.12),
				center + Vector2(-radius * 0.3, radius * 0.72),
			]), bright, 2.2, true)
		&"remove_random":
			for index in 3:
				var offset := Vector2((float(index) - 1.0) * radius * 0.42, -radius * 1.42)
				draw_line(center + offset, center + offset + Vector2(0.0, radius * 0.26), bright, 2.0, true)
				draw_colored_polygon(PackedVector2Array([
					center + offset + Vector2(0.0, radius * 0.34),
					center + offset + Vector2(-radius * 0.12, radius * 0.16),
					center + offset + Vector2(radius * 0.12, radius * 0.16),
				]), bright)
		&"spawn_gold_cells":
			for index in 3:
				var angle := float(index) * TAU / 3.0 + 0.4
				var point := center + Vector2(cos(angle), sin(angle)) * radius * 1.36
				draw_circle(point, 5.0, Color(1.0, 0.84, 0.36, 0.95))
				draw_arc(point, 5.0, 0.0, TAU, 16, Color(0.45, 0.28, 0.05, 0.9), 1.4, true)
		&"spawn_rainbow_cells", &"activate_all":
			for index in 5:
				var arc_color := ColorText.RAINBOW_COLORS[index % ColorText.RAINBOW_COLORS.size()]
				draw_arc(
					center,
					radius * (1.2 + 0.08 * float(index)),
					PI * 1.08,
					PI * 1.92,
					12,
					arc_color,
					2.0,
					true
				)
		&"spawn_bomb_cells":
			draw_circle(center + Vector2(radius * 1.15, -radius * 0.95), 4.0, Color(1.0, 0.5, 0.35, 0.95))
			draw_line(
				center + Vector2(radius * 0.85, -radius * 0.7),
				center + Vector2(radius * 1.12, -radius * 0.93),
				bright,
				2.0,
				true
			)
		&"spawn_glass_cells":
			for index in 3:
				var point := center + Vector2(
					rng.randf_range(-radius * 1.4, radius * 1.4),
					rng.randf_range(-radius * 1.4, radius * 1.4)
				)
				draw_colored_polygon(PackedVector2Array([
					point + Vector2(0.0, -5.0),
					point + Vector2(4.0, 2.0),
					point + Vector2(-3.0, 4.0),
				]), Color(0.82, 0.95, 1.0, 0.72))
		&"laser_row":
			draw_line(
				Vector2(rect_left(center, radius), center.y),
				Vector2(rect_right(center, radius), center.y),
				bright,
				2.2,
				true
			)
		&"clear_column":
			draw_line(
				Vector2(center.x, center.y - radius * 1.5),
				Vector2(center.x, center.y + radius * 1.5),
				bright,
				2.2,
				true
			)
	var star_count := _tier + 1
	for index in star_count:
		var angle := float(index) * TAU / float(star_count) + 0.7
		var point := center + Vector2(cos(angle), sin(angle)) * radius * 1.64
		_draw_star(point, 3.4, Color(1.0, 0.95, 0.72, 0.9))


func rect_left(center: Vector2, radius: float) -> float:
	return center.x - radius * 1.55


func rect_right(center: Vector2, radius: float) -> float:
	return center.x + radius * 1.55


func _draw_sparkles(rect: Rect2, color: Color, rng: RandomNumberGenerator) -> void:
	var count := 4 + _tier * 3
	for index in count:
		var point := Vector2(
			rng.randf_range(6.0, rect.size.x - 6.0),
			rng.randf_range(6.0, rect.size.y - 6.0)
		)
		var spark_size := rng.randf_range(1.2, 2.6 + float(_tier) * 0.6)
		draw_circle(point, spark_size, Color(1.0, 1.0, 1.0, 0.6))
		if index % 3 == 0:
			draw_line(
				point - Vector2(spark_size * 2.2, 0.0),
				point + Vector2(spark_size * 2.2, 0.0),
				Color(1.0, 1.0, 1.0, 0.35),
				1.0
			)
			draw_line(
				point - Vector2(0.0, spark_size * 2.2),
				point + Vector2(0.0, spark_size * 2.2),
				Color(1.0, 1.0, 1.0, 0.35),
				1.0
			)


func _draw_frame(rect: Rect2, color: Color) -> void:
	draw_rect(rect, Color(color.r, color.g, color.b, 0.55), false, 1.5)
	var ornament_color := Color(color.r, color.g, color.b, 0.85)
	var corner := 10.0
	draw_line(Vector2(2.0, 2.0), Vector2(2.0 + corner, 2.0), ornament_color, 2.0)
	draw_line(Vector2(2.0, 2.0), Vector2(2.0, 2.0 + corner), ornament_color, 2.0)
	draw_line(Vector2(rect.size.x - 2.0, 2.0), Vector2(rect.size.x - 2.0 - corner, 2.0), ornament_color, 2.0)
	draw_line(Vector2(rect.size.x - 2.0, 2.0), Vector2(rect.size.x - 2.0, 2.0 + corner), ornament_color, 2.0)
	draw_line(Vector2(2.0, rect.size.y - 2.0), Vector2(2.0 + corner, rect.size.y - 2.0), ornament_color, 2.0)
	draw_line(Vector2(2.0, rect.size.y - 2.0), Vector2(2.0, rect.size.y - 2.0 - corner), ornament_color, 2.0)
	draw_line(Vector2(rect.size.x - 2.0, rect.size.y - 2.0), Vector2(rect.size.x - 2.0 - corner, rect.size.y - 2.0), ornament_color, 2.0)
	draw_line(Vector2(rect.size.x - 2.0, rect.size.y - 2.0), Vector2(rect.size.x - 2.0, rect.size.y - 2.0 - corner), ornament_color, 2.0)


func _draw_star(center: Vector2, radius: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index in 8:
		var angle := float(index) * PI * 0.25
		var length := radius if index % 2 == 0 else radius * 0.42
		points.append(center + Vector2(cos(angle), sin(angle)) * length)
	draw_colored_polygon(points, color)


func _draw_polygon(center: Vector2, radius: float, sides: int, start_angle: float, color: Color) -> void:
	var points := PackedVector2Array()
	for index in sides:
		var angle := start_angle + TAU * float(index) / float(sides)
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(points, color)


func _draw_relic(c: Vector2, r: float, color: Color) -> void:
	var gold := Color("ffe5a0")
	var ink := Color("22213e")
	var id := String(_card_id)
	if id.contains("lens"):
		var tint := Color("ff697c") if id.begins_with("red") else Color("c197ff")
		draw_line(c + Vector2(r * 0.5, r * 0.5), c + Vector2(r, r), gold, r * 0.19, true)
		draw_circle(c, r * 0.79, gold)
		draw_circle(c, r * 0.66, ink)
		draw_circle(c, r * 0.55, tint)
		draw_arc(c, r * 0.42, PI * 1.05, PI * 1.55, 16, Color.WHITE, r * 0.09, true)
	elif id.contains("charge") or id.contains("lever"):
		draw_style_box(UiStyle.make_card_style(gold, 0), Rect2(c - Vector2(r * 0.6, r * 0.82), Vector2(r * 1.2, r * 1.64)))
		draw_rect(Rect2(c + Vector2(-r * 0.25, -r), Vector2(r * 0.5, r * 0.18)), gold)
		var bolt := PackedVector2Array([c + Vector2(r * 0.13, -r * 0.62), c + Vector2(-r * 0.4, r * 0.1), c + Vector2(-r * 0.02, r * 0.1), c + Vector2(-r * 0.13, r * 0.62), c + Vector2(r * 0.4, -r * 0.12), c + Vector2(r * 0.02, -r * 0.12)])
		draw_colored_polygon(bolt, gold)
	elif id.contains("gold") or id.contains("coin") or id == "haggler" or id == "gilded_pocket":
		for i in 3:
			var at := c + Vector2(float(i - 1) * r * 0.48, float(absi(i - 1)) * r * 0.28)
			draw_circle(at + Vector2(0, r * 0.13), r * 0.55, Color("b87540"))
			draw_circle(at, r * 0.55, gold)
			draw_arc(at, r * 0.43, 0, TAU, 32, Color("b87540"), 2, true)
			_draw_star(at, r * 0.22, Color("b87540"))
	elif id.contains("wind") or id == "overtime" or id == "echo_cascade":
		draw_circle(c, r * 0.83, gold)
		draw_circle(c, r * 0.7, ink)
		for i in 12:
			var dir := Vector2.from_angle(float(i) * TAU / 12.0)
			draw_line(c + dir * r * 0.55, c + dir * r * 0.63, gold, 2, true)
		draw_line(c, c + Vector2(0, -r * 0.45), color.lightened(0.5), r * 0.09, true)
		draw_line(c, c + Vector2(r * 0.35, r * 0.16), gold, r * 0.09, true)
	elif id.contains("heart") or id.contains("pulse"):
		var tint := Color("ff7286") if id != "blue_heart" else Color("72d9ff")
		var points := PackedVector2Array()
		for i in 64:
			var t := float(i) * TAU / 64.0
			points.append(c + Vector2(16.0 * pow(sin(t), 3), -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * r / 19.0)
		draw_colored_polygon(points, tint)
		draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, 0), c + Vector2(-r * 0.2, 0), c + Vector2(0, -r * 0.3), c + Vector2(r * 0.2, r * 0.2), c + Vector2(r * 0.3, 0), c + Vector2(r * 0.6, 0)]), gold, 2, true)
	else:
		_draw_polygon(c, r * 0.88, 6, -PI * 0.5, gold)
		_draw_polygon(c, r * 0.74, 6, -PI * 0.5, ink)
		for i in 3:
			var at := c + Vector2.from_angle(-PI * 0.5 + float(i) * TAU / 3.0) * r * 0.35
			var tint := ColorText.RAINBOW_COLORS[(absi(_seed) + i) % ColorText.RAINBOW_COLORS.size()]
			_draw_polygon(at, r * 0.42, 4, 0, tint)
		draw_circle(c, r * 0.12, Color.WHITE)
