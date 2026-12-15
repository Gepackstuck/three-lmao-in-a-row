class_name Hud
extends CanvasLayer

signal rotate_gravity_requested
signal shard_activate_requested(shard_id: StringName)
signal shard_stack_requested
signal journal_requested
signal undo_requested
signal hint_requested
signal tutorial_requested
signal workshop_requested
signal menu_requested
signal confirm_move_requested
signal cancel_move_requested

const TOAST_HOLD_SECONDS := 2.2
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
var _last_formula_text := "СОБЕРИ ГРУППУ ИЗ 3+ ФИШЕК"
var _last_formula_color: Color = Color(0.58, 0.86, 1.0, 1.0)
var _preview_active := false
var _info_active := false
var _run_panel: PanelContainer
var _run_box: VBoxContainer
var _act_label: Label
var _gold_label: Label
var _floor_label: Label
var _score_label: Label
var _turns_label: Label
var _formula_label: Label
var _progress_bar: ProgressBar
var _turns_pips: HBoxContainer
var _rules_panel: PanelContainer
var _rules_header_label: Label
var _rules_label: Label
var _rules_chips: HBoxContainer
var _rules_strip: HBoxContainer
var _side_panel: PanelContainer
var _deck_header_label: Label
var _deck_content: VBoxContainer
var _deck_button: Button
var _deck_pips: HBoxContainer
var _deck_dock: HBoxContainer
var _card_rows: Dictionary = {}
var _card_pulse_tweens: Dictionary = {}
var _undo_button: Button
var _hint_button: Button
var _menu_button: Button
var _chips_label: Label
var _mult_label: Label
var _aim_panel: PanelContainer
var _aim_lines: VBoxContainer
var _aim_total_label: Label
var _aim_confirm_button: Button
var _last_turns_signature := ""
var _last_rules_signature := ""
var _last_deck_signature := ""


func _ready() -> void:
	_rotate_button.pressed.connect(_on_rotate_button_pressed)
	_toast.visible = false
	_toast.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.anchor_top = 0.0
	_toast.anchor_bottom = 0.0
	_toast.offset_left = -360.0
	_toast.offset_right = 360.0
	_toast.offset_top = 146.0
	_toast.offset_bottom = 188.0
	var toast_style := _make_panel_style(COLOR_YELLOW, 10, 8)
	toast_style.bg_color = Color(0.075, 0.03, 0.16, 0.97)
	_toast.add_theme_stylebox_override("normal", toast_style)
	_hide_legacy_title_and_hint()
	_build_extra_panels()
	get_viewport().size_changed.connect(_layout_overlays)
	_layout_overlays()


func _hide_legacy_title_and_hint() -> void:
	var title_box := get_node_or_null("TopMargin/TopRow/TitleBox")
	if title_box is Control:
		var title_control: Control = title_box
		title_control.visible = false
	var hint_label := get_node_or_null("BottomMargin/BottomRow/HintLabel")
	if hint_label is Control:
		var hint_control: Control = hint_label
		hint_control.visible = false
	var gravity_caption := get_node_or_null(
		"TopMargin/TopRow/GravityPanel/GravityRow/GravityText/GravityCaption"
	)
	if gravity_caption is Control:
		var caption_control: Control = gravity_caption
		caption_control.visible = false
	_gravity_indicator.custom_minimum_size = Vector2(46.0, 46.0)
	_direction_label.add_theme_font_size_override("font_size", 22)


func _fit_run_panel() -> void:
	if _run_panel == null:
		return
	_run_panel.offset_bottom = _run_panel.offset_top + ceilf(_run_panel.get_combined_minimum_size().y)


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
	_direction_label.text = "ВНИЗ"
	_direction_label.tooltip_text = "Гравитация всегда тянет к нижнему краю экрана. Рычаг поворачивает стол по часовой стрелке."
	var has_free := free_rotations > 0
	var can_pay := charges > 0 or has_free
	_rotate_button.disabled = is_resolving or lever_uses_left <= 0 or not can_pay
	_rotate_button.tooltip_text = _rotate_tooltip(charges, max_charges, free_rotations, is_resolving, lever_uses_left)
	if lever_uses_left <= 0:
		_charges_label.text = "РЫЧАГ: 0 / %d" % lever_uses_max
		_charges_label.add_theme_color_override("font_color", CHARGES_EMPTY_COLOR)
	elif not can_pay:
		_charges_label.text = "НЕТ ЗАРЯДОВ РЫЧАГА"
		_charges_label.add_theme_color_override("font_color", CHARGES_EMPTY_COLOR)
	elif has_free:
		_charges_label.text = "РЫЧАГ: %d / %d (БЕСПЛАТНО)" % [lever_uses_left, lever_uses_max]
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
		return "Дождитесь окончания каскада"
	if lever_uses_left <= 0:
		return "Рычаг уже использован на этом этаже"
	if charges <= 0 and free_rotations <= 0:
		return "Заряды рычага закончились"
	if free_rotations > 0:
		return "Бесплатных поворотов рычага: %d, заряды не тратятся" % free_rotations
	return "Повернуть стол на 90 градусов. Заряды рычага: %d / %d" % [charges, max_charges]


