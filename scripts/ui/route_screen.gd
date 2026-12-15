class_name RouteScreen
extends CanvasLayer

signal route_chosen(option: RouteOption)

var _panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _track_row: HBoxContainer
var _options_row: HBoxContainer
var _normal_preview_target: int = 0


func _ready() -> void:
	layer = 21
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(UiStyle.make_dim_rect())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 50)
	margin.add_theme_constant_override("margin_right", 50)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(980.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 20, 20))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	_title_label = UiStyle.make_label("ВЫБЕРИ СЛЕДУЮЩИЙ ЭТАЖ", 30, UiStyle.COLOR_CYAN)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)
	_subtitle_label = UiStyle.make_label("", 14, UiStyle.COLOR_MUTED)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_subtitle_label)
	_track_row = HBoxContainer.new()
	_track_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_track_row.add_theme_constant_override("separation", 8)
	box.add_child(_track_row)
	_options_row = HBoxContainer.new()
	_options_row.add_theme_constant_override("separation", 14)
	box.add_child(_options_row)
	var hint := UiStyle.make_label("БОССА ПРОПУСТИТЬ НЕЛЬЗЯ / ВЫБОР ДЕЙСТВУЕТ ДО КОНЦА ЗАБЕГА", 11, UiStyle.COLOR_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func show_options(options: Array[RouteOption], act: int, floor_number: int, max_floors: int) -> void:
	var max_acts := (max_floors + 3) / 4
	var next_floor := mini(floor_number + 1, max_floors)
	_title_label.text = "ВЫБЕРИ СЛЕДУЮЩИЙ ЭТАЖ"
	_subtitle_label.text = "АКТ %d/%d / СЕЙЧАС ПРОЙДЕН ЭТАЖ %d ИЗ %d / ДАЛЬШЕ ЭТАЖ %d" % [
		act,
		max_acts,
		floor_number,
		max_floors,
		next_floor,
	]
	_build_track(act, floor_number, max_floors)
	_normal_preview_target = 0
	for option in options:
		if option.kind == RouteOption.Kind.NORMAL and option.preview_target > 0:
			_normal_preview_target = option.preview_target
			break
	UiStyle.clear_children(_options_row)
	for index in options.size():
		_options_row.add_child(_build_option_card(options[index], index))
	visible = true
	UiStyle.play_panel_intro(_panel)


func _build_track(act: int, floor_number: int, max_floors: int) -> void:
	UiStyle.clear_children(_track_row)
	var act_start := (act - 1) * 4 + 1
	var act_end := mini(act * 4, max_floors)
	for node_floor in range(act_start, act_end + 1):
		var is_next := node_floor == floor_number + 1
		var is_done := node_floor <= floor_number
		var is_boss := node_floor % FloorGenerator.BOSS_FLOOR_INTERVAL == 0 \
			or node_floor == FloorGenerator.FINAL_FLOOR
		var accent := UiStyle.COLOR_PINK if is_boss else UiStyle.COLOR_CYAN
		var style := StyleBoxFlat.new()
		if is_done:
			style.bg_color = Color(0.18, 0.16, 0.28, 0.95)
			style.border_color = Color(0.5, 0.46, 0.68, 0.6)
		elif is_next:
			style.bg_color = Color(accent.r * 0.32, accent.g * 0.32, accent.b * 0.32, 0.95)
			style.border_color = accent
		else:
			style.bg_color = Color(0.08, 0.07, 0.16, 0.9)
			style.border_color = Color(accent.r, accent.g, accent.b, 0.35)
		style.border_width_left = 1
		style.border_width_top = 2 if is_next else 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		style.corner_radius_top_left = 8
		style.corner_radius_top_right = 8
		style.corner_radius_bottom_right = 8
		style.corner_radius_bottom_left = 8
		style.content_margin_left = 10.0
		style.content_margin_right = 10.0
		style.content_margin_top = 3.0
		style.content_margin_bottom = 3.0
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", style)
		var text := "ЭТАЖ %d" % node_floor
		if is_boss:
			text = "БОСС %d" % node_floor
		var label := UiStyle.make_label(text, 11, accent if not is_done else UiStyle.COLOR_MUTED)
		chip.add_child(label)
		_track_row.add_child(chip)


func hide_screen() -> void:
	visible = false


func _build_option_card(option: RouteOption, index: int) -> PanelContainer:
	var accent := _accent_for(option.kind)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 336.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	box.add_child(top_row)
	var icon := CardIcon.new().setup(_icon_type(option.kind), 44.0)
	icon.modulate = accent.lightened(0.15)
	top_row.add_child(icon)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	top_row.add_child(title_box)
	title_box.add_child(UiStyle.make_label(_kind_label(option.kind), 12, accent.lightened(0.18)))
	var title := UiStyle.make_label(option.title, 23, UiStyle.COLOR_WHITE)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(title)
	if option.preview_target > 0:
		var target_text := "ЦЕЛЬ: %d" % option.preview_target
		if option.kind == RouteOption.Kind.SKIP:
			target_text = "ЦЕЛЬ ЭТАЖА %d: %d" % [option.target_floor, option.preview_target]
			if option.target_growth_percent != 0:
				target_text += " (%+d%% К ОБЫЧНОМУ ЭТАЖУ %d)" % [
					option.target_growth_percent,
					option.skipped_floor,
				]
		elif option.target_growth_percent > 0:
			target_text += " (+%d%% К ОБЫЧНОМУ ЭТАЖУ)" % option.target_growth_percent
		box.add_child(UiStyle.make_label(target_text, 14, accent.lightened(0.15)))
	var description := UiStyle.make_label(option.description, 13, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	if option.kind == RouteOption.Kind.SKIP:
		var loss_panel := PanelContainer.new()
		loss_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_RED, 8))
		box.add_child(loss_panel)
		var loss_box := VBoxContainer.new()
		loss_box.add_theme_constant_override("separation", 1)
		loss_panel.add_child(loss_box)
		loss_box.add_child(UiStyle.make_label("ТЕРЯЕШЬ:", 12, UiStyle.COLOR_RED.lightened(0.2)))
		var loss_text := UiStyle.make_label(
			"ЗОЛОТО ЭТАЖА ~%d, НАГРАДУ 1 ИЗ 3, МАГАЗИН, ОЧКИ И МЕТУ ЗА ЭТАЖ" % option.skipped_gold_loss,
			11,
			UiStyle.COLOR_WHITE
		)
		loss_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		loss_box.add_child(loss_text)
		var tag_panel := PanelContainer.new()
		tag_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_GREEN, 8))
		box.add_child(tag_panel)
		var tag_box := VBoxContainer.new()
		tag_box.add_theme_constant_override("separation", 1)
		tag_panel.add_child(tag_box)
		tag_box.add_child(UiStyle.make_label("ВЗАМЕН: %s" % option.tag_title, 13, UiStyle.COLOR_GREEN))
		var tag_description := UiStyle.make_label(option.tag_description, 11, UiStyle.COLOR_WHITE)
		tag_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tag_box.add_child(tag_description)
	elif option.kind == RouteOption.Kind.ELITE:
		var deal_panel := PanelContainer.new()
		deal_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 8))
		box.add_child(deal_panel)
		var deal_box := VBoxContainer.new()
		deal_box.add_theme_constant_override("separation", 1)
		deal_panel.add_child(deal_box)
		deal_box.add_child(UiStyle.make_label("СДЕЛКА:", 12, UiStyle.COLOR_YELLOW))
		var deal_text := UiStyle.make_label(
			"РИСК: +%d%% ЦЕЛИ И СЛУЧАЙНОЕ ПРОКЛЯТИЕ / ВЫГОДА: РЕЛИКВИЯ В НАГРАДЕ И +%d ЗОЛОТА ЗА ПРОХОЖДЕНИЕ" % [
				option.target_growth_percent,
				option.elite_gold_bonus,
			],
			11,
			UiStyle.COLOR_WHITE
		)
		deal_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		deal_box.add_child(deal_text)
	var button := Button.new()
	button.text = _button_text(option.kind)
	UiStyle.style_button(button, 20, accent if option.kind != RouteOption.Kind.SKIP else UiStyle.COLOR_GREEN)
	button.pressed.connect(_on_option_pressed.bind(option))
	box.add_child(button)
	var fx := CardHoverFx.new()
	panel.add_child(fx)
	fx.setup(panel, accent, option.kind == RouteOption.Kind.BOSS, float(index) * 0.05)
	return panel


