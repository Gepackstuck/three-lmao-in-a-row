class_name Hud
extends CanvasLayer

signal modifier_guide_requested
signal terminal_info_changed(title: String, text: String, detail: String)
signal rotate_gravity_requested
signal shard_activate_requested(shard_id: StringName)
signal shard_stack_requested
signal journal_requested
signal undo_requested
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
const HUD_POINTER_TILT := 0.006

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
var _shop_counter_label: Label
var _gold_label: Label
var _floor_label: Label
var _score_label: Label
var _turns_label: Label
var _formula_label: Label
var _progress_bar: ProgressBar
var _turns_pips: HFlowContainer
var _rules_panel: PanelContainer
var _rules_header_label: Label
var _rules_label: Label
var _rules_chips: VBoxContainer
var _side_panel: PanelContainer
var _deck_header_label: Label
var _deck_content: VBoxContainer
var _deck_button: Button
var _deck_pips: HBoxContainer
var _deck_dock: HBoxContainer
var _card_rows: Dictionary = {}
var _card_pulse_tweens: Dictionary = {}
var _undo_button: Button
var _heat_materials: Array[ShaderMaterial] = []
var _heat_scale := 1.0
var _combo_heat := 0.0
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
var _right_panel: PanelContainer
var _engine_status: RichTextLabel
var _hand_card_width := 132.0
var _last_card_ids: Array[StringName] = []
var _relic_rows: Dictionary = {}
var _feedback_tweens: Dictionary = {}
var _last_relic_ids: Array[StringName] = []
var _last_card_progress: Array[Dictionary] = []
var _right_box: VBoxContainer
var _surface: Control
var _target_label: Label
var _remaining_label: Label
var _encounter_label: Label
var _run_total_label: Label
var _profile_label: Label
var _lever_status_label: Label
var _relics_header_label: Label
var _relics_scroll: ScrollContainer
var _relics_flow: HFlowContainer
var _deck_scroll: ScrollContainer
var _card_copies: Dictionary = {}

var terminal_enabled := true
var terminal_title := ""
var terminal_text := ""
var terminal_detail := ""
var _terminal_status := ""
var _terminal_status_color := COLOR_CYAN
var _terminal_preview := ""
var _terminal_remaining := 0
var _terminal_turns := 0
var _terminal_lever := ""
var _guide_button: Button


func _ready() -> void:
	# Scene-owned unique nodes preserve the input and animation signal contracts.
	_surface = Control.new()
	_surface.name = "HudSurface"
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_surface)
	_rotate_button.pressed.connect(_on_rotate_button_pressed)
	_toast.reparent(_surface)
	_toast.visible = false
	_toast.modulate.a = 0.0
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_stylebox_override("normal", _make_panel_style(COLOR_YELLOW, 10, 10))
	_build_extra_panels()
	for panel in [_run_panel, _side_panel, _right_panel]:
		UiStyle.attach_glass_trim(panel, COLOR_CYAN)
	_toast.move_to_front()
	get_viewport().size_changed.connect(_layout_overlays)
	_layout_overlays()
	set_process(true)


func _process(delta: float) -> void:
	if _surface == null or not visible:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var mouse_position := get_viewport().get_mouse_position()
	var pointer_x := clampf((mouse_position.x / viewport_size.x) * 2.0 - 1.0, -1.0, 1.0)
	var blend := clampf(delta * 4.0, 0.0, 1.0)
	_apply_pointer_tilt(_run_panel, pointer_x, blend)
	_apply_pointer_tilt(_side_panel, pointer_x, blend)
	_apply_pointer_tilt(_right_panel, pointer_x, blend)
	_apply_pointer_tilt(_aim_panel, pointer_x, blend)
	_apply_pointer_tilt(_toast, pointer_x, blend)


func _apply_pointer_tilt(control: Control, pointer_x: float, blend: float) -> void:
	if control == null or not is_instance_valid(control):
		return
	control.rotation = lerpf(control.rotation, pointer_x * HUD_POINTER_TILT, blend)


func _fit_run_panel() -> void:
	# Dynamic text scrolls inside a fixed rail; it must never move the playing field.
	_layout_overlays()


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
	_direction_label.tooltip_text = "Гравитация всегда тянет к нижнему краю экрана; Рычаг поворачивает стол, сдувает крайнюю линию и пересыпает фишки"
	var has_free := free_rotations > 0
	var can_pay := charges > 0 or has_free
	_rotate_button.disabled = is_resolving or lever_uses_left <= 0 or not can_pay
	_rotate_button.tooltip_text = _rotate_tooltip(charges, max_charges, free_rotations, is_resolving, lever_uses_left)
	_charges_label.text = "ЗАРЯДЫ: %d / %d" % [charges, max_charges]
	_charges_label.add_theme_color_override("font_color", COLOR_GREEN if has_free else (CHARGES_DEFAULT_COLOR if charges > 0 else COLOR_RED))
	_lever_status_label.text = "НА ЭТАЖ: %d / %d" % [lever_uses_left, lever_uses_max]
	if has_free:
		_lever_status_label.text += " / БЕСПЛАТНО"
	_rotate_button.text = "ПОВЕРНУТЬ СТОЛ  [Q]"
	if is_resolving:
		_rotate_button.text = "ИДЁТ КАСКАД"
	elif lever_uses_left <= 0:
		_rotate_button.text = "РЫЧАГ ИСПОЛЬЗОВАН"
	elif not can_pay:
		_rotate_button.text = "НЕТ ЗАРЯДОВ"

	_terminal_lever = "РЫЧАГ: ГОТОВ [Q]"
	if has_free: _terminal_lever = "РЫЧАГ: БЕСПЛАТНО [Q]"
	if not can_pay: _terminal_lever = "РЫЧАГ: НЕТ ЗАРЯДОВ"
	if lever_uses_left <= 0: _terminal_lever = "РЫЧАГ: ИСПОЛЬЗОВАН"
	if is_resolving: _terminal_lever = "РЫЧАГ: КАСКАД"
	_refresh_terminal()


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
		return "Бесплатных поворотов рычага: %d, заряды не тратятся; Сдувает край, пересыпает и добирает фишки" % free_rotations
	return "Повернуть стол на 90 градусов, сдуть край, пересыпать и добрать фишки; Заряды рычага: %d / %d" % [charges, max_charges]