func update_run(
	run_state: RunState,
	floor_number: int,
	max_floors: int,
	floor_type_label: String,
	endless: bool = false
) -> void:
	if _run_panel == null or run_state == null:
		return
	_gold_label.text = "ЗОЛОТО: %d" % run_state.gold
	if endless:
		_floor_label.text = "ЭТАЖ %d - %s" % [floor_number, floor_type_label]
	else:
		_floor_label.text = "ЭТАЖ %d/%d - %s" % [floor_number, max_floors, floor_type_label]
	if _act_label != null:
		var act := (floor_number - 1) / 4 + 1
		var max_acts := (max_floors + 3) / 4
		if endless:
			_act_label.text = "БЕСКОНЕЧНЫЙ ЗАБЕГ"
		else:
			_act_label.text = "АКТ %d/%d" % [act, max_acts]


func update_score(score: int, target_score: int) -> void:
	if _score_label == null:
		return
	_score_label.text = "ОЧКИ: %d / %d" % [score, target_score]
	_score_label.add_theme_color_override("font_color", COLOR_YELLOW)
	if score >= target_score:
		_score_label.add_theme_color_override("font_color", COLOR_GREEN)
	if _progress_bar != null:
		_progress_bar.max_value = float(maxi(target_score, 1))
		_progress_bar.value = float(clampi(score, 0, maxi(target_score, 1)))
	if score != _last_score:
		_last_score = score
		if _score_pulse_tween != null and _score_pulse_tween.is_valid():
			_score_pulse_tween.kill()
		_score_label.modulate = Color(1.4, 1.3, 0.95, 1.0)
		_score_pulse_tween = create_tween()
		_score_pulse_tween.tween_property(_score_label, "modulate", Color.WHITE, 0.3) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


func update_turns(turns_used: int, turn_limit: int) -> void:
	if _turns_label == null:
		return
	var turns_left := maxi(turn_limit - turns_used, 0)
	_turns_label.text = "ХОДЫ: %d / %d" % [turns_left, turn_limit]
	_turns_label.add_theme_color_override("font_color", COLOR_RED if turns_left <= 0 else COLOR_WHITE)
	var turns_signature := "%d/%d" % [turns_left, turn_limit]
	if turns_signature == _last_turns_signature or _turns_pips == null:
		return
	_last_turns_signature = turns_signature
	for child in _turns_pips.get_children():
		_turns_pips.remove_child(child)
		child.queue_free()
	for pip_index in turn_limit:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(10.0, 10.0)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 5
		style.corner_radius_top_right = 5
		style.corner_radius_bottom_right = 5
		style.corner_radius_bottom_left = 5
		if pip_index < turns_left:
			style.bg_color = CHARGES_DEFAULT_COLOR if turns_left > 1 else COLOR_RED
		else:
			style.bg_color = Color(0.24, 0.21, 0.37, 0.9)
		pip.add_theme_stylebox_override("panel", style)
		_turns_pips.add_child(pip)


func update_timer(_seconds_left: float, _running: bool) -> void:
	pass


func show_formula(chips: int, mult: int, score: int, card_count: int = 0) -> void:
	if _formula_label == null:
		return
	if score <= 0:
		_last_formula_text = "НЕТ ОЧКОВ ЗА МАТЧ"
	else:
		var card_note := ""
		if card_count > 0:
			card_note = " / КАРТ СРАБОТАЛО: %d" % card_count
		_last_formula_text = "ХОД: СИЛА %d x МНОЖИТЕЛЬ %d = %d ОЧКОВ%s" % [chips, mult, score, card_note]
	_last_formula_color = COLOR_CYAN
	_info_active = false
	set_score_numbers(chips, mult)
	if not _preview_active:
		_formula_label.text = _last_formula_text
		_formula_label.add_theme_color_override("font_color", _last_formula_color)
		_formula_label.modulate = Color(1.3, 1.25, 1.0, 1.0)
		var tween := create_tween()
		tween.tween_property(_formula_label, "modulate", Color.WHITE, 0.25) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


func show_score_preview(score: int) -> void:
	if _formula_label == null:
		return
	_formula_label.text = "ПРЕДПРОСМОТР: МИНИМУМ +%d ОЧКОВ" % score
	_formula_label.add_theme_color_override("font_color", COLOR_GREEN if score > 0 else COLOR_RED)
	_preview_active = true
	_info_active = false
	_formula_label.modulate = Color(1.2, 1.15, 1.0, 1.0)
	var tween := create_tween()
	tween.tween_property(_formula_label, "modulate", Color.WHITE, 0.16)