func _on_option_pressed(option: RouteOption) -> void:
	route_chosen.emit(option)


static func _accent_for(kind: RouteOption.Kind) -> Color:
	match kind:
		RouteOption.Kind.ELITE:
			return UiStyle.COLOR_YELLOW
		RouteOption.Kind.BOSS:
			return UiStyle.COLOR_PINK
		RouteOption.Kind.SKIP:
			return UiStyle.COLOR_GREEN
	return UiStyle.COLOR_CYAN


static func _icon_type(kind: RouteOption.Kind) -> int:
	match kind:
		RouteOption.Kind.ELITE:
			return GridManager.PieceType.YELLOW
		RouteOption.Kind.BOSS:
			return GridManager.PieceType.RED
		RouteOption.Kind.SKIP:
			return GridManager.PieceType.GREEN
	return GridManager.PieceType.BLUE


static func _kind_label(kind: RouteOption.Kind) -> String:
	match kind:
		RouteOption.Kind.ELITE:
			return "МИНИ-БОСС: ЦЕЛЬ +12% И ПРОКЛЯТИЕ"
		RouteOption.Kind.BOSS:
			return "БОСС АКТА"
		RouteOption.Kind.SKIP:
			return "ПРОПУСК / БЕЗ НАГРАДЫ И МАГАЗИНА"
	return "ОБЫЧНЫЙ ЭТАЖ"


static func _button_text(kind: RouteOption.Kind) -> String:
	match kind:
		RouteOption.Kind.ELITE:
			return "СРАЗИТЬСЯ С МИНИ-БОССОМ"
		RouteOption.Kind.BOSS:
			return "СРАЗИТЬСЯ С БОССОМ"
		RouteOption.Kind.SKIP:
			return "ПРОПУСТИТЬ И ВЗЯТЬ ТЕГ"
	return "ИГРАТЬ ЭТАЖ"