func update_run(
	run_state: RunState,
	floor_number: int,
	max_floors: int,
	floor_type_label: String,
	endless: bool = false
) -> void:
	if _run_panel == null or run_state == null:
		return
	_set_number(_gold_label, run_state.gold, 22)
	var deck := RunSetupCatalog.deck_by_id(run_state.deck_id)
	_profile_label.text = "%s / A%d" % [str(deck.get("title", "КОЛОДА")), run_state.ascension_level]
	if run_state.is_daily: _profile_label.text = "ИСПЫТАНИЕ ДНЯ / " + _profile_label.text
	elif run_state.is_weekly: _profile_label.text = "НЕДЕЛЯ / " + _profile_label.text
	elif run_state.is_puzzle: _profile_label.text = "ГОЛОВОЛОМКА / " + _profile_label.text
	_profile_label.tooltip_text = _profile_label.text + "\n" + RunSetupCatalog.deck_passive_text(run_state.deck_id)
	_run_total_label.text = "ОЧКИ ЗАБЕГА: " + UiStyle.format_number(run_state.run_score)
	_run_total_label.tooltip_text = "Очки за весь забег; Сид: %d" % run_state.run_seed
	_encounter_label.text = floor_type_label
	_encounter_label.tooltip_text = floor_type_label
	if _shop_counter_label != null:
		var next_shop := FloorGenerator.next_shop_floor(floor_number)
		if next_shop == floor_number:
			_shop_counter_label.text = "МАГАЗИН: ПОСЛЕ ЭТАЖА"
		elif not endless and next_shop > max_floors:
			_shop_counter_label.text = "МАГАЗИН: БОЛЬШЕ НЕ БУДЕТ"
		else:
			var floors_left := next_shop - floor_number
			_shop_counter_label.text = "МАГАЗИН ЧЕРЕЗ %d %s" % [
				floors_left,
				_floor_word(floors_left),
			]
	if endless:
		_floor_label.text = "ЭТАЖ %d" % floor_number
	else:
		_floor_label.text = "ЭТАЖ %d / %d" % [floor_number, max_floors]
	if _act_label != null:
		var act := (floor_number - 1) / 4 + 1
		var max_acts := (max_floors + 3) / 4
		if endless:
			_act_label.text = "БЕСКОН."
			_act_label.tooltip_text = "БЕСКОНЕЧНЫЙ ЗАБЕГ"
		else:
			_act_label.text = "АКТ %d/%d" % [act, max_acts]


func _floor_word(count: int) -> String:
	var mod_100 := count % 100
	if mod_100 >= 11 and mod_100 <= 14:
		return "ЭТАЖЕЙ"
	match count % 10:
		1:
			return "ЭТАЖ"
		2, 3, 4:
			return "ЭТАЖА"
	return "ЭТАЖЕЙ"


func update_score(score: int, target_score: int) -> void:
	if _score_label == null:
		return
	_set_number(_score_label, score, 32)
	_set_number(_target_label, target_score, 26)
	_terminal_remaining = maxi(target_score - score, 0)
	_refresh_terminal()
	var remaining := maxi(target_score - score, 0)
	_remaining_label.text = "ЦЕЛЬ ВЫПОЛНЕНА" if remaining == 0 else "До цели: %s" % UiStyle.format_number(remaining)
	_remaining_label.add_theme_color_override("font_color", COLOR_GREEN if remaining == 0 else COLOR_MUTED)
	_remaining_label.tooltip_text = _remaining_label.text
	var fill_style: StyleBoxFlat = _progress_bar.get_theme_stylebox("fill")
	fill_style.bg_color = COLOR_GREEN if remaining == 0 else COLOR_YELLOW
	_progress_bar.tooltip_text = "%s из %s очков / %d%%" % [UiStyle.format_number(score), UiStyle.format_number(target_score), int(float(score) / maxf(target_score, 1) * 100)]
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
	_terminal_turns = turns_left
	_refresh_terminal()
	_turns_label.text = "%d / %d" % [turns_left, turn_limit]
	_turns_label.add_theme_color_override("font_color", COLOR_RED if turns_left <= 1 else COLOR_WHITE)
	var turns_signature := "%d/%d" % [turns_left, turn_limit]
	if turns_signature == _last_turns_signature or _turns_pips == null:
		return
	_last_turns_signature = turns_signature
	for child in _turns_pips.get_children():
		_turns_pips.remove_child(child)
		child.queue_free()
	for pip_index in turn_limit:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(7.0, 7.0)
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