func hide_score_preview() -> void:
	if not _preview_active:
		return
	_preview_active = false
	_info_active = false
	if _formula_label != null:
		_formula_label.text = _last_formula_text
		_formula_label.add_theme_color_override("font_color", _last_formula_color)
		_formula_label.modulate = Color.WHITE


func show_status_info(text: String, color: Color = COLOR_CYAN) -> void:
	if _formula_label == null or _preview_active:
		return
	_info_active = true
	_formula_label.text = text
	_formula_label.add_theme_color_override("font_color", color)
	_formula_label.modulate = Color.WHITE


func hide_status_info() -> void:
	if not _info_active:
		return
	_info_active = false
	if _preview_active or _formula_label == null:
		return
	_formula_label.text = _last_formula_text
	_formula_label.add_theme_color_override("font_color", _last_formula_color)
	_formula_label.modulate = Color.WHITE


func update_floor_rules(
	modifiers: Array[FloorModifier],
	color_goal_progress: int = 0,
	color_goal_target: int = 0,
	act: int = 1,
	max_acts: int = 3,
	boss_rule: String = ""
) -> void:
	if _rules_label == null:
		return
	if _rules_header_label != null:
		_rules_header_label.text = "ПРАВИЛА ЭТАЖА"
	var lines: Array[String] = []
	for modifier in modifiers:
		var line := "%s: %s" % [modifier.display_name, modifier.description]
		if modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL and color_goal_target > 0:
			line += " (%d/%d)" % [mini(color_goal_progress, color_goal_target), color_goal_target]
		lines.append(line.to_upper())
	if not boss_rule.is_empty():
		lines.append(boss_rule.to_upper())
	if lines.is_empty():
		lines.append("БЕЗ ОСОБЫХ ПРАВИЛ")
	var rules_signature := "|".join(lines)
	if rules_signature == _last_rules_signature:
		return
	_last_rules_signature = rules_signature
	if _rules_chips != null:
		for child in _rules_chips.get_children():
			_rules_chips.remove_child(child)
			child.queue_free()
	for modifier in modifiers:
		if _rules_chips == null:
			break
		var line := "%s: %s" % [modifier.display_name, modifier.description]
		if modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL and color_goal_target > 0:
			line += " (%d/%d)" % [mini(color_goal_progress, color_goal_target), color_goal_target]
		_rules_chips.add_child(_build_rule_chip(
			modifier,
			color_goal_progress,
			color_goal_target,
			line
		))
	if not boss_rule.is_empty() and _rules_chips != null:
		_rules_chips.add_child(_build_text_rule_chip(boss_rule.to_upper(), COLOR_PINK))
	if modifiers.is_empty() and boss_rule.is_empty() and _rules_chips != null:
		_rules_chips.add_child(_build_rule_chip(null, 0, 0, "БЕЗ ОСОБЫХ ПРАВИЛ"))
	_rules_label.text = "\n\n".join(lines)
	_fit_run_panel.call_deferred()


func _build_rule_chip(
	modifier: FloorModifier,
	color_goal_progress: int,
	color_goal_target: int,
	tooltip: String
) -> PanelContainer:
	var accent := _rule_accent(modifier)
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.135, 0.92)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	style.border_width_left = 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 9
	style.corner_radius_top_right = 9
	style.corner_radius_bottom_right = 9
	style.corner_radius_bottom_left = 9
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	chip.add_theme_stylebox_override("panel", style)
	chip.tooltip_text = tooltip
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	var text := "БЕЗ ПРАВИЛ"
	if modifier != null:
		text = modifier.display_name.to_upper()
		if modifier.effect_type == FloorModifier.EffectType.COLOR_COLLECTION_GOAL and color_goal_target > 0:
			text += " %d/%d" % [mini(color_goal_progress, color_goal_target), color_goal_target]
	var label := _make_label(text, 12, accent.lightened(0.14))
	chip.add_child(label)
	return chip


func _build_text_rule_chip(text: String, accent: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.135, 0.92)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.7)
	style.border_width_left = 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 9
	style.corner_radius_top_right = 9
	style.corner_radius_bottom_right = 9
	style.corner_radius_bottom_left = 9
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 4.0
	chip.add_theme_stylebox_override("panel", style)
	chip.tooltip_text = text
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	chip.add_child(_make_label(text, 12, accent.lightened(0.14)))
	return chip


func _rule_accent(modifier: FloorModifier) -> Color:
	if modifier == null:
		return COLOR_MUTED
	match modifier.effect_type:
		FloorModifier.EffectType.IMMOVABLE_COLOR, FloorModifier.EffectType.BOARD_SIZE:
			return COLOR_CYAN
		FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
			return COLOR_YELLOW
		FloorModifier.EffectType.BANE_COLOR, FloorModifier.EffectType.MIN_GROUP_FOUR, \
				FloorModifier.EffectType.BLOCK_LEVER, FloorModifier.EffectType.TURN_DAMAGE:
			return COLOR_RED
		FloorModifier.EffectType.START_GRAVITY_DIRECTION:
			return Color(0.72, 0.66, 1.0, 1.0)
		FloorModifier.EffectType.FREE_ROTATION, FloorModifier.EffectType.CASCADE_CHARGE_BONUS:
			return COLOR_GREEN
		FloorModifier.EffectType.START_FROZEN:
			return COLOR_CYAN
		FloorModifier.EffectType.TURN_MODIFIER:
			return COLOR_GREEN if modifier.effect_value >= 0 else COLOR_RED
	return COLOR_MUTED


