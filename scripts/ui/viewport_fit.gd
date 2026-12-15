class_name ViewportFit
extends Node

var _panel: Control
var _margin := 16.0
var _last_available := Vector2(-1.0, -1.0)
var _last_needed := Vector2(-1.0, -1.0)
var _tween: Tween
var _intro_pending := false
var _intro_wait_frames := 0
var _changed := false


func setup(panel: Control, margin: float) -> void:
	_panel = panel
	_margin = margin
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	if _panel != null and _panel.is_inside_tree():
		var viewport := _panel.get_viewport()
		if viewport != null:
			viewport.size_changed.connect(_on_viewport_resized)


func _ready() -> void:
	if _panel == null:
		return
	if _panel.is_inside_tree():
		var viewport := _panel.get_viewport()
		if viewport != null and not viewport.size_changed.is_connected(_on_viewport_resized):
			viewport.size_changed.connect(_on_viewport_resized)


func _on_viewport_resized() -> void:
	_changed = true


func play_intro() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_intro_pending = true
	_intro_wait_frames = 2
	_changed = true
	_last_available = Vector2(-1.0, -1.0)
	_last_needed = Vector2(-1.0, -1.0)


func apply_now() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	_refresh_fit()
	if not _intro_pending:
		_apply_scale()


func _process(_delta: float) -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	if not _panel.is_visible_in_tree():
		return
	_refresh_fit()
	if _intro_pending:
		if _intro_wait_frames > 0:
			_intro_wait_frames -= 1
			_recenter()
			return
		_intro_pending = false
		_start_intro()
		_recenter()
		return
	if _changed:
		_apply_scale()
	_recenter()


func _refresh_fit() -> void:
	var base := Vector2.ZERO
	var base_value: Variant = _panel.get_meta("viewport_fit_base", Vector2.ZERO)
	if base_value is Vector2:
		base = base_value
	var viewport := _panel.get_viewport()
	if viewport == null:
		return
	var screen := viewport.get_visible_rect().size
	if screen.x <= 0.0 or screen.y <= 0.0:
		return
	var available := Vector2(
		maxf(screen.x - _margin * 2.0, 1.0),
		maxf(screen.y - _margin * 2.0, 1.0)
	)
	var target_width := base.x
	if not is_equal_approx(_panel.custom_minimum_size.x, target_width):
		_panel.custom_minimum_size.x = target_width
	var needed := _panel.get_combined_minimum_size().max(_panel.size)
	if needed.x <= 0.0 or needed.y <= 0.0:
		return
	if available != _last_available or needed != _last_needed:
		_last_available = available
		_last_needed = needed
		var fit_scale := minf(1.0, minf(available.x / needed.x, available.y / needed.y))
		_panel.set_meta("viewport_fit_scale", fit_scale)
		if _intro_pending:
			_panel.pivot_offset = _panel.size * 0.5
			_panel.scale = Vector2.ONE * fit_scale
		else:
			_changed = true


func _start_intro() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var fit_scale := float(_panel.get_meta("viewport_fit_scale", 1.0))
	_panel.pivot_offset = _panel.size * 0.5
	_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_panel.scale = Vector2.ONE * (fit_scale * 0.94)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_panel, "modulate", Color.WHITE, 0.22) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(_panel, "scale", Vector2.ONE * fit_scale, 0.3) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)
	_changed = false


func _apply_scale() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var fit_scale := float(_panel.get_meta("viewport_fit_scale", 1.0))
	_panel.pivot_offset = _panel.size * 0.5
	var target_scale := Vector2.ONE * fit_scale
	if _panel.scale != target_scale:
		_panel.scale = target_scale
	_recenter()
	_changed = false


func _recenter() -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	# A CenterContainer may itself exceed the viewport when its child has a large
	# minimum size. Its center is then off-screen. Fit against the actual viewport.
	var viewport_rect := _panel.get_viewport().get_visible_rect()
	var viewport_center := viewport_rect.get_center()
	if str(_panel.get_meta("viewport_fit_align", "center")) == "bottom":
		viewport_center.y = viewport_rect.end.y - _margin - _panel.get_global_rect().size.y * 0.5
	var panel_center := _panel.get_global_rect().get_center()
	var offset := viewport_center - panel_center
	if offset.length() > 0.1:
		_panel.global_position += offset
