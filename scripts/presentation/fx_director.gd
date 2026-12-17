class_name FxDirector
extends CanvasLayer

const PARTICLE_LIFETIME := 0.5
const SPARKLE_LIFETIME := 0.34
const MAX_PARTICLES_PER_BURST := 64
const PARTICLE_POOL_START := 48
const LABEL_POOL_START := 16
const CASCADE_PALETTE: Array[Color] = [
	Color(1.0, 0.45, 0.9, 1.0),
	Color(0.45, 0.86, 1.0, 1.0),
	Color(1.0, 0.88, 0.35, 1.0),
	Color(0.62, 1.0, 0.66, 1.0),
	Color(1.0, 0.56, 0.24, 1.0),
	Color(0.96, 0.96, 1.0, 1.0),
]

var _camera: Camera3D
var _square_texture: ImageTexture
var _burst_ramp: Gradient
var _sparkle_ramp: Gradient
var _particle_pool: Array[CPUParticles2D] = []
var _active_particles: Array[Dictionary] = []
var _impact_count := 0
var _banner: Label
var _banner_tween: Tween
var _label_pool: Array[Label] = []
var _intensity := 1.0


func set_intensity(value: float) -> void:
	_intensity = clampf(value, 0.0, 2.0)


func _ready() -> void:
	layer = 2
	_square_texture = _make_square_texture()
	_burst_ramp = _make_ramp(
		PackedFloat32Array([0.0, 0.68, 1.0]),
		PackedColorArray([
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 1.0, 1.0, 0.0),
		])
	)
	_sparkle_ramp = _make_ramp(
		PackedFloat32Array([0.0, 0.55, 1.0]),
		PackedColorArray([
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 1.0, 1.0, 0.9),
			Color(1.0, 1.0, 1.0, 0.0),
		])
	)
	for pool_index in PARTICLE_POOL_START:
		_particle_pool.append(_create_particle())
	for label_index in LABEL_POOL_START:
		_label_pool.append(_create_float_label())
	_warmup_particles()


func _make_ramp(offsets: PackedFloat32Array, colors: PackedColorArray) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = offsets
	ramp.colors = colors
	return ramp


func _process(_delta: float) -> void:
	if not _active_particles.is_empty():
		var now := Time.get_ticks_msec()
		var still_active: Array[Dictionary] = []
		for entry in _active_particles:
			var particles_value: Variant = entry.get("node", null)
			if not particles_value is CPUParticles2D:
				continue
			var particles: CPUParticles2D = particles_value
			if now >= int(entry.get("expires_at", 0)):
				particles.emitting = false
				particles.visible = false
				_particle_pool.append(particles)
			else:
				still_active.append(entry)
		_active_particles = still_active


func _create_particle() -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.position = Vector2(-1000.0, -1000.0)
	particles.texture = _square_texture
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	particles.emitting = false
	particles.one_shot = true
	particles.visible = false
	add_child(particles)
	return particles


func _acquire_particle() -> CPUParticles2D:
	var particles: CPUParticles2D
	if _particle_pool.is_empty():
		particles = _create_particle()
	else:
		particles = _particle_pool.pop_back()
	particles.visible = true
	return particles


func _launch_particle(particles: CPUParticles2D, lifetime: float) -> void:
	particles.emitting = true
	particles.restart()
	_active_particles.append({
		"node": particles,
		"expires_at": Time.get_ticks_msec() + int((lifetime + 0.25) * 1000.0),
	})


func _warmup_particles() -> void:
	var particles := _create_particle()
	particles.position = Vector2(-1000.0, -1000.0)
	particles.visible = true
	particles.amount = 2
	particles.lifetime = 0.05
	particles.explosiveness = 1.0
	particles.restart()
	particles.emitting = true
	get_tree().create_timer(0.2).timeout.connect(particles.queue_free)


func bind(camera: Camera3D) -> void:
	_camera = camera


func spawn_cascade_wave(world_position: Vector3, depth: int, primary_color: Color) -> void:
	if _camera == null:
		return
	var level := clampi(depth, 1, 8)
	spawn_ring_burst(world_position + Vector3.UP * .45, primary_color, mini(2 + level / 2, 4), 1.25 + .16 * level)
	spawn_sparkle(world_position, Color(1.0, .88, .5), 5 + level, 1.3 + .08 * level)


func spawn_ring_burst(world_position: Vector3, color: Color, count: int = 3, base_scale: float = 1.4) -> void:
	var impact := _create_impact(world_position, color, base_scale)
	if impact == null: return
	impact.ring_count = clampi(count, 1, 4)
	impact.duration = .55 + .07 * impact.ring_count


func _create_impact(world_position: Vector3, color: Color, strength: float) -> ImpactFx:
	if _camera == null or _intensity <= .01 or _impact_count >= 18:
		return null
	var impact := ImpactFx.new()
	impact.position = _camera.unproject_position(world_position)
	impact.tint = color.lightened(.12)
	impact.strength = strength * minf(_intensity, 1.4)
	add_child(impact)
	_impact_count += 1
	impact.tree_exited.connect(func() -> void: _impact_count -= 1)
	return impact


func spawn_impact(world_position: Vector3, color: Color, strength: float = 1.0) -> void:
	_create_impact(world_position, color, strength)