func show_formula(chips: int, mult: float, score: int, card_count: int = 0) -> void:
	if _formula_label == null:
		return
	if score <= 0:
		_last_formula_text = "НЕТ ОЧКОВ ЗА МАТЧ"
	else:
		var card_note := ""
		if card_count > 0:
			card_note = " / КАРТ: %d" % card_count
		var relation := "=" if is_equal_approx(float(chips) * mult, float(score)) else "→"
		_last_formula_text = "%s × %s %s +%s%s" % [UiStyle.format_number(chips), UiStyle.format_multiplier(mult), relation, UiStyle.format_number(score), card_note]
	_formula_label.tooltip_text = _last_formula_text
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
	_terminal_preview = _formula_label.text
	_refresh_terminal()
	_info_active = false
	_formula_label.modulate = Color(1.2, 1.15, 1.0, 1.0)
	var tween := create_tween()
	tween.tween_property(_formula_label, "modulate", Color.WHITE, 0.16)


func hide_score_preview() -> void:
	if not _preview_active:
		return
	_preview_active = false
	_info_active = false
	_terminal_status = ""
	_refresh_terminal()
	if _formula_label != null:
		_formula_label.text = _last_formula_text
		_formula_label.add_theme_color_override("font_color", _last_formula_color)
		_formula_label.modulate = Color.WHITE


func show_status_info(text: String, color: Color = COLOR_CYAN) -> void:
	if _formula_label == null or _preview_active:
		return
	_info_active = true
	_terminal_status = text
	_terminal_status_color = color
	_refresh_terminal()
	if not terminal_enabled:
		_formula_label.text = text
		_formula_label.add_theme_color_override("font_color", color)
		_formula_label.modulate = Color.WHITE


func hide_status_info() -> void:
	if not _info_active:
		return
	_info_active = false
	_terminal_status = ""
	_refresh_terminal()
	if _preview_active or _formula_label == null:
		return
	_formula_label.text = _last_formula_text
	_formula_label.add_theme_color_override("font_color", _last_formula_color)
	_formula_label.modulate = Color.WHITE


func set_terminal_enabled(enabled: bool) -> void:
	terminal_enabled = enabled
	if _info_active:
		_formula_label.text = _last_formula_text if enabled else _terminal_status
		_formula_label.add_theme_color_override("font_color", _last_formula_color if enabled else _terminal_status_color)
		_formula_label.modulate = Color.WHITE
	_refresh_terminal()


func _refresh_terminal() -> void:
	terminal_title = "КАСКАД / ОЖИДАНИЕ ХОДА"
	var per_turn := ceili(float(_terminal_remaining) / maxi(_terminal_turns, 1))
	terminal_text = "Нужно в среднем %s очков за ход. Наведи на фишку: её эффект." % UiStyle.format_number(per_turn)
	if _terminal_remaining == 0:
		terminal_text = "Цель по очкам выполнена. Проверь условия этажа справа."
	elif _terminal_turns == 0:
		terminal_text = "Ходы закончились. До цели ещё %s очков." % UiStyle.format_number(_terminal_remaining)
	if _last_formula_text.begins_with("ЗА ХОД:"):
		terminal_title = "КАСКАД / ПОСЛЕДНИЙ ХОД"
		terminal_text = _last_formula_text
	if _info_active and not _terminal_status.is_empty():
		terminal_title = "КАСКАД / АНАЛИЗ КЛЕТКИ"
		terminal_text = _terminal_status
	if _preview_active:
		terminal_title = "КАСКАД / ПРОГНОЗ ОБМЕНА"
		terminal_text = _terminal_preview
	terminal_detail = "ДО ЦЕЛИ: %s  /  ХОДОВ: %d  /  %s" % [UiStyle.format_number(_terminal_remaining), _terminal_turns, _terminal_lever]
	terminal_info_changed.emit(terminal_title, terminal_text, terminal_detail)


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
	_rules_header_label.text = "ПРАВИЛА ЭТАЖА / %d" % lines.size()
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
	style.bg_color = Color(0.06, 0.05, 0.135, 0.72)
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
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 2)
	chip.add_child(content)
	var label := _make_label(text, 11, accent.lightened(0.14))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(label)
	if modifier != null:
		var description := _make_label(modifier.description, 10, COLOR_MUTED)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(description)
	return chip


func _build_text_rule_chip(text: String, accent: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.135, 0.72)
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
	var label := _make_label(text, 11, accent.lightened(0.14))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chip.add_child(label)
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