func update_deck(card_ids: Array[StringName], relic_ids: Array[StringName]) -> void:
	if _deck_content == null:
		return
	var deck_signature := str(card_ids) + "|" + str(relic_ids)
	if deck_signature == _last_deck_signature:
		return
	_last_deck_signature = deck_signature
	for child in _deck_content.get_children():
		_deck_content.remove_child(child)
		child.queue_free()
	_card_rows.clear()
	_card_pulse_tweens.clear()
	_deck_header_label.text = "КОЛОДА (%d)" % card_ids.size()
	if _deck_button != null:
		_deck_button.text = "КОЛОДА (%d)" % card_ids.size()
		if _deck_pips != null:
			for child in _deck_pips.get_children():
				_deck_pips.remove_child(child)
				child.queue_free()
			var color_counts: Dictionary = {}
			for card_id in card_ids:
				var card_for_pip := CardCatalog.get_card(card_id)
				if card_for_pip == null or card_for_pip.color < 0:
					continue
				color_counts[card_for_pip.color] = int(color_counts.get(card_for_pip.color, 0)) + 1
			for piece_type in GridManager.PIECE_TYPES:
				if not color_counts.has(piece_type):
					continue
				var pip := Panel.new()
				pip.custom_minimum_size = Vector2(12.0, 12.0)
				pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				pip.tooltip_text = "КАРТ ЭТОГО ЦВЕТА: %d" % int(color_counts[piece_type])
				var pip_style := StyleBoxFlat.new()
				pip_style.bg_color = PieceVisual.color_for(piece_type)
				pip_style.corner_radius_top_left = 6
				pip_style.corner_radius_top_right = 6
				pip_style.corner_radius_bottom_right = 6
				pip_style.corner_radius_bottom_left = 6
				pip.add_theme_stylebox_override("panel", pip_style)
				_deck_pips.add_child(pip)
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
		_deck_content.add_child(_make_label("КАРТ НЕТ", 14, COLOR_MUTED))
	var relics_divider := ColorRect.new()
	relics_divider.custom_minimum_size = Vector2(0.0, 1.0)
	relics_divider.color = Color(0.58, 0.86, 1.0, 0.16)
	_deck_content.add_child(relics_divider)
	_deck_content.add_child(_make_label("РЕЛИКВИИ", 14, COLOR_YELLOW))
	if relic_ids.is_empty():
		_deck_content.add_child(_make_label("РЕЛИКВИЙ ПОКА НЕТ", 12, COLOR_MUTED))
	for relic_id in relic_ids:
		var relic := RelicEffects.get_relic(relic_id)
		if relic == null:
			continue
		_deck_content.add_child(_build_relic_row(relic))
	var bottom_spacer := Control.new()
	bottom_spacer.custom_minimum_size = Vector2(0.0, 4.0)
	_deck_content.add_child(bottom_spacer)


func update_shards(
	_available: Array[Dictionary],
	_active: Array[Dictionary],
	_interactive: bool
) -> void:
	pass


func update_relics(relic_names: Array[String]) -> void:
	pass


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
	if _deck_button != null and not card_ids.is_empty():
		_deck_button.modulate = Color(1.5, 1.35, 0.9, 1.0)
		var deck_tween := create_tween()
		deck_tween.tween_property(_deck_button, "modulate", Color.WHITE, 0.5) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)


func update_undo_enabled(enabled: bool, uses_left: int = -1) -> void:
	if _undo_button != null:
		_undo_button.disabled = not enabled
		if uses_left >= 0:
			_undo_button.text = "ОТМЕНА (%d)" % uses_left


func update_hint_enabled(enabled: bool) -> void:
	if _hint_button != null:
		_hint_button.disabled = not enabled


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


func _on_workshop_pressed() -> void:
	workshop_requested.emit()


func _on_menu_pressed() -> void:
	menu_requested.emit()


func _on_undo_pressed() -> void:
	undo_requested.emit()


func _hide_toast() -> void:
	_toast.visible = false


func _build_extra_panels() -> void:
	_build_run_panel()
	_build_rules_strip()
	_build_deck_dock()
	_build_deck_popup()
	_build_menu_button()
	_build_aim_panel()


