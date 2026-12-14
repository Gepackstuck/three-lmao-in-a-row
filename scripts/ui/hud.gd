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
const COLOR_CYAN := Color(0.58, 0.86, 1.0, 1.0)
const COLOR_PINK := Color(1.0, 0.55, 0.84, 1.0)
const COLOR_YELLOW := Color(1.0, 0.81, 0.46, 1.0)
const COLOR_WHITE := Color(0.98, 0.97, 1.0, 1.0)
const COLOR_MUTED := Color(0.78, 0.76, 0.93, 1.0)
const COLOR_GREEN := Color(0.66, 0.96, 0.7, 1.0)
const COLOR_RED := Color(1.0, 0.52, 0.56, 1.0)

@onready var _gravity_indicator: GravityIndicator = %GravityIndicator
@onready var _direction_label: Label = %DirectionLabel
@onready var _charges_label: Label = %ChargesLabel
@onready var _rotate_button: Button = %RotateButton
@onready var _toast: Label = %Toast

var _toast_tween: Tween
var _score_pulse_tween: Tween
var _last_score: int = -1
var _run_panel: PanelContainer
var _hp_label: Label
var _gold_label: Label
var _floor_label: Label
var _score_label: Label
var _turns_label: Label
var _timer_label: Label
var _rules_panel: PanelContainer
var _rules_label: Label
var _shard_panel: PanelContainer
var _shard_list: VBoxContainer
var _active_shard_list: VBoxContainer
var _stack_button: Button
var _side_panel: PanelContainer
var _deck_header_label: Label
var _deck_content: VBoxContainer
var _card_rows: Dictionary = {}
var _card_pulse_tweens: Dictionary = {}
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
	free_rotations: int = 0,
	lever_uses_left: int = 1,
	lever_uses_max: int = 1
) -> void:
	_gravity_indicator.set_direction(direction)
	_direction_label.text = _direction_name(direction)
	var has_free := free_rotations > 0
	var can_pay := charges > 0 or has_free
	_rotate_button.disabled = is_resolving or lever_uses_left <= 0 or not can_pay
	_rotate_button.tooltip_text = _rotate_tooltip(charges, max_charges, free_rotations, is_resolving, lever_uses_left)
	if lever_uses_left <= 0:
		_charges_label.text = "РЫЧАГ: 0 / %d" % lever_uses_max
		_charges_label.add_theme_color_override("font_color", CHARGES_EMPTY_COLOR)
	elif not can_pay:
		_charges_label.text = "НЕТ ЗАРЯДОВ"
		_charges_label.add_theme_color_override("font_color", CHARGES_EMPTY_COLOR)
	elif has_free:
		_charges_label.text = "РЫЧАГ: %d / %d (ХАЛЯВА)" % [lever_uses_left, lever_uses_max]
		_charges_label.add_theme_color_override("font_color", COLOR_GREEN)
	else:
		_charges_label.text = "РЫЧАГ: %d / %d" % [lever_uses_left, lever_uses_max]
		_charges_label.add_theme_color_override("font_color", CHARGES_DEFAULT_COLOR)


func _rotate_tooltip(
	charges: int,
	max_charges: int,
	free_rotations: int,
	is_resolving: bool,
	lever_uses_left: int
) -> String:
	if is_resolving:
		return "Дождитесь завершения каскада"
	if lever_uses_left <= 0:
		return "Рычаг уже использован на этом этаже"
	if charges <= 0 and free_rotations <= 0:
		return "Заряды рычага закончились"
	if free_rotations > 0:
		return "Бесплатных поворотов: %d, заряды не тратятся" % free_rotations
	return "Повернуть гравитацию на 90 градусов. Заряды: %d / %d" % [charges, max_charges]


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
	if score != _last_score:
		_last_score = score
		if _score_pulse_tween != null and _score_pulse_tween.is_valid():
			_score_pulse_tween.kill()
		_score_label.modulate = Color(1.35, 1.25, 0.95, 1.0)
		_score_pulse_tween = create_tween()
		_score_pulse_tween.tween_property(_score_label, "modulate", Color.WHITE, 0.28) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


