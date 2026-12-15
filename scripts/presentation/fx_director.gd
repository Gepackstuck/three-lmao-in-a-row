class_name FxDirector
extends CanvasLayer

const PARTICLE_LIFETIME := 0.5
const SPARKLE_LIFETIME := 0.34
const MAX_PARTICLES_PER_BURST := 64
const PARTICLE_POOL_START := 48
const RING_POOL_START := 24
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
var _ring_pool: Array[ShockwaveFx] = []
var _active_rings: Array[ShockwaveFx] = []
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
	for ring_index in RING_POOL_START:
		_ring_pool.append(_create_ring())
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
	if not _active_rings.is_empty():
		var still_active_rings: Array[ShockwaveFx] = []
		for ring in _active_rings:
			if ring.active:
				still_active_rings.append(ring)
			else:
				ring.stop()
				_ring_pool.append(ring)
		_active_rings = still_active_rings


func _create_ring() -> ShockwaveFx:
	var ring := ShockwaveFx.new()
	add_child(ring)
	ring.stop()
	return ring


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
	var level := clampi(depth - 1, 1, 8)
	var ring_count := mini(2 + level, 7)
	var center := Vector3(world_position.x, 0.55, world_position.z)
	for ring_index in ring_count:
		var color := CASCADE_PALETTE[ring_index % CASCADE_PALETTE.size()]
		if ring_index == 0:
			color = primary_color
		var ring_scale := 1.7 + 0.38 * float(level) + 0.25 * float(ring_index)
		spawn_ring(center + Vector3.UP * (0.12 * float(ring_index)), color, ring_scale, 0.38 + 0.06 * float(ring_index))
	var burst_count := mini(2 + level, 8)
	for burst_index in burst_count:
		var angle := TAU * float(burst_index) / float(burst_count) + randf_range(-0.25, 0.25)
		var radius := 1.1 + 0.3 * float(level)
		var burst_position := world_position + Vector3(
			cos(angle) * radius,
			0.25 + randf_range(0.0, 0.55),
			sin(angle) * radius
		)
		var burst_color := CASCADE_PALETTE[burst_index % CASCADE_PALETTE.size()]
		spawn_burst(burst_position, burst_color, 0.9 + 0.16 * float(level))
		spawn_sparkle(burst_position, Color(1.0, 1.0, 1.0, 1.0), 3 + level, 1.05 + 0.08 * float(level))
	spawn_burst(world_position + Vector3.UP * 0.45, Color(1.0, 0.94, 0.58, 1.0), 1.35 + 0.22 * float(level))
	spawn_sparkle(world_position + Vector3.UP * 0.55, primary_color, 5 + level, 1.25)


func spawn_ring_burst(world_position: Vector3, color: Color, count: int = 3, base_scale: float = 1.4) -> void:
	if _camera == null:
		return
	for ring_index in maxi(count, 1):
		var ring_color := color
		if ring_index > 0:
			ring_color = CASCADE_PALETTE[(ring_index + 1) % CASCADE_PALETTE.size()]
		spawn_ring(
			world_position + Vector3.UP * (0.08 * float(ring_index)),
			ring_color,
			base_scale + 0.32 * float(ring_index),
			0.28 + 0.08 * float(ring_index)
		)


func spawn_burst(world_position: Vector3, color: Color, strength: float = 1.0) -> void:
	if _camera == null:
		return
	var particles := _acquire_particle()
	particles.position = _camera.unproject_position(world_position)
	particles.preprocess = 0.06
	particles.explosiveness = 1.0
	particles.amount = clampi(roundi(14.0 * strength * _intensity), 1 if _intensity <= 0.05 else 6, MAX_PARTICLES_PER_BURST)
	particles.lifetime = PARTICLE_LIFETIME
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.gravity = Vector2(0.0, 940.0)
	particles.initial_velocity_min = 250.0
	particles.initial_velocity_max = 610.0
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
	if _camera == null:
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
	if _camera == null:
		return
	var ring: ShockwaveFx
	if _ring_pool.is_empty():
		ring = _create_ring()
	else:
		ring = _ring_pool.pop_back()
	ring.start(_camera.unproject_position(world_position), color, size_scale, duration)
	_active_rings.append(ring)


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
	var screen_size := get_viewport().get_visible_rect().size
	float_text_screen(
		Vector2(screen_size.x * 0.5, screen_size.y * 0.3),
		text,
		color,
		font_size,
		duration,
		rise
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