func update_deck(card_ids: Array[StringName], relic_ids: Array[StringName], card_progress_entries: Array[Dictionary] = []) -> void:
	if _deck_content == null:
		return
	_last_card_ids = card_ids.duplicate()
	_last_relic_ids = relic_ids.duplicate()
	_last_card_progress = card_progress_entries.duplicate(true)
	var deck_signature := str(card_ids) + "|" + str(relic_ids) + "|" + str(_hand_card_width) + "|" + str(card_progress_entries)
	if deck_signature == _last_deck_signature:
		return
	_last_deck_signature = deck_signature
	for child in _deck_content.get_children():
		_deck_content.remove_child(child)
		child.queue_free()
	for feedback in _feedback_tweens.values():
		if feedback.is_valid(): feedback.kill()
	_feedback_tweens.clear()
	_card_rows.clear()
	_card_pulse_tweens.clear()
	_deck_header_label.text = "КОЛОДА (%d / %d)" % [card_ids.size(), RunState.MAX_DECK_SIZE]
	if _deck_button != null:
		_deck_button.text = "КОЛОДА %d/%d" % [card_ids.size(), RunState.MAX_DECK_SIZE]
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
	_card_copies.clear()
	var hand := HBoxContainer.new()
	hand.name = "OrderedHand"
	hand.add_theme_constant_override("separation", 6)
	_deck_content.add_child(hand)
	for index in card_ids.size():
		var card_id := card_ids[index]
		var card := CardCatalog.get_card(card_id)
		if card == null:
			continue
		var progress: Dictionary = {}
		if index < card_progress_entries.size():
			progress = card_progress_entries[index]
		hand.add_child(_build_card_row(card, 1, progress))
	for index in range(card_ids.size(), RunState.MAX_DECK_SIZE):
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(_hand_card_width, 154)
		var style := _make_panel_style(Color(0.45, 0.42, 0.64, 0.36), 8, 6)
		style.bg_color = Color(0.06, 0.055, 0.12, 0.36)
		style.shadow_size = 0
		slot.add_theme_stylebox_override("panel", style)
		var label := _make_label("СЛОТ %d\n\nСВОБОДЕН" % (index + 1), 10, Color(0.42, 0.4, 0.55))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slot.add_child(label)
		hand.add_child(slot)
	_relics_header_label.text = "РЕЛИКВИИ (%d / %d)" % [relic_ids.size(), RunState.MAX_RELIC_COUNT]
	UiStyle.clear_children(_relics_flow)
	_relic_rows.clear()
	if relic_ids.is_empty():
		_relics_flow.add_child(_make_label("ПОКА НЕТ РЕЛИКВИЙ", 10, COLOR_MUTED))
	for relic_id in relic_ids:
		var relic := RelicEffects.get_relic(relic_id)
		if relic == null: continue
		var relic_accent := UiStyle.relic_accent(relic, COLOR_YELLOW)
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", _make_card_row_style(relic_accent))
		badge.tooltip_text = relic.display_name + "\n" + relic.description
		badge.custom_minimum_size.x = HudLayout.RIGHT_WIDTH - 20
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 3)
		badge.add_child(content)
		var label := _make_label(relic.display_name, 11, relic_accent)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)
		var description := ColorText.make_label(relic.description, 10, COLOR_MUTED)
		content.add_child(description)
		_relics_flow.add_child(badge)
		_relic_rows[relic_id] = badge
	_fit_relics_scroll.call_deferred()


func _fit_relics_scroll() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree() or _relics_scroll == null or _relics_flow == null or _right_panel == null:
		return
	var content_height := _relics_flow.get_combined_minimum_size().y
	var rail_height := _surface.size.y - 32.0
	var other_height := _right_box.get_combined_minimum_size().y - _relics_scroll.get_combined_minimum_size().y
	var max_height := maxf(26.0, minf(rail_height * 0.5, rail_height - other_height - 24.0))
	var target_height := clampf(content_height + 4.0, 26.0, max_height)
	if not is_equal_approx(_relics_scroll.custom_minimum_size.y, target_height):
		_relics_scroll.custom_minimum_size.y = target_height
		_fit_relics_scroll.call_deferred()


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
		var copies: Array = _card_copies.get(card_id, [])
		for row in copies:
			if not is_instance_valid(row): continue
			if _card_pulse_tweens.has(row):
				var old_tween: Tween = _card_pulse_tweens[row]
				if old_tween != null and old_tween.is_valid(): old_tween.kill()
			row.modulate = Color(1.55, 1.35, 1.0, 1.0)
			var tween := create_tween()
			tween.tween_interval(0.18)
			tween.tween_property(row, "modulate", Color.WHITE, 0.55)
			_card_pulse_tweens[row] = tween
	if _deck_button != null and not card_ids.is_empty():
		_deck_button.modulate = Color(1.5, 1.35, 0.9, 1.0)
		var deck_tween := create_tween()
		deck_tween.tween_property(_deck_button, "modulate", Color.WHITE, 0.5) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)


func show_card_bonus(card_id: StringName, text: String) -> void:
	for card in _card_copies.get(card_id, []):
		_show_source_bonus(card, text, COLOR_YELLOW)


func show_relic_bonus(relic_id: StringName, text: String) -> void:
	if _relic_rows.has(relic_id):
		_show_source_bonus(_relic_rows[relic_id], text, COLOR_CYAN)


func show_relic_effect(effect_type: RelicResource.EffectType, text: String) -> void:
	for relic_id in _last_relic_ids:
		var relic := RelicEffects.get_relic(relic_id)
		if relic != null and relic.effect_type == effect_type:
			show_relic_bonus(relic_id, text)