func _build_run_panel() -> void:
	_run_panel = PanelContainer.new()
	_run_panel.name = "RunPanel"
	_run_panel.anchor_left = 0.5
	_run_panel.anchor_right = 0.5
	_run_panel.anchor_top = 0.0
	_run_panel.anchor_bottom = 0.0
	_run_panel.offset_left = -420.0
	_run_panel.offset_right = 420.0
	_run_panel.offset_top = 8.0
	_run_panel.offset_bottom = 140.0
	_run_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_YELLOW, 16, 12))
	add_child(_run_panel)
	_run_box = VBoxContainer.new()
	_run_box.add_theme_constant_override("separation", 3)
	_run_panel.add_child(_run_box)
	var run_box := _run_box
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	run_box.add_child(top_row)
	_act_label = _make_label("АКТ 1/3", 11, COLOR_MUTED)
	_act_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_act_label)
	_floor_label = _make_label("ЭТАЖ 1/12", 15, COLOR_CYAN)
	_floor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_floor_label)
	_gold_label = _make_label("ЗОЛОТО: 0", 13, COLOR_YELLOW)
	_gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_gold_label)
	_turns_label = _make_label("ХОДЫ: 4/4", 13, COLOR_WHITE)
	_turns_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_turns_label)
	_turns_pips = HBoxContainer.new()
	_turns_pips.add_theme_constant_override("separation", 5)
	_turns_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_turns_pips)
	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 12)
	run_box.add_child(score_row)
	var score_box := VBoxContainer.new()
	score_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_box.add_theme_constant_override("separation", 3)
	score_row.add_child(score_box)
	_score_label = _make_label("ОЧКИ: 0 / 130", 23, COLOR_YELLOW)
	score_box.add_child(_score_label)
	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(0.0, 8.0)
	_progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.11, 0.095, 0.23, 0.95)
	bar_bg.corner_radius_top_left = 4
	bar_bg.corner_radius_top_right = 4
	bar_bg.corner_radius_bottom_right = 4
	bar_bg.corner_radius_bottom_left = 4
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = COLOR_YELLOW
	bar_fill.corner_radius_top_left = 4
	bar_fill.corner_radius_top_right = 4
	bar_fill.corner_radius_bottom_right = 4
	bar_fill.corner_radius_bottom_left = 4
	_progress_bar.add_theme_stylebox_override("background", bar_bg)
	_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	score_box.add_child(_progress_bar)
	var boxes := HBoxContainer.new()
	boxes.add_theme_constant_override("separation", 6)
	boxes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	score_row.add_child(boxes)
	var chips_panel := PanelContainer.new()
	chips_panel.custom_minimum_size = Vector2(70.0, 36.0)
	chips_panel.add_theme_stylebox_override("panel", _score_box_style(Color(0.24, 0.62, 1.0, 1.0)))
	chips_panel.tooltip_text = "СИЛА: базовая мощность матча. В конце хода умножается на множитель."
	boxes.add_child(chips_panel)
	_chips_label = _make_label("0", 22, Color(0.75, 0.92, 1.0, 1.0))
	_chips_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chips_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chips_panel.add_child(_chips_label)
	var mult_symbol := _make_label("x", 18, COLOR_YELLOW)
	mult_symbol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boxes.add_child(mult_symbol)
	var mult_panel := PanelContainer.new()
	mult_panel.custom_minimum_size = Vector2(70.0, 36.0)
	mult_panel.add_theme_stylebox_override("panel", _score_box_style(Color(1.0, 0.35, 0.3, 1.0)))
	mult_panel.tooltip_text = "МНОЖИТЕЛЬ: во сколько раз умножается сила матча."
	boxes.add_child(mult_panel)
	_mult_label = _make_label("1", 22, Color(1.0, 0.84, 0.72, 1.0))
	_mult_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mult_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mult_panel.add_child(_mult_label)
	_formula_label = _make_label("СОБЕРИ ГРУППУ ИЗ 3+ ФИШЕК", 13, COLOR_CYAN)
	_formula_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_formula_label.custom_minimum_size = Vector2(0.0, 19.0)
	run_box.add_child(_formula_label)


func _build_rules_strip() -> void:
	_rules_strip = HBoxContainer.new()
	_rules_strip.name = "RulesStrip"
	_rules_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	_rules_strip.add_theme_constant_override("separation", 6)
	_run_box.add_child(_rules_strip)
	_rules_chips = HBoxContainer.new()
	_rules_chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_rules_chips.add_theme_constant_override("separation", 6)
	_rules_strip.add_child(_rules_chips)
	_rules_header_label = _make_label("", 1, COLOR_MUTED)
	_rules_header_label.visible = false
	add_child(_rules_header_label)
	_rules_label = _make_label("", 12, COLOR_WHITE)
	_rules_label.visible = false
	add_child(_rules_label)
	_fit_run_panel()


func _add_rail_divider(parent: VBoxContainer) -> void:
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.58, 0.86, 1.0, 0.2)
	parent.add_child(divider)