func update_turns(turns_used: int, turn_limit: int) -> void:
	if _turns_label == null:
		return
	var turns_left := maxi(turn_limit - turns_used, 0)
	_turns_label.text = "ХОДЫ %d/%d" % [turns_left, turn_limit]
	_turns_label.add_theme_color_override("font_color", COLOR_RED if turns_used >= turn_limit else COLOR_WHITE)


func update_timer(seconds_left: float, running: bool) -> void:
	if _timer_label == null:
		return
	_timer_label.text = "ВРЕМЯ %.1f" % maxf(seconds_left, 0.0)
	if seconds_left <= 5.0 and running:
		_timer_label.add_theme_color_override("font_color", COLOR_RED)
	else:
		_timer_label.add_theme_color_override("font_color", COLOR_CYAN)
	_timer_label.modulate.a = 1.0 if running else 0.55


func update_floor_rules(
	modifiers: Array[FloorModifier],
	color_goal_progress: int = 0,
	color_goal_target: int = 0
) -> void:
	if _rules_label == null:
		return
	var lines: Array[String] = []
	for modifier in modifiers:
		var line := "%s: %s" % [modifier.display_name, modifier.description]
		if modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL and color_goal_target > 0:
			line += " (%d/%d)" % [mini(color_goal_progress, color_goal_target), color_goal_target]
		lines.append(line.to_upper())
	if lines.is_empty():
		lines.append("БЕЗ ОСОБЫХ ПРАВИЛ")
	_rules_label.text = "\n".join(lines)


func update_deck(card_ids: Array[StringName], relic_ids: Array[StringName]) -> void:
	if _deck_content == null:
		return
	for child in _deck_content.get_children():
		_deck_content.remove_child(child)
		child.queue_free()
	_card_rows.clear()
	_card_pulse_tweens.clear()
	_deck_header_label.text = "КОЛОДА (%d)" % card_ids.size()
	var order: Array[StringName] = []
	var counts: Dictionary = {}
	for card_id in card_ids:
		if not counts.has(card_id):
			order.append(card_id)
		counts[card_id] = int(counts.get(card_id, 0)) + 1
	for card_id in order:
		var card := CardCatalog.get_card(card_id)
		if card == null:
			continue
		_deck_content.add_child(_build_card_row(card, int(counts[card_id])))
	if order.is_empty():
		_deck_content.add_child(_make_label("КАРТ НЕТ", 15, COLOR_MUTED))
	_deck_content.add_child(_make_label("РЕЛИКВИИ", 16, COLOR_YELLOW))
	if relic_ids.is_empty():
		_deck_content.add_child(_make_label("ПОКА НИЧЕГО", 14, COLOR_MUTED))
	for relic_id in relic_ids:
		var relic := RelicEffects.get_relic(relic_id)
		if relic == null:
			continue
		_deck_content.add_child(_build_relic_row(relic))


func pulse_cards(card_ids: Array[StringName]) -> void:
	for card_id in card_ids:
		if not _card_rows.has(card_id):
			continue
		var row: Control = _card_rows[card_id]
		if not is_instance_valid(row):
			continue
		if _card_pulse_tweens.has(card_id):
			var old_tween: Tween = _card_pulse_tweens[card_id]
			if old_tween != null and old_tween.is_valid():
				old_tween.kill()
		row.modulate = Color(1.65, 1.45, 1.0, 1.0)
		var tween := create_tween()
		tween.tween_interval(0.18)
		tween.tween_property(row, "modulate", Color.WHITE, 0.55) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
		_card_pulse_tweens[card_id] = tween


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
		var free_slots := RuleShardManager.MAX_ACTIVE_SHARDS - active.size()
		_stack_button.disabled = not interactive or available.size() < 2 or free_slots < 2
		if available.size() > free_slots:
			_stack_button.text = "СТЕК %d" % maxi(free_slots, 0)
		else:
			_stack_button.text = "СТЕК ВСЕ"
	for entry in active:
		var text := "%s x%d" % [str(entry.get("name", "")).to_upper(), int(entry.get("remaining", 0))]
		_active_shard_list.add_child(_make_label(text, 16, COLOR_YELLOW))
	if active.is_empty():
		_active_shard_list.add_child(_make_label("-", 16, COLOR_MUTED))