func _show_source_bonus(source: Control, text: String, accent: Color) -> void:
	if not is_instance_valid(source): return
	var old_glow := source.get_node_or_null("ActivationGlow")
	if old_glow != null:
		source.remove_child(old_glow)
		old_glow.queue_free()
	var glow := Panel.new()
	glow.name = "ActivationGlow"
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glow_style := UiStyle.make_card_style(accent, 6)
	glow_style.bg_color = Color(accent, .10)
	glow_style.shadow_color = Color(accent, .65)
	glow_style.shadow_size = 12
	glow.add_theme_stylebox_override("panel", glow_style)
	source.add_child(glow)
	var glow_tween := glow.create_tween()
	glow_tween.tween_property(glow, "modulate:a", 0.0, .6)
	glow_tween.tween_callback(glow.queue_free)
	var badge := source.get_node_or_null("Activation") as PanelContainer
	if badge == null:
		badge = PanelContainer.new()
		badge.name = "Activation"
		badge.top_level = true
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.z_index = 20
		badge.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 6))
		var label := UiStyle.make_label("", 13, accent)
		label.name = "Value"
		badge.add_child(label)
		source.add_child(badge)
	if _feedback_tweens.has(source):
		var previous: Tween = _feedback_tweens[source]
		if previous.is_valid(): previous.kill()
	(badge.get_node("Value") as Label).text = text
	badge.reset_size()
	badge.global_position = source.global_position + Vector2(maxf(0, (source.size.x - badge.size.x) * .5), source.size.y - badge.size.y)
	badge.modulate = Color.WHITE
	badge.scale = Vector2(.85, .85)
	source.modulate = Color(1.35, 1.25, 1.1)
	var tween := create_tween()
	tween.tween_property(badge, "scale", Vector2.ONE, .12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(source, "modulate", Color.WHITE, .35)
	tween.tween_interval(.65)
	tween.tween_property(badge, "modulate:a", 0.0, .25)
	tween.tween_callback(func() -> void: _feedback_tweens.erase(source))
	_feedback_tweens[source] = tween


func update_undo_enabled(enabled: bool, uses_left: int = -1) -> void:
	if _undo_button != null:
		_undo_button.disabled = not enabled
		if uses_left >= 0:
			_undo_button.text = "ОТМЕНА [Z] / %d" % uses_left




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
	_build_right_panel()
	_build_rules_strip()
	_build_relic_strip()
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_run_box.add_child(spacer)
	_build_deck_dock()
	_build_deck_popup()
	_build_menu_button()
	_build_aim_panel()


func _build_run_panel() -> void:
	_run_panel = PanelContainer.new()
	_run_panel.name = "RunPanel"
	_run_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_YELLOW, 14, 12))
	_surface.add_child(_run_panel)
	_run_box = VBoxContainer.new()
	_run_box.add_theme_constant_override("separation", 4)
	_run_panel.add_child(_run_box)
	_profile_label = _make_label("БАЗОВАЯ / A0", 10, COLOR_MUTED)
	_profile_label.clip_text = true
	_run_box.add_child(_profile_label)
	var heading := HBoxContainer.new()
	_run_box.add_child(heading)
	_floor_label = _make_label("ЭТАЖ 1 / 12", 22, COLOR_WHITE)
	_floor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_floor_label.clip_text = true
	heading.add_child(_floor_label)
	_act_label = _make_label("АКТ 1/3", 10, COLOR_CYAN)
	_act_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_act_label.custom_minimum_size.x = 54
	_act_label.clip_text = true
	heading.add_child(_act_label)
	_encounter_label = _make_label("ОБЫЧНЫЙ ЭТАЖ", 11, COLOR_CYAN)
	_encounter_label.clip_text = true
	_encounter_label.custom_minimum_size.y = 17
	_run_box.add_child(_encounter_label)
	_shop_counter_label = _make_label("МАГАЗИН ЧЕРЕЗ 2 ЭТАЖА", 9, COLOR_YELLOW)
	_shop_counter_label.clip_text = true
	_shop_counter_label.tooltip_text = "Следующий магазин откроется после указанного этажа"
	_run_box.add_child(_shop_counter_label)
	_add_rail_divider(_run_box)
	var score_section := VBoxContainer.new()
	score_section.add_theme_constant_override("separation", 4)
	_run_box.add_child(score_section)
	var score_row := HBoxContainer.new()
	score_row.add_theme_constant_override("separation", 12)
	score_section.add_child(score_row)
	_score_label = _make_label("0", 32, COLOR_YELLOW)
	_target_label = _make_label("200", 26, COLOR_WHITE)
	score_row.add_child(_metric("НАБРАНО", _score_label, COLOR_YELLOW))
	score_row.add_child(_metric("ЦЕЛЬ ЭТАЖА", _target_label, COLOR_MUTED))
	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size.y = 7
	_progress_bar.show_percentage = false
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.13, 0.12, 0.23)
	background.set_corner_radius_all(3)
	var fill := background.duplicate()
	fill.bg_color = COLOR_YELLOW
	_progress_bar.add_theme_stylebox_override("background", background)
	_progress_bar.add_theme_stylebox_override("fill", fill)
	score_section.add_child(_progress_bar)
	_remaining_label = _make_label("ОСТАЛОСЬ 200 ОЧКОВ", 11, COLOR_MUTED)
	_remaining_label.clip_text = true
	_remaining_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_section.add_child(_remaining_label)
	_add_rail_divider(_run_box)
	_run_box.add_child(_make_label("ПОСЛЕДНЯЯ ГРУППА", 9, COLOR_MUTED))
	var formula := HBoxContainer.new()
	formula.add_theme_constant_override("separation", 6)
	_run_box.add_child(formula)
	_chips_label = _make_label("0", 26, COLOR_CYAN)
	_mult_label = _make_label("1", 26, COLOR_RED)
	for number_label in [_chips_label, _mult_label]:
		number_label.add_theme_font_override("font", preload("res://assets/ui/brand_font.tres"))
		number_label.add_theme_color_override("font_outline_color", Color("171426"))
		number_label.add_theme_constant_override("outline_size", 2)
	formula.add_child(_number_tile("СИЛА", _chips_label, COLOR_CYAN))
	var times := _make_label("x", 16, COLOR_MUTED)
	times.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	formula.add_child(times)
	formula.add_child(_number_tile("МНОЖИТЕЛЬ", _mult_label, COLOR_RED))
	_formula_label = _make_label("СОБЕРИ ГРУППУ ИЗ 3+ ФИШЕК", 10, COLOR_CYAN)
	_formula_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_formula_label.max_lines_visible = 2
	_formula_label.custom_minimum_size.y = 28
	_run_box.add_child(_formula_label)
	var resources := HBoxContainer.new()
	resources.add_theme_constant_override("separation", 8)
	_run_box.add_child(resources)
	_turns_label = _make_label("4 / 4", 22, COLOR_WHITE)
	_gold_label = _make_label("0", 22, COLOR_YELLOW)
	resources.add_child(_number_tile("ХОДОВ ОСТАЛОСЬ", _turns_label, COLOR_CYAN))
	resources.add_child(_number_tile("ЗОЛОТО", _gold_label, COLOR_YELLOW))
	_turns_pips = HFlowContainer.new()
	_turns_pips.add_theme_constant_override("h_separation", 4)
	_turns_pips.add_theme_constant_override("v_separation", 4)
	_run_box.add_child(_turns_pips)
	var lever := PanelContainer.new()
	lever.add_theme_stylebox_override("panel", _make_card_row_style(COLOR_YELLOW))
	_run_box.add_child(lever)
	var lever_box := VBoxContainer.new()
	lever_box.add_theme_constant_override("separation", 3)
	lever.add_child(lever_box)
	var gravity_row := HBoxContainer.new()
	gravity_row.add_theme_constant_override("separation", 8)
	lever_box.add_child(gravity_row)
	_gravity_indicator.reparent(gravity_row)
	_gravity_indicator.custom_minimum_size = Vector2(34, 34)
	var gravity_text := VBoxContainer.new()
	gravity_text.add_theme_constant_override("separation", 0)
	gravity_row.add_child(gravity_text)
	var direction_row := HBoxContainer.new()
	gravity_text.add_child(direction_row)
	direction_row.add_child(_make_label("ГРАВИТАЦИЯ", 9, COLOR_MUTED))
	_direction_label.reparent(direction_row)
	_direction_label.add_theme_font_size_override("font_size", 11)
	_charges_label.reparent(gravity_text)
	_charges_label.add_theme_font_size_override("font_size", 11)
	_lever_status_label = _make_label("НА ЭТАЖ: 1 / 1", 9, COLOR_MUTED)
	gravity_text.add_child(_lever_status_label)
	_rotate_button.reparent(lever_box)
	_rotate_button.visible = true
	_rotate_button.custom_minimum_size = Vector2(0, 29)
	UiStyle.style_button(_rotate_button, 11, COLOR_YELLOW)
	# Compact button padding keeps the rail stable even with a long disabled reason.
	for state in ["normal", "hover", "pressed", "disabled"]:
		var button_style: StyleBoxFlat = _rotate_button.get_theme_stylebox(state).duplicate()
		button_style.content_margin_top = 5
		button_style.content_margin_bottom = 5
		_rotate_button.add_theme_stylebox_override(state, button_style)