func spawn_links(world_points: Array[Vector3], color: Color, strength: float = 1.0) -> void:
	if _camera == null or _intensity <= .01 or _impact_count >= 18: return
	var impact := ImpactFx.new()
	for point in world_points:
		impact.links.append(_camera.unproject_position(point))
	impact.tint = color.lightened(.15)
	impact.strength = strength * minf(_intensity, 1.4)
	impact.duration = .3
	add_child(impact)
	_impact_count += 1
	impact.tree_exited.connect(func() -> void: _impact_count -= 1)


func spawn_burst(world_position: Vector3, color: Color, strength: float = 1.0) -> void:
	if _camera == null or _intensity <= .01 or _active_particles.size() >= 24:
		return
	var particles := _acquire_particle()
	particles.position = _camera.unproject_position(world_position)
	particles.preprocess = 0.06
	particles.explosiveness = 1.0
	particles.amount = clampi(roundi(16.0 * strength * _intensity), 1 if _intensity <= 0.05 else 6, MAX_PARTICLES_PER_BURST)
	particles.lifetime = PARTICLE_LIFETIME
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.gravity = Vector2(0.0, 940.0)
	particles.initial_velocity_min = 250.0
	particles.initial_velocity_max = 610.0 * sqrt(maxf(strength, .1))
	particles.angular_velocity_min = -720.0
	particles.angular_velocity_max = 720.0
	particles.damping_min = 140.0
	particles.damping_max = 250.0
	particles.scale_amount_min = 0.75
	particles.scale_amount_max = 1.5
	particles.color = color
	particles.color_ramp = _burst_ramp
	_launch_particle(particles, PARTICLE_LIFETIME)


func spawn_sparkle(
	world_position: Vector3,
	color: Color,
	count: int = 3,
	strength: float = 1.0
) -> void:
	if _camera == null or _intensity <= .01 or _active_particles.size() >= 24:
		return
	var particles := _acquire_particle()
	particles.position = _camera.unproject_position(world_position)
	particles.preprocess = 0.02
	particles.explosiveness = 0.92
	particles.amount = clampi(roundi(2.0 * float(count) * strength * _intensity), 1, 12)
	particles.lifetime = SPARKLE_LIFETIME
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.gravity = Vector2(0.0, 240.0)
	particles.initial_velocity_min = 50.0 * strength
	particles.initial_velocity_max = 185.0 * strength
	particles.angular_velocity_min = -400.0
	particles.angular_velocity_max = 400.0
	particles.damping_min = 100.0
	particles.damping_max = 200.0
	particles.scale_amount_min = 0.45
	particles.scale_amount_max = 0.95
	particles.color = color.lightened(0.35)
	particles.color_ramp = _sparkle_ramp
	_launch_particle(particles, SPARKLE_LIFETIME)


func spawn_ring(world_position: Vector3, color: Color, size_scale: float = 1.0, duration: float = 0.32) -> void:
	var impact := _create_impact(world_position, color, size_scale)
	if impact == null: return
	impact.ring_count = 1
	impact.rings_only = true
	impact.duration = maxf(duration, .08)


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


func _create_float_label() -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.visible = false
	add_child(label)
	return label


func _release_float_label(label: Label) -> void:
	if not is_instance_valid(label):
		return
	label.visible = false
	label.modulate = Color.WHITE
	label.scale = Vector2.ONE
	label.rotation = 0.0
	_label_pool.append(label)


func float_text_screen(
	screen_position: Vector2,
	text: String,
	color: Color,
	font_size: int = 24,
	duration: float = 0.9,
	rise: float = 86.0
) -> void:
	var label: Label
	if _label_pool.is_empty():
		label = _create_float_label()
	else:
		label = _label_pool.pop_back()
	label.text = text
	label.visible = true
	label.modulate = Color.WHITE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.01, 0.06, 1.0))
	label.add_theme_color_override("font_shadow_color", Color(0.02, 0.0, 0.05, 0.65))
	label.add_theme_constant_override("outline_size", maxi(font_size / 3, 6))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 3)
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
	tween.chain().tween_callback(_release_float_label.bind(label))


func show_banner(
	text: String,
	color: Color = Color(1.0, 0.93, 0.15, 1.0),
	font_size: int = 40,
	duration: float = 1.05,
	rise: float = 36.0
) -> void:
	if _banner == null:
		_banner = _create_float_label()
	if _banner_tween != null and _banner_tween.is_valid(): _banner_tween.kill()
	_banner.text = text
	_banner.add_theme_font_size_override("font_size", mini(font_size, 56))
	_banner.add_theme_color_override("font_color", color)
	_banner.add_theme_color_override("font_outline_color", Color(.025, .015, .05))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.reset_size()
	var screen_size := get_viewport().get_visible_rect().size
	var area := HudLayout.board_rect(screen_size)
	# Fit the complete animated banner, including its outline and pop overshoot.
	var available := maxf(area.size.x - 32.0, 1.0)
	var fit := minf(1.0, available / (_banner.size.x * 1.06))
	_banner.add_theme_font_size_override("font_size", maxi(1, floori(mini(font_size, 56) * fit)))
	_banner.reset_size()
	_banner.position = Vector2(area.get_center().x - _banner.size.x * .5, area.position.y + 12.0)
	_banner.pivot_offset = _banner.size * .5
	_banner.scale = Vector2(.8, .8)
	_banner.modulate = Color.WHITE
	_banner.visible = true
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "scale", Vector2.ONE, .16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(duration * .55)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, duration * .3)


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