func _score_box_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r * 0.35, color.g * 0.35, color.b * 0.35, 0.95)
	style.border_color = Color(color.r, color.g, color.b, 0.8)
	style.border_width_left = 1
	style.border_width_top = 2
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _build_deck_dock() -> void:
	_deck_dock = HBoxContainer.new()
	_deck_dock.name = "DeckDock"
	_deck_dock.anchor_left = 0.0
	_deck_dock.anchor_right = 0.0
	_deck_dock.anchor_top = 1.0
	_deck_dock.anchor_bottom = 1.0
	_deck_dock.offset_left = 20.0
	_deck_dock.offset_right = 364.0
	_deck_dock.offset_top = -58.0
	_deck_dock.offset_bottom = -14.0
	_deck_dock.add_theme_constant_override("separation", 6)
	add_child(_deck_dock)
	_deck_button = _make_small_button()
	_deck_button.name = "DeckButton"
	_deck_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_deck_button.custom_minimum_size = Vector2(146.0, 40.0)
	_deck_button.add_theme_font_size_override("font_size", 13)
	_deck_button.text = "КОЛОДА (0)"
	_deck_button.tooltip_text = "Показать или скрыть список карт и реликвий"
	_deck_button.pressed.connect(_toggle_deck_popup)
	_deck_dock.add_child(_deck_button)
	var pips_panel := PanelContainer.new()
	pips_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_YELLOW, 10, 6))
	pips_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_deck_dock.add_child(pips_panel)
	_deck_pips = HBoxContainer.new()
	_deck_pips.add_theme_constant_override("separation", 4)
	pips_panel.add_child(_deck_pips)
	_undo_button = _make_small_button()
	_undo_button.text = "ОТМЕНА"
	_undo_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_undo_button.custom_minimum_size = Vector2(98.0, 40.0)
	_undo_button.add_theme_font_size_override("font_size", 13)
	_undo_button.tooltip_text = "Отменить последний ход (клавиша Z)"
	_undo_button.pressed.connect(_on_undo_pressed)
	_undo_button.disabled = true
	_deck_dock.add_child(_undo_button)
	_hint_button = _make_small_button()
	_hint_button.name = "HintButton"
	_hint_button.text = "ПОДСКАЗКА (R)"
	_hint_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hint_button.custom_minimum_size = Vector2(126.0, 40.0)
	_hint_button.add_theme_font_size_override("font_size", 13)
	_hint_button.tooltip_text = "Подсветить один возможный ход (клавиша R)"
	_hint_button.pressed.connect(func() -> void: hint_requested.emit())
	_deck_dock.add_child(_hint_button)


func _build_deck_popup() -> void:
	_side_panel = PanelContainer.new()
	_side_panel.name = "DeckPopup"
	_side_panel.anchor_left = 0.0
	_side_panel.anchor_right = 0.0
	_side_panel.anchor_top = 0.0
	_side_panel.anchor_bottom = 1.0
	_side_panel.offset_left = 20.0
	_side_panel.offset_right = 360.0
	_side_panel.offset_top = 134.0
	_side_panel.offset_bottom = -14.0
	_side_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_YELLOW, 14, 12))
	_side_panel.visible = true
	add_child(_side_panel)
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 6)
	_side_panel.add_child(side_box)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	side_box.add_child(header_row)
	_deck_header_label = _make_label("КОЛОДА (0)", 17, COLOR_YELLOW)
	_deck_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_deck_header_label)
	side_box.add_child(_make_label("КАРТЫ СРАБАТЫВАЮТ НА СВОЙ ЦВЕТ", 10, COLOR_MUTED))
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(1.0, 0.81, 0.46, 0.2)
	side_box.add_child(divider)
	var deck_scroll := ScrollContainer.new()
	deck_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deck_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	side_box.add_child(deck_scroll)
	_deck_content = VBoxContainer.new()
	_deck_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_content.add_theme_constant_override("separation", 6)
	deck_scroll.add_child(_deck_content)


func _build_menu_button() -> void:
	_menu_button = _make_small_button()
	_menu_button.name = "MenuButton"
	_menu_button.anchor_left = 1.0
	_menu_button.anchor_right = 1.0
	_menu_button.offset_left = -142.0
	_menu_button.offset_right = -24.0
	_menu_button.offset_top = 22.0
	_menu_button.offset_bottom = 58.0
	_menu_button.custom_minimum_size = Vector2(118.0, 36.0)
	_menu_button.add_theme_font_size_override("font_size", 14)
	_menu_button.text = "МЕНЮ"
	_menu_button.tooltip_text = "Открыть меню и паузу (ESC)"
	_menu_button.pressed.connect(_on_menu_pressed)
	add_child(_menu_button)