func update_undo_enabled(enabled: bool) -> void:
	if _undo_button != null:
		_undo_button.disabled = not enabled


func show_message(text: String, hold_seconds: float = TOAST_HOLD_SECONDS) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.text = text.to_upper()
	_toast.add_theme_font_size_override("font_size", 16 if text.length() > 36 else 22)
	_toast.visible = true
	_toast.modulate = Color.WHITE
	_toast_tween = create_tween()
	_toast_tween.tween_interval(hold_seconds)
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
	_run_panel.offset_left = -276.0
	_run_panel.offset_right = 276.0
	_run_panel.offset_top = 10.0
	_run_panel.offset_bottom = 104.0
	_run_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_YELLOW, 14, 12))
	add_child(_run_panel)
	var run_box := VBoxContainer.new()
	run_box.add_theme_constant_override("separation", 2)
	_run_panel.add_child(run_box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	run_box.add_child(top_row)
	_hp_label = _make_label("HP 30/30", 18, COLOR_RED)
	_gold_label = _make_label("ЗОЛОТО 0", 18, COLOR_YELLOW)
	_floor_label = _make_label("ЭТАЖ 1/10", 18, COLOR_CYAN)
	top_row.add_child(_hp_label)
	top_row.add_child(_gold_label)
	top_row.add_child(_floor_label)
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 14)
	run_box.add_child(bottom_row)
	_score_label = _make_label("ОЧКИ 0/140", 28, COLOR_YELLOW)
	_turns_label = _make_label("ХОДЫ 4/4", 18, COLOR_WHITE)
	_timer_label = _make_label("ВРЕМЯ 15.0", 18, COLOR_CYAN)
	bottom_row.add_child(_score_label)
	bottom_row.add_child(_turns_label)
	bottom_row.add_child(_timer_label)

	_rules_panel = PanelContainer.new()
	_rules_panel.name = "RulesPanel"
	_rules_panel.offset_left = 24.0
	_rules_panel.offset_right = 288.0
	_rules_panel.offset_top = 122.0
	_rules_panel.offset_bottom = 230.0
	_rules_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_CYAN, 14, 10))
	add_child(_rules_panel)
	var rules_box := VBoxContainer.new()
	rules_box.add_theme_constant_override("separation", 2)
	_rules_panel.add_child(rules_box)
	rules_box.add_child(_make_label("ПРАВИЛА ЭТАЖА", 16, COLOR_CYAN))
	var rules_scroll := ScrollContainer.new()
	rules_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rules_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rules_box.add_child(rules_scroll)
	_rules_label = _make_label("", 13, COLOR_WHITE)
	_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rules_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_scroll.add_child(_rules_label)

	_shard_panel = PanelContainer.new()
	_shard_panel.name = "ShardPanel"
	_shard_panel.offset_left = 24.0
	_shard_panel.offset_right = 288.0
	_shard_panel.offset_top = 242.0
	_shard_panel.offset_bottom = 512.0
	_shard_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.9, 0.55, 0.78), 14, 10))
	add_child(_shard_panel)
	var shard_box := VBoxContainer.new()
	shard_box.add_theme_constant_override("separation", 4)
	_shard_panel.add_child(shard_box)
	shard_box.add_child(_make_label("ОСКОЛКИ", 16, COLOR_PINK))
	var shard_scroll := ScrollContainer.new()
	shard_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shard_scroll.custom_minimum_size = Vector2(0.0, 56.0)
	shard_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shard_box.add_child(shard_scroll)
	_shard_list = VBoxContainer.new()
	_shard_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shard_list.add_theme_constant_override("separation", 3)
	shard_scroll.add_child(_shard_list)
	_stack_button = _make_small_button()
	_stack_button.text = "СТЕК ВСЕ"
	_stack_button.pressed.connect(_on_stack_pressed)
	shard_box.add_child(_stack_button)
	shard_box.add_child(_make_label("АКТИВНЫЕ", 15, COLOR_CYAN))
	var active_scroll := ScrollContainer.new()
	active_scroll.custom_minimum_size = Vector2(0.0, 40.0)
	active_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shard_box.add_child(active_scroll)
	_active_shard_list = VBoxContainer.new()
	_active_shard_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_shard_list.add_theme_constant_override("separation", 2)
	active_scroll.add_child(_active_shard_list)

	_side_panel = PanelContainer.new()
	_side_panel.name = "SidePanel"
	_side_panel.anchor_left = 1.0
	_side_panel.anchor_right = 1.0
	_side_panel.offset_left = -288.0
	_side_panel.offset_right = -24.0
	_side_panel.offset_top = 122.0
	_side_panel.offset_bottom = 512.0
	_side_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_YELLOW, 14, 10))
	add_child(_side_panel)
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 4)
	_side_panel.add_child(side_box)
	_deck_header_label = _make_label("КОЛОДА (0)", 16, COLOR_YELLOW)
	side_box.add_child(_deck_header_label)
	side_box.add_child(_make_label("КАРТЫ СРАБАТЫВАЮТ НА СВОЙ ЦВЕТ", 11, COLOR_MUTED))
	var deck_scroll := ScrollContainer.new()
	deck_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_scroll.custom_minimum_size = Vector2(0.0, 120.0)
	deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_box.add_child(deck_scroll)
	_deck_content = VBoxContainer.new()
	_deck_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_content.add_theme_constant_override("separation", 4)
	deck_scroll.add_child(_deck_content)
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


