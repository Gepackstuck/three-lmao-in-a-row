class_name Hud
extends CanvasLayer

signal rotate_gravity_requested
signal shard_activate_requested(shard_id: StringName)
signal shard_stack_requested
signal journal_requested
signal undo_requested
signal tutorial_requested

const TOAST_HOLD_SECONDS := 1.9
const TOAST_FADE_SECONDS := 0.35
const CHARGES_EMPTY_COLOR := Color(1.0, 0.4, 0.45)
const CHARGES_DEFAULT_COLOR := Color(0.97, 0.78, 0.42)
const COLOR_CYAN := Color(0.48, 0.82, 1.0, 1.0)
const COLOR_PINK := Color(1.0, 0.46, 0.8, 1.0)
const COLOR_YELLOW := Color(0.97, 0.78, 0.42, 1.0)
const COLOR_WHITE := Color(0.94, 0.92, 1.0, 1.0)
const COLOR_MUTED := Color(0.62, 0.59, 0.8, 1.0)
const COLOR_GREEN := Color(0.58, 0.92, 0.64, 1.0)
const COLOR_RED := Color(1.0, 0.42, 0.47, 1.0)

@onready var _gravity_indicator: GravityIndicator = %GravityIndicator
@onready var _direction_label: Label = %DirectionLabel
@onready var _charges_label: Label = %ChargesLabel
@onready var _rotate_button: Button = %RotateButton
@onready var _toast: Label = %Toast

var _toast_tween: Tween
var _run_panel: PanelContainer
var _hp_label: Label
var _gold_label: Label
var _floor_label: Label
var _score_label: Label
var _turns_label: Label
var _timer_label: Label
var _shard_panel: PanelContainer
var _shard_list: VBoxContainer
var _active_shard_list: VBoxContainer
var _stack_button: Button
var _side_panel: PanelContainer
var _relic_label: Label
var _journal_button: Button
var _undo_button: Button
var _tutorial_button: Button


func _ready() -> void:
	_rotate_button.pressed.connect(_on_rotate_button_pressed)
	_toast.visible = false
	_toast.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var toast_style := _make_panel_style(COLOR_YELLOW, 10, 10)
	toast_style.bg_color = Color(0.075, 0.03, 0.16, 0.97)
	_toast.add_theme_stylebox_override("normal", toast_style)
	_build_extra_panels()


func update_gravity(
	direction: GravityController.Direction,
	charges: int,
	max_charges: int,
	is_resolving: bool,
	free_rotation: bool = false
) -> void:
	_gravity_indicator.set_direction(direction)
	_direction_label.text = _direction_name(direction)
	if free_rotation:
		_charges_label.text = "ЗАРЯДЫ: ХАЛЯВА"
		_charges_label.add_theme_color_override("font_color", COLOR_GREEN)
		_rotate_button.disabled = is_resolving
		_rotate_button.tooltip_text = "Свободный рычаг: заряды не тратятся"
		return
	_charges_label.text = "ЗАРЯДЫ: %d / %d" % [charges, max_charges]
	_rotate_button.disabled = is_resolving or charges <= 0
	if charges <= 0:
		_charges_label.add_theme_color_override("font_color", CHARGES_EMPTY_COLOR)
		_rotate_button.tooltip_text = "Заряды рычага закончились"
	elif is_resolving:
		_charges_label.add_theme_color_override("font_color", CHARGES_DEFAULT_COLOR)
		_rotate_button.tooltip_text = "Дождитесь завершения каскада"
	else:
		_charges_label.add_theme_color_override("font_color", CHARGES_DEFAULT_COLOR)
		_rotate_button.tooltip_text = "Повернуть гравитацию на 90 градусов по часовой стрелке"


func update_run(
	run_state: RunState,
	floor_number: int,
	max_floors: int,
	floor_type_label: String
) -> void:
	if _run_panel == null or run_state == null:
		return
	_hp_label.text = "HP %d/%d" % [run_state.hp, run_state.max_hp]
	_hp_label.add_theme_color_override("font_color", Color(0.92, 0.76, 0.86, 1.0) if run_state.hp > run_state.max_hp / 3 else COLOR_RED)
	_gold_label.text = "ЗОЛОТО %d" % run_state.gold
	_floor_label.text = "ЭТАЖ %d/%d %s" % [floor_number, max_floors, floor_type_label]


func update_score(score: int, target_score: int) -> void:
	if _score_label == null:
		return
	_score_label.text = "ОЧКИ %d/%d" % [score, target_score]
	_score_label.add_theme_color_override("font_color", COLOR_YELLOW)
	if score >= target_score:
		_score_label.add_theme_color_override("font_color", COLOR_GREEN)


func update_turns(turns_used: int, turn_limit: int) -> void:
	if _turns_label == null:
		return
	_turns_label.text = "ХОДЫ %d/%d" % [turns_used, turn_limit]
	_turns_label.add_theme_color_override("font_color", COLOR_WHITE if turns_used <= turn_limit else COLOR_RED)