func _build_aim_panel() -> void:
	_aim_panel = PanelContainer.new()
	_aim_panel.name = "AimPanel"
	_aim_panel.anchor_left = 0.0
	_aim_panel.anchor_right = 0.0
	_aim_panel.anchor_top = 1.0
	_aim_panel.anchor_bottom = 1.0
	_aim_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_CYAN, 16, 12))
	_aim_panel.visible = false
	add_child(_aim_panel)
	_layout_aim_panel()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_aim_panel.add_child(row)
	var info_box := VBoxContainer.new()
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_box.add_theme_constant_override("separation", 5)
	row.add_child(info_box)
	var header_row := HBoxContainer.new()
	info_box.add_child(header_row)
	var header := _make_label("ПОДТВЕРЖДЕНИЕ ХОДА", 14, COLOR_CYAN)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header)
	header_row.add_child(_make_label("ПРОГНОЗ БЕЗ КАСКАДОВ", 10, COLOR_MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0.0, 38.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_box.add_child(scroll)
	_aim_lines = VBoxContainer.new()
	_aim_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_aim_lines.add_theme_constant_override("separation", 3)
	scroll.add_child(_aim_lines)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.58, 0.86, 1.0, 0.18)
	info_box.add_child(divider)
	_aim_total_label = _make_label("", 17, COLOR_YELLOW)
	info_box.add_child(_aim_total_label)
	var separator := ColorRect.new()
	separator.custom_minimum_size = Vector2(1.0, 0.0)
	separator.color = Color(0.58, 0.86, 1.0, 0.16)
	row.add_child(separator)
	var buttons := VBoxContainer.new()
	buttons.custom_minimum_size = Vector2(222.0, 0.0)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.add_theme_constant_override("separation", 6)
	row.add_child(buttons)
	var cancel_button := Button.new()
	cancel_button.text = "ОТМЕНА (ESC)"
	cancel_button.custom_minimum_size = Vector2(0.0, 34.0)
	UiStyle.style_secondary_button(cancel_button, 13)
	cancel_button.pressed.connect(func() -> void: cancel_move_requested.emit())
	buttons.add_child(cancel_button)
	_aim_confirm_button = Button.new()
	_aim_confirm_button.text = "СДЕЛАТЬ ХОД (SPACE)"
	_aim_confirm_button.custom_minimum_size = Vector2(0.0, 38.0)
	UiStyle.style_button(_aim_confirm_button, 15, COLOR_GREEN)
	_aim_confirm_button.pressed.connect(func() -> void: confirm_move_requested.emit())
	buttons.add_child(_aim_confirm_button)


func _toggle_deck_popup() -> void:
	if _side_panel == null:
		return
	_side_panel.visible = not _side_panel.visible


func _deck_popup_visible() -> bool:
	return _side_panel != null and _side_panel.visible


func _layout_overlays() -> void:
	_layout_aim_panel()
	_layout_deck_dock()


func _layout_deck_dock() -> void:
	if _deck_dock == null:
		return
	var viewport_width := get_viewport().get_visible_rect().size.x
	var deck_right := 360.0
	if _side_panel != null:
		deck_right = _side_panel.offset_right
	var dock_width := 468.0
	var min_left := deck_right + 16.0
	var lever_reserve := 468.0
	var max_left := maxf(viewport_width - lever_reserve - dock_width, min_left)
	var centered_left := (viewport_width - dock_width) * 0.5
	var left := clampf(centered_left, min_left, max_left)
	_deck_dock.offset_left = left
	_deck_dock.offset_right = left + dock_width


func _layout_aim_panel() -> void:
	if _aim_panel == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var panel_height := 116.0
	var bottom_margin := 18.0
	var side_margin := 24.0
	var deck_right := 360.0
	if _side_panel != null:
		deck_right = _side_panel.offset_right
	var min_left := deck_right + side_margin
	var centered_width := minf(760.0, maxf(viewport_size.x - side_margin * 2.0, 360.0))
	var left := maxf((viewport_size.x - centered_width) * 0.5, min_left)
	var panel_width := minf(centered_width, maxf(viewport_size.x - side_margin - left, 360.0))
	_aim_panel.offset_left = left
	_aim_panel.offset_right = left + panel_width
	_aim_panel.offset_top = -(panel_height + bottom_margin)
	_aim_panel.offset_bottom = -bottom_margin


func show_aim_preview(preview: Dictionary) -> void:
	if _aim_panel == null:
		return
	_layout_overlays()
	for child in _aim_lines.get_children():
		_aim_lines.remove_child(child)
		child.queue_free()
	var groups_value: Variant = preview.get("groups", [])
	var added_lines := 0
	if groups_value is Array:
		var groups: Array = groups_value
		for group_value in groups:
			if not group_value is Dictionary:
				continue
			var group: Dictionary = group_value
			var color_value := int(group.get("color", -1))
			var color := Color(0.9, 0.9, 1.0, 1.0)
			if color_value >= 0:
				color = PieceVisual.color_for(color_value)
			var status_note := ""
			if bool(group.get("banned", false)):
				status_note = "  ТАБУ"
			elif bool(group.get("blocked", false)):
				status_note = "  СЛАБО"
			var group_text := "СОВПАДЕНИЕ: %s, ФИШЕК: %d%s" % [
				str(group.get("color_name", "ГРУППА")),
				int(group.get("cells", 0)),
				status_note,
			]
			_aim_lines.add_child(_make_label(group_text, 15, color.lightened(0.18)))
			added_lines += 1
	if added_lines == 0:
		_aim_lines.add_child(_make_label("СОВПАДЕНИЙ НЕТ", 14, COLOR_MUTED))
	_aim_total_label.text = "МИНИМУМ: +%d ОЧКОВ   БУДЕТ: %d / %d" % [
		int(preview.get("score", 0)),
		int(preview.get("total_after", 0)),
		int(preview.get("target_score", 0)),
	]
	_aim_panel.visible = true
	_set_aim_mode(true)
	UiStyle.play_panel_intro(_aim_panel)


func hide_aim_preview() -> void:
	if _aim_panel != null:
		_aim_panel.visible = false
	_set_aim_mode(false)


func _set_aim_mode(active: bool) -> void:
	if _deck_dock != null:
		_deck_dock.visible = not active


func set_score_numbers(chips: int, mult: int) -> void:
	if _chips_label != null:
		_chips_label.text = str(maxi(chips, 0))
	if _mult_label != null:
		_mult_label.text = str(maxi(mult, 1))


func reset_score_numbers() -> void:
	set_score_numbers(0, 1)


func _build_card_row(card: CardResource, count: int) -> PanelContainer:
	var accent := Color(1.0, 0.81, 0.46, 1.0)
	if card.color >= 0:
		accent = PieceVisual.color_for(card.color).lightened(0.18).lerp(Color.WHITE, 0.15)
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _make_card_row_style(accent))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	row.add_child(box)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 6)
	box.add_child(header_row)
	var card_icon := CardIcon.new().setup(card.color, 20.0)
	card_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(card_icon)
	var title := card.display_name.to_upper()
	if count > 1:
		title += " x%d" % count
	var name_label := _make_label(title, 14, accent)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(name_label)
	var badges := _card_badges(card)
	if not badges.is_empty():
		box.add_child(_make_label(badges, 11, COLOR_CYAN))
	var description := _make_label(card.description, 12, COLOR_WHITE)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(description)
	_card_rows[card.id] = row
	return row