func _metric(caption: String, value: Label, accent: Color) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 0)
	box.add_child(_make_label(caption, 9, accent))
	value.clip_text = true
	value.custom_minimum_size.y = 36
	box.add_child(value)
	return box


func _number_tile(caption: String, value: Label, accent: Color) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", _score_box_style(accent))
	if caption in ["СИЛА", "МНОЖИТЕЛЬ"]:
		var fire := ColorRect.new()
		fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fire_material := ShaderMaterial.new()
		fire_material.shader = preload("res://assets/shaders/score_resonance.gdshader")
		fire_material.set_shader_parameter("energy_color", Color("24dfff") if caption == "СИЛА" else Color("ff448f"))
		fire.material = fire_material
		tile.add_child(fire)
		_heat_materials.append(fire_material)
	var content := _metric(caption, value, accent)
	tile.add_child(content)
	return tile


func _build_right_panel() -> void:
	_right_panel = PanelContainer.new()
	_right_panel.name = "FloorEffectsPanel"
	_right_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_CYAN, 12, 10))
	_surface.add_child(_right_panel)
	_right_box = VBoxContainer.new()
	_right_box.add_theme_constant_override("separation", 8)
	_right_panel.add_child(_right_box)
	_right_box.add_child(_make_label("ЭФФЕКТЫ ЭТАЖА", 14, COLOR_CYAN))
	_add_rail_divider(_right_box)
	_engine_status = ColorText.make_label("", 12, COLOR_WHITE)
	_engine_status.visible = false
	_right_box.add_child(_engine_status)


func _build_rules_strip() -> void:
	_rules_header_label = _make_label("ПРАВИЛА ЭТАЖА", 11, COLOR_MUTED)
	_right_box.add_child(_rules_header_label)
	_rules_panel = PanelContainer.new()
	_rules_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_rules_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rules_panel.custom_minimum_size.y = 100
	_right_box.add_child(_rules_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rules_panel.add_child(scroll)
	_rules_chips = VBoxContainer.new()
	_rules_chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules_chips.add_theme_constant_override("separation", 4)
	scroll.add_child(_rules_chips)
	_rules_label = _make_label("", 10, COLOR_WHITE)
	_rules_label.visible = false
	_surface.add_child(_rules_label)


func _build_relic_strip() -> void:
	_relics_header_label = _make_label("РЕЛИКВИИ: 0", 11, COLOR_MUTED)
	_relics_header_label.clip_text = true
	_right_box.add_child(_relics_header_label)
	_relics_scroll = ScrollContainer.new()
	_relics_scroll.custom_minimum_size.y = 26
	_relics_scroll.size_flags_vertical = Control.SIZE_FILL
	_relics_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_relics_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_right_box.add_child(_relics_scroll)
	_relics_flow = HFlowContainer.new()
	_relics_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_relics_flow.add_theme_constant_override("h_separation", 3)
	_relics_flow.add_theme_constant_override("v_separation", 3)
	_relics_scroll.add_child(_relics_flow)


func _add_rail_divider(parent: VBoxContainer) -> void:
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 1
	divider.color = Color(0.58, 0.7, 1.0, 0.15)
	parent.add_child(divider)


func _score_box_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r * 0.12, color.g * 0.12, color.b * 0.12, 0.55)
	style.border_color = Color(color.r, color.g, color.b, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(7)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


func _build_deck_dock() -> void:
	_deck_dock = HBoxContainer.new()
	_deck_dock.name = "DeckDock"
	_deck_dock.add_theme_constant_override("separation", 6)
	_run_box.add_child(_deck_dock)
	_undo_button = _make_small_button()
	_undo_button.text = "ОТМЕНА [Z]"
	_undo_button.add_theme_font_size_override("font_size", 10)
	_undo_button.tooltip_text = "Отменить последний ход; Две отмены на весь забег"
	_undo_button.pressed.connect(_on_undo_pressed)
	_undo_button.disabled = true
	_deck_dock.add_child(_undo_button)


func _build_deck_popup() -> void:
	_side_panel = PanelContainer.new()
	_side_panel.name = "DeckPopup"
	_side_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_CYAN, 12, 10))
	_surface.add_child(_side_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_side_panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)
	_deck_header_label = _make_label("КОЛОДА 0 / %d" % RunState.MAX_DECK_SIZE, 12, COLOR_WHITE)
	header.add_child(_deck_header_label)
	_deck_pips = HBoxContainer.new()
	_deck_pips.add_theme_constant_override("separation", 4)
	header.add_child(_deck_pips)
	_run_total_label = _make_label("ОЧКИ ЗАБЕГА: 0", 10, COLOR_YELLOW)
	_run_total_label.clip_text = true
	_run_total_label.custom_minimum_size.x = 170
	header.add_child(_run_total_label)
	var hint := _make_label("Наведи: эффект / Нажми: закрепить", 9, COLOR_MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.clip_text = true
	header.add_child(hint)
	_deck_scroll = ScrollContainer.new()
	_deck_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_deck_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_deck_scroll)
	_deck_content = VBoxContainer.new()
	_deck_content.add_theme_constant_override("separation", 0)
	_deck_scroll.add_child(_deck_content)