func update_timer(seconds_left: float, running: bool) -> void:
	if _timer_label == null:
		return
	_timer_label.text = "ВРЕМЯ %.1f" % maxf(seconds_left, 0.0)
	if seconds_left <= 5.0 and running:
		_timer_label.add_theme_color_override("font_color", COLOR_RED)
	else:
		_timer_label.add_theme_color_override("font_color", COLOR_CYAN)
	_timer_label.modulate.a = 1.0 if running else 0.55


func update_relics(relic_names: Array[String]) -> void:
	if _relic_label == null:
		return
	if relic_names.is_empty():
		_relic_label.text = "ПОКА НИЧЕГО"
		_relic_label.add_theme_color_override("font_color", COLOR_MUTED)
		return
	_relic_label.text = ", ".join(relic_names)
	_relic_label.add_theme_color_override("font_color", COLOR_WHITE)


func update_shards(
	available: Array[Dictionary],
	active: Array[Dictionary],
	interactive: bool
) -> void:
	if _shard_list == null:
		return
	for child in _shard_list.get_children():
		_shard_list.remove_child(child)
		child.queue_free()
	for child in _active_shard_list.get_children():
		_active_shard_list.remove_child(child)
		child.queue_free()
	for entry in available:
		var shard_id := StringName(str(entry.get("id", "")))
		var button := _make_small_button()
		button.text = "%s (%d)" % [str(entry.get("name", "")).to_upper(), int(entry.get("turns", 1))]
		button.tooltip_text = str(entry.get("description", ""))
		button.disabled = not interactive
		button.pressed.connect(_on_shard_button_pressed.bind(shard_id))
		_shard_list.add_child(button)
	if available.is_empty():
		var empty_label := _make_label("НЕТ ОСКОЛКОВ", 16, COLOR_MUTED)
		_shard_list.add_child(empty_label)
	if _stack_button != null:
		_stack_button.disabled = not interactive or available.size() < 2
	for entry in active:
		var text := "%s x%d" % [str(entry.get("name", "")).to_upper(), int(entry.get("remaining", 0))]
		_active_shard_list.add_child(_make_label(text, 16, COLOR_YELLOW))
	if active.is_empty():
		_active_shard_list.add_child(_make_label("-", 16, COLOR_MUTED))


func update_undo_enabled(enabled: bool) -> void:
	if _undo_button != null:
		_undo_button.disabled = not enabled


func show_message(text: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.text = text.to_upper()
	_toast.add_theme_font_size_override("font_size", 16 if text.length() > 30 else 24)
	_toast.visible = true
	_toast.modulate = Color.WHITE
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_HOLD_SECONDS)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, TOAST_FADE_SECONDS) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(_hide_toast)


func _on_rotate_button_pressed() -> void:
	rotate_gravity_requested.emit()


func _on_shard_button_pressed(shard_id: StringName) -> void:
	shard_activate_requested.emit(shard_id)


func _on_stack_pressed() -> void:
	shard_stack_requested.emit()


func _on_journal_pressed() -> void:
	journal_requested.emit()


func _on_tutorial_pressed() -> void:
	tutorial_requested.emit()


func _on_undo_pressed() -> void:
	undo_requested.emit()


func _hide_toast() -> void:
	_toast.visible = false


func _direction_name(direction: GravityController.Direction) -> String:
	match direction:
		GravityController.Direction.RIGHT:
			return "ВПРАВО"
		GravityController.Direction.UP:
			return "ВВЕРХ"
		GravityController.Direction.LEFT:
			return "ВЛЕВО"
	return "ВНИЗ"


