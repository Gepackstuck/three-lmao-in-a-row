class_name FxDirector
extends CanvasLayer

const PARTICLE_LIFETIME := 0.55
const MAX_PARTICLES_PER_BURST := 56

var _camera: Camera3D
var _square_texture: ImageTexture


func _ready() -> void:
	layer = 2
	_square_texture = _make_square_texture()


func bind(camera: Camera3D) -> void:
	_camera = camera


func spawn_burst(world_position: Vector3, color: Color, strength: float = 1.0) -> void:
	if _camera == null:
		return
	var screen_position := _camera.unproject_position(world_position)
	var particles := CPUParticles2D.new()
	particles.position = screen_position
	particles.texture = _square_texture
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.emitting = false
	particles.one_shot = true
	particles.preprocess = 0.08
	particles.explosiveness = 1.0
	particles.amount = clampi(roundi(22.0 * strength), 10, MAX_PARTICLES_PER_BURST)
	particles.lifetime = PARTICLE_LIFETIME
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.gravity = Vector2(0.0, 980.0)
	particles.initial_velocity_min = 260.0
	particles.initial_velocity_max = 640.0
	particles.angular_velocity_min = -760.0
	particles.angular_velocity_max = 760.0
	particles.damping_min = 140.0
	particles.damping_max = 260.0
	particles.scale_amount_min = 0.75
	particles.scale_amount_max = 1.55
	particles.color = color
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.68, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	particles.color_ramp = ramp
	add_child(particles)
	particles.emitting = true
	var cleanup_timer := get_tree().create_timer(PARTICLE_LIFETIME + 0.25)
	cleanup_timer.timeout.connect(particles.queue_free)


func spawn_sparkle(
	world_position: Vector3,
	color: Color,
	count: int = 3,
	strength: float = 1.0
) -> void:
	if _camera == null:
		return
	var screen_position := _camera.unproject_position(world_position)
	var particles := CPUParticles2D.new()
	particles.position = screen_position
	particles.texture = _square_texture
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.emitting = false
	particles.one_shot = true
	particles.preprocess = 0.02
	particles.explosiveness = 0.92
	particles.amount = clampi(roundi(3.0 * float(count) * strength), 1, 18)
	particles.lifetime = 0.34
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.gravity = Vector2(0.0, 240.0)
	particles.initial_velocity_min = 50.0 * strength
	particles.initial_velocity_max = 190.0 * strength
	particles.angular_velocity_min = -420.0
	particles.angular_velocity_max = 420.0
	particles.damping_min = 100.0
	particles.damping_max = 200.0
	particles.scale_amount_min = 0.45
	particles.scale_amount_max = 0.95
	particles.color = color.lightened(0.35)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.9),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	particles.color_ramp = ramp
	add_child(particles)
	particles.emitting = true
	var cleanup_timer := get_tree().create_timer(0.34 + 0.2)
	cleanup_timer.timeout.connect(particles.queue_free)


func spawn_ring(world_position: Vector3, color: Color, size_scale: float = 1.0, duration: float = 0.32) -> void:
	if _camera == null:
		return
	var ring := ShockwaveFx.new()
	ring.position = _camera.unproject_position(world_position)
	ring.color = color
	ring.start_radius = 10.0 * size_scale
	ring.end_radius = 92.0 * size_scale
	ring.duration = duration
	ring.line_width = 7.0 * size_scale
	add_child(ring)


func float_text_at_world(
	world_position: Vector3,
	text: String,
	color: Color,
	font_size: int = 24,
	duration: float = 0.9,
	rise: float = 86.0
) -> void:
	if _camera == null:
		return
	float_text_screen(
		_camera.unproject_position(world_position),
		text,
		color,
		font_size,
		duration,
		rise
	)


func float_text_screen(
	screen_position: Vector2,
	text: String,
	color: Color,
	font_size: int = 24,
	duration: float = 0.9,
	rise: float = 86.0
) -> void:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.01, 0.06, 1.0))
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.0, 0.05, 0.65))
	label.add_theme_constant_override("outline_size", maxi(font_size / 3, 6))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 3)
	add_child(label)
	label.reset_size()
	label.pivot_offset = label.size * 0.5
	label.position = screen_position - label.size * 0.5
	label.scale = Vector2(0.15, 0.15)
	label.rotation = randf_range(-0.16, 0.16)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.2) \
		.from(Vector2(0.15, 0.15)) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "rotation", 0.0, 0.28) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", label.position.y - rise, duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, duration * 0.35) \
		.set_delay(duration * 0.65) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)


func show_banner(text: String, color: Color = Color(1.0, 0.93, 0.15, 1.0)) -> void:
	var screen_size := get_viewport().get_visible_rect().size
	float_text_screen(
		Vector2(screen_size.x * 0.5, screen_size.y * 0.3),
		text,
		color,
		40,
		1.05,
		36.0
	)


func fly_chips(world_position: Vector3, color: Color, count: int = 5) -> void:
	if _camera == null:
		return
	var start_position := _camera.unproject_position(world_position)
	var viewport_size := get_viewport().get_visible_rect().size
	var target := Vector2(viewport_size.x * 0.5, viewport_size.y * 0.12)
	for index in count:
		var chip := ColorRect.new()
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.color = color
		chip.size = Vector2(10.0, 10.0)
		var spread := Vector2(randf_range(-26.0, 26.0), randf_range(-16.0, 16.0))
		chip.position = start_position + spread - chip.size * 0.5
		add_child(chip)
		var control := Vector2(
			randf_range(start_position.x, target.x),
			minf(start_position.y, target.y) - randf_range(40.0, 110.0)
		)
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_method(
			_fly_chip_step.bind(chip, chip.position, control, target),
			0.0,
			1.0,
				randf_range(0.38, 0.52)
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(chip, "scale", Vector2(0.35, 0.35), 0.5)
		tween.tween_property(chip, "modulate:a", 0.0, 0.5).set_delay(0.15)
		tween.chain().tween_callback(chip.queue_free)


func _fly_chip_step(
	progress: float,
	chip: ColorRect,
	start: Vector2,
	control: Vector2,
	target: Vector2
) -> void:
	if not is_instance_valid(chip):
		return
	var t := clampf(progress, 0.0, 1.0)
	var inv := 1.0 - t
	chip.position = inv * inv * start + 2.0 * inv * t * control + t * t * target


func _make_square_texture() -> ImageTexture:
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	image.fill_rect(Rect2i(1, 1, 6, 6), Color(1.0, 1.0, 1.0, 1.0))
	return ImageTexture.create_from_image(image)