func _build_menu_button() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_run_box.add_child(row)
	_deck_button = _make_small_button()
	_deck_button.text = "КОЛОДА 3/8"
	_deck_button.add_theme_font_size_override("font_size", 10)
	_deck_button.pressed.connect(_toggle_deck_popup)
	row.add_child(_deck_button)
	_menu_button = _make_small_button()
	_menu_button.name = "MenuButton"
	_menu_button.text = "МЕНЮ [ESC]"
	_menu_button.add_theme_font_size_override("font_size", 10)
	_menu_button.pressed.connect(_on_menu_pressed)
	row.add_child(_menu_button)

	_guide_button = _make_small_button()
	_guide_button.name = "ModifierGuideButton"
	_guide_button.text = "ЧТО ЕСТЬ ЧТО  [F1]"
	_guide_button.tooltip_text = "Памятка: значки клеток и настоящие примеры фишек"
	_guide_button.pressed.connect(func() -> void: modifier_guide_requested.emit())
	_run_box.add_child(_guide_button)


func _build_aim_panel() -> void:
	_aim_panel = PanelContainer.new()
	_aim_panel.name = "AimPanel"
	_aim_panel.anchor_left = 0.0
	_aim_panel.anchor_right = 0.0
	_aim_panel.anchor_top = 1.0
	_aim_panel.anchor_bottom = 1.0
	_aim_panel.add_theme_stylebox_override("panel", _make_panel_style(COLOR_CYAN, 16, 12))
	_aim_panel.visible = false
	_surface.add_child(_aim_panel)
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
	var header := _make_label("ПОДТВЕРДИ ХОД", 12, COLOR_CYAN)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header)
	header_row.add_child(_make_label("БЕЗ КАСКАДОВ", 9, COLOR_MUTED))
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
	_aim_total_label = _make_label("", 15, COLOR_YELLOW)
	_aim_total_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_aim_total_label.max_lines_visible = 2
	_aim_total_label.custom_minimum_size.y = 36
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
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.custom_minimum_size = Vector2(0.0, 34.0)
	UiStyle.style_secondary_button(cancel_button, 13)
	cancel_button.pressed.connect(func() -> void: cancel_move_requested.emit())
	buttons.add_child(cancel_button)
	_aim_confirm_button = Button.new()
	_aim_confirm_button.text = "СДЕЛАТЬ ХОД (SPACE)"
	_aim_confirm_button.focus_mode = Control.FOCUS_NONE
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
	if _surface == null: return
	var viewport_size := get_viewport().get_visible_rect().size
	var factor := HudLayout.ui_scale(viewport_size)
	_surface.scale = Vector2.ONE * factor
	_surface.size = viewport_size / factor
	var extent := _surface.size
	_run_panel.position = Vector2(16, 16)
	_run_panel.size = Vector2(HudLayout.RAIL_WIDTH, extent.y - 32)
	_side_panel.position = Vector2(HudLayout.HAND_LEFT, 16)
	_side_panel.size = Vector2(extent.x - HudLayout.HAND_LEFT - HudLayout.RIGHT_WIDTH - 48, HudLayout.HAND_HEIGHT)
	var card_width := clampf((_side_panel.size.x - 54.0) / 6.0, 80.0, 132.0)
	if not is_equal_approx(card_width, _hand_card_width):
		_hand_card_width = card_width
		update_deck.call_deferred(_last_card_ids, _last_relic_ids, _last_card_progress)
	_right_panel.position = Vector2(extent.x - HudLayout.RIGHT_WIDTH - 16, 16)
	_right_panel.size = Vector2(HudLayout.RIGHT_WIDTH, extent.y - 32)
	_toast.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_toast.position = Vector2(HudLayout.HAND_LEFT + 32, HudLayout.BOARD_TOP + 4)
	_toast.size = Vector2(maxf(extent.x - HudLayout.HAND_LEFT - HudLayout.RIGHT_WIDTH - 96, 200), 42)
	for panel in [_run_panel, _side_panel, _right_panel, _toast]:
		if panel != null:
			panel.pivot_offset = panel.size * 0.5
	_layout_aim_panel()
	_fit_relics_scroll.call_deferred()