func _build_card_row(card: CardResource, count: int) -> PanelContainer:
	var accent := Color(1.0, 0.81, 0.46, 1.0)
	if card.color >= 0:
		accent = PieceVisual.color_for(card.color).lightened(0.18).lerp(Color.WHITE, 0.15)
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _make_card_row_style(accent))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	row.add_child(box)
	var header := "%s x%d" % [card.display_name.to_upper(), count] if count > 1 else card.display_name.to_upper()
	var name_label := _make_label(header, 14, accent)
	box.add_child(name_label)
	var description := _make_label(card.description, 12, COLOR_WHITE)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(description)
	_card_rows[card.id] = row
	return row


func _build_relic_row(relic: RelicResource) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.add_child(_make_label(relic.display_name.to_upper(), 14, COLOR_YELLOW))
	var description := _make_label(relic.description, 12, COLOR_WHITE)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(description)
	return box


func _make_card_row_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.085, 0.072, 0.17, 0.95)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	style.border_width_left = 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 7
	style.corner_radius_top_right = 7
	style.corner_radius_bottom_right = 7
	style.corner_radius_bottom_left = 7
	style.content_margin_left = 8.0
	style.content_margin_right = 6.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 5.0
	return style


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_panel_style(border_color: Color, radius: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.04, 0.105, 0.97)
	style.border_color = Color(border_color.r, border_color.g, border_color.b, 0.62)
	style.border_width_left = 1
	style.border_width_top = 2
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
	button.add_theme_color_override("font_color", Color(0.95, 0.94, 1.0, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.64, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.64, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.56, 0.53, 0.72, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.1, 0.085, 0.2, 1.0)
	normal.border_color = Color(0.45, 0.41, 0.72, 1.0)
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
	hover.bg_color = Color(0.17, 0.14, 0.33, 1.0)
	hover.border_color = Color(1.0, 0.81, 0.46, 0.85)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.075, 0.062, 0.15, 1.0)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.075, 0.065, 0.145, 1.0)
	disabled.border_color = Color(0.27, 0.24, 0.42, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("focus", empty)
	return button