func _build_relic_row(relic: RelicResource) -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _make_card_row_style(COLOR_YELLOW))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	row.add_child(box)
	box.add_child(_make_label(relic.display_name.to_upper(), 13, COLOR_YELLOW))
	var description := _make_label(relic.description, 12, COLOR_WHITE)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(description)
	return row


static func _card_badges(card: CardResource) -> String:
	var parts: Array[String] = []
	if card.chips_bonus > 0:
		parts.append("СИЛА +%d" % card.chips_bonus)
	if card.mult_bonus > 0:
		parts.append("МНОЖИТЕЛЬ +%d" % card.mult_bonus)
	if card.tier == CardResource.TierValue.ENHANCED:
		parts.append("ГРУППА 4+")
	elif card.tier == CardResource.TierValue.RARE:
		parts.append("ГРУППА 5+ / СЛОЖНАЯ")
	return " / ".join(parts)


func _make_card_row_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.078, 0.066, 0.16, 0.96)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.55)
	style.border_width_left = 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 9
	style.corner_radius_top_right = 9
	style.corner_radius_bottom_right = 9
	style.corner_radius_bottom_left = 9
	style.content_margin_left = 10.0
	style.content_margin_right = 8.0
	style.content_margin_top = 5.0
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
	style.bg_color = Color(0.038, 0.034, 0.09, 0.96)
	style.border_color = Color(border_color.r, border_color.g, border_color.b, 0.42)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_color = Color(0.0, 0.0, 0.025, 0.55)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	style.content_margin_left = float(margin)
	style.content_margin_right = float(margin)
	style.content_margin_top = float(margin - 2)
	style.content_margin_bottom = float(margin - 2)
	return style


func _make_small_button() -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0.0, 36.0)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.93, 0.92, 0.99, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.64, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.64, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.52, 0.49, 0.68, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.07, 0.17, 0.96)
	normal.border_color = Color(0.42, 0.38, 0.68, 0.72)
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.corner_radius_top_left = 10
	normal.corner_radius_top_right = 10
	normal.corner_radius_bottom_right = 10
	normal.corner_radius_bottom_left = 10
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0
	var hover := normal.duplicate()
	hover.bg_color = Color(0.14, 0.115, 0.28, 1.0)
	hover.border_color = Color(1.0, 0.81, 0.46, 0.85)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.065, 0.055, 0.13, 1.0)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.06, 0.052, 0.12, 1.0)
	disabled.border_color = Color(0.24, 0.21, 0.38, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("focus", empty)
	UiStyle.attach_hover_lift(button, 1.03)
	return button