func _layout_aim_panel() -> void:
	if _aim_panel == null or _surface == null: return
	_aim_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_aim_panel.position = Vector2(HudLayout.HAND_LEFT, _surface.size.y - 152)
	_aim_panel.size = Vector2(_surface.size.x - HudLayout.HAND_LEFT - HudLayout.RIGHT_WIDTH - 32, 136)
	_aim_panel.pivot_offset = _aim_panel.size * 0.5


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
			var group_text := "%s: %d ФИШЕК%s" % [
				str(group.get("color_name", "ГРУППА")),
				int(group.get("cells", 0)),
				status_note,
			]
			_aim_lines.add_child(_make_label(group_text, 13, color.lightened(0.18)))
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


func set_score_numbers(chips: int, mult: float) -> void:
	if _chips_label != null:
		_set_number(_chips_label, maxi(chips, 0), 26)
	if _mult_label != null:
		_mult_label.text = UiStyle.format_multiplier(maxf(mult, 1.0))
		_mult_label.add_theme_font_size_override("font_size", 26 if _mult_label.text.length() < 7 else 20)


func reset_score_numbers() -> void:
	set_score_numbers(0, 1)
	_last_formula_text = "СОБЕРИ ГРУППУ ИЗ 3+ ФИШЕК"
	_last_formula_color = COLOR_CYAN
	_info_active = false
	_preview_active = false
	_terminal_status = ""
	_formula_label.text = _last_formula_text
	_formula_label.add_theme_color_override("font_color", _last_formula_color)
	_refresh_terminal()


func _build_card_row(card: CardResource, count: int, progress: Dictionary = {}) -> CardView:
	var accent := UiStyle.card_accent(card.color, Color(1.0, 0.81, 0.46, 1.0)).lightened(0.02)
	var merge_level := int(progress.get("merge_level", 0))
	var card_view := CardView.new()
	card_view.setup({
		"compact": true,
		"small": true,
		"width": _hand_card_width,
		"expand": false,
		"kind": "КАРТА",
		"title": card.display_name,
		"card_id": card.id,
		"icon_color": card.color,
		"tier": card.tier,
		"effect_type": String(card.effect_type),
		"accent": accent,
		"name_color": accent.lightened(0.24),
		"badges": _card_badges(card, merge_level),
		"description": DeckManager.card_description_with_progress(card, progress),
		"count": count,
		"art_height": 100.0,
	})
	_card_rows[card.id] = card_view
	if not _card_copies.has(card.id): _card_copies[card.id] = []
	_card_copies[card.id].append(card_view)
	return card_view


static func _card_badges(card: CardResource, merge_level: int = 0) -> String:
	var parts: Array[String] = []
	if card.chips_bonus > 0:
		parts.append("СИЛА +%d" % card.chips_bonus)
	if card.mult_bonus > 0:
		parts.append("МНОЖИТЕЛЬ +%d" % card.mult_bonus)
	if card.tier == CardResource.TierValue.ENHANCED:
		parts.append("ГРУППА 4+")
	elif card.tier == CardResource.TierValue.RARE:
		parts.append("ГРУППА 5+ / СЛОЖНАЯ")
	if merge_level > 0:
		parts.append("СЛИЯНИЕ x%d" % merge_level)
	return " / ".join(parts)


func _make_card_row_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.078, 0.066, 0.16, 0.8)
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
	style.bg_color = Color(0.038, 0.034, 0.09, 0.52)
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
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0.0, 36.0)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.93, 0.92, 0.99, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.64, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.64, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.52, 0.49, 0.68, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.07, 0.17, 0.82)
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


func _set_number(label: Label, value: int, maximum_font_size: int) -> void:
	label.text = UiStyle.format_number(value)
	label.tooltip_text = label.text
	var available := maxf(label.size.x, 90.0)
	var font := label.get_theme_font("font")
	var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, maximum_font_size).x
	var font_size := clampi(int(float(maximum_font_size) * available / maxf(text_width, 1)), 12, maximum_font_size)
	label.add_theme_font_size_override("font_size", font_size)


func set_combo_heat(depth: int, hits: int) -> void:
	var heat := clampf(float(maxi(depth - 1, hits - 2)) / 7.0, 0.0, 1.0)
	_combo_heat = heat
	_apply_combo_heat()


func show_turn_summary(points: int, waves: int, groups: int) -> void:
	_last_formula_text = "ЗА ХОД: +%s / ВОЛН: %d / ГРУПП: %d" % [UiStyle.format_number(points), waves, groups]
	_last_formula_color = COLOR_YELLOW
	_formula_label.text = _last_formula_text
	_formula_label.tooltip_text = "Сумма всех групп, взрывов и бонусов за этот ход; Сила и множитель выше — последняя группа"
	_formula_label.add_theme_color_override("font_color", COLOR_YELLOW)
	_info_active = false
	_terminal_status = ""
	_refresh_terminal()


func set_effect_intensity(value: float) -> void:
	_heat_scale = clampf(value, 0.0, 1.0)
	_apply_combo_heat()


func _apply_combo_heat() -> void:
	for fire_material in _heat_materials:
		fire_material.set_shader_parameter("heat", _combo_heat * _heat_scale)


func update_engines(state: RunState) -> void:
	if _engine_status == null or state == null:
		return
	var status := state.engine_status_text()
	_engine_status.visible = not status.is_empty()
	_engine_status.text = "[color=#ffc264]ДВИГАТЕЛИ СБОРКИ[/color]\n" + status