func _build_extra_panels() -> void:
	_run_panel = PanelContainer.new()
	_run_panel.name = "RunPanel"
	_run_panel.anchor_left = 0.5
	_run_panel.anchor_right = 0.5
	_run_panel.offset_left = -252.0
	_run_panel.offset_right = 252.0
	_run_panel.offset_top = 12.0
	_run_panel.offset_bottom = 96.0
	_run_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_YELLOW, 14, 12))
	add_child(_run_panel)
	var run_box := VBoxContainer.new()
	run_box.add_theme_constant_override("separation", 2)
	_run_panel.add_child(run_box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	run_box.add_child(top_row)
	_hp_label = _make_label("HP 30/30", 16, COLOR_RED)
	_gold_label = _make_label("ЗОЛОТО 0", 16, COLOR_YELLOW)
	_floor_label = _make_label("ЭТАЖ 1/10", 16, COLOR_CYAN)
	top_row.add_child(_hp_label)
	top_row.add_child(_gold_label)
	top_row.add_child(_floor_label)
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 14)
	run_box.add_child(bottom_row)
	_score_label = _make_label("ОЧКИ 0/120", 24, COLOR_YELLOW)
	_turns_label = _make_label("ХОДЫ 0/11", 16, COLOR_WHITE)
	_timer_label = _make_label("ВРЕМЯ 15.0", 16, COLOR_CYAN)
	bottom_row.add_child(_score_label)
	bottom_row.add_child(_turns_label)
	bottom_row.add_child(_timer_label)

	_shard_panel = PanelContainer.new()
	_shard_panel.name = "ShardPanel"
	_shard_panel.offset_left = 24.0
	_shard_panel.offset_right = 264.0
	_shard_panel.offset_top = 126.0
	_shard_panel.offset_bottom = 492.0
	_shard_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.9, 0.55, 0.78), 14, 12))
	add_child(_shard_panel)
	var shard_box := VBoxContainer.new()
	shard_box.add_theme_constant_override("separation", 6)
	_shard_panel.add_child(shard_box)
	shard_box.add_child(_make_label("ОСКОЛКИ", 16, Color(0.96, 0.68, 0.86)))
	shard_box.add_child(_make_label("АКТИВИРУЙ ИЛИ СТЕКНИ", 12, COLOR_MUTED))
	var shard_scroll := ScrollContainer.new()
	shard_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shard_scroll.custom_minimum_size = Vector2(0.0, 150.0)
	shard_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shard_box.add_child(shard_scroll)
	_shard_list = VBoxContainer.new()
	_shard_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shard_list.add_theme_constant_override("separation", 4)
	shard_scroll.add_child(_shard_list)
	_stack_button = _make_small_button()
	_stack_button.text = "СТЕК ВСЕ"
	_stack_button.pressed.connect(_on_stack_pressed)
	shard_box.add_child(_stack_button)
	shard_box.add_child(_make_label("АКТИВНЫЕ", 16, COLOR_CYAN))
	_active_shard_list = VBoxContainer.new()
	_active_shard_list.add_theme_constant_override("separation", 2)
	shard_box.add_child(_active_shard_list)

	_side_panel = PanelContainer.new()
	_side_panel.name = "SidePanel"
	_side_panel.anchor_left = 1.0
	_side_panel.anchor_right = 1.0
	_side_panel.offset_left = -264.0
	_side_panel.offset_right = -24.0
	_side_panel.offset_top = 126.0
	_side_panel.offset_bottom = 492.0
	_side_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.48, 0.72, 1.0), 14, 12))
	add_child(_side_panel)
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 6)
	_side_panel.add_child(side_box)
	side_box.add_child(_make_label("РЕЛИКВИИ", 16, COLOR_YELLOW))
	side_box.add_child(_make_label("ПАССИВНЫЕ БОНУСЫ ЗАБЕГА", 12, COLOR_MUTED))
	_relic_label = _make_label("ПОКА НИЧЕГО", 16, COLOR_MUTED)
	_relic_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_relic_label.custom_minimum_size = Vector2(190.0, 0.0)
	side_box.add_child(_relic_label)
	var side_spacer := Control.new()
	side_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_box.add_child(side_spacer)
	_tutorial_button = _make_small_button()
	_tutorial_button.text = "ОБУЧЕНИЕ (H)"
	_tutorial_button.pressed.connect(_on_tutorial_pressed)
	side_box.add_child(_tutorial_button)
	_journal_button = _make_small_button()
	_journal_button.text = "ЖУРНАЛ (J)"
	_journal_button.pressed.connect(_on_journal_pressed)
	side_box.add_child(_journal_button)
	_undo_button = _make_small_button()
	_undo_button.text = "ОТМЕНА (Z)"
	_undo_button.pressed.connect(_on_undo_pressed)
	_undo_button.disabled = true
	side_box.add_child(_undo_button)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_panel_style(border_color: Color, radius: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.058, 0.05, 0.125, 0.95)
	style.border_color = Color(border_color.r, border_color.g, border_color.b, 0.42)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_color = Color(0.0, 0.0, 0.025, 0.62)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 5)
	style.content_margin_left = float(margin)
	style.content_margin_right = float(margin)
	style.content_margin_top = float(margin - 2)
	style.content_margin_bottom = float(margin - 2)
	return style


func _make_small_button() -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0.0, 36.0)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color(0.9, 0.88, 0.98, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.87, 0.58, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.87, 0.58, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.44, 0.41, 0.6, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.085, 0.07, 0.17, 1.0)
	normal.border_color = Color(0.33, 0.29, 0.54, 1.0)
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.corner_radius_top_left = 9
	normal.corner_radius_top_right = 9
	normal.corner_radius_bottom_right = 9
	normal.corner_radius_bottom_left = 9
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover := normal.duplicate()
	hover.bg_color = Color(0.14, 0.115, 0.27, 1.0)
	hover.border_color = Color(0.97, 0.78, 0.42, 0.7)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.06, 0.05, 0.12, 1.0)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.065, 0.058, 0.13, 1.0)
	disabled.border_color = Color(0.2, 0.18, 0.32, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("focus", empty)
	return button
