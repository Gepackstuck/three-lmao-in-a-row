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
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(1080.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 18, 14))
	center.add_child(_panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	_panel.add_child(columns)
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size = Vector2(214.0, 0.0)
	sidebar.add_theme_constant_override("separation", 8)
	columns.add_child(sidebar)
	var sign_panel := PanelContainer.new()
	sign_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 8))
	sidebar.add_child(sign_panel)
	var sign_box := VBoxContainer.new()
	sign_box.add_theme_constant_override("separation", 2)
	sign_panel.add_child(sign_box)
	_title_label = UiStyle.make_label("ВЫБЕРИ ЭТАЖ", 23, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_box.add_child(_title_label)
	_subtitle_label = UiStyle.make_label("", 11, UiStyle.COLOR_MUTED)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sign_box.add_child(_subtitle_label)
	var track_panel := PanelContainer.new()
	track_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 8))
	sidebar.add_child(track_panel)
	var track_box := VBoxContainer.new()
	track_box.add_theme_constant_override("separation", 4)
	track_panel.add_child(track_box)
	track_box.add_child(UiStyle.make_label("ТРЕК АКТА", 11, UiStyle.COLOR_CYAN))
	_track_row = HBoxContainer.new()
	_track_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_track_row.add_theme_constant_override("separation", 4)
	track_box.add_child(_track_row)
	var sidebar_spacer := Control.new()
	sidebar_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(sidebar_spacer)
	var hint_panel := PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_PINK, 8))
	sidebar.add_child(hint_panel)
	var hint := ColorText.make_label(
		"БОССА ПРОПУСТИТЬ НЕЛЬЗЯ.\nВЫБОР ДЕЙСТВУЕТ ДО КОНЦА ЗАБЕГА.",
		11,
		UiStyle.COLOR_MUTED
	)
	hint_panel.add_child(hint)
	_options_row = HBoxContainer.new()
	_options_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_options_row.add_theme_constant_override("separation", 12)
	columns.add_child(_options_row)
	UiStyle.attach_viewport_fit(_panel, 12.0)


func show_options(options: Array[RouteOption], act: int, floor_number: int, max_floors: int) -> void:
	var max_acts := (max_floors + 3) / 4
	var next_floor := mini(floor_number + 1, max_floors)
	_title_label.text = "ВЫБЕРИ ЭТАЖ"
	_subtitle_label.text = "АКТ %d/%d / ПРОЙДЕН %d ИЗ %d / ДАЛЬШЕ %d" % [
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
	UiStyle.apply_viewport_fit(_panel)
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
			style.bg_color = Color(0.11, 0.24, 0.17, 0.95)
			style.border_color = UiStyle.COLOR_GREEN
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
		style.corner_radius_top_left = 7
		style.corner_radius_top_right = 7
		style.corner_radius_bottom_right = 7
		style.corner_radius_bottom_left = 7
		style.content_margin_left = 5.0
		style.content_margin_right = 5.0
		style.content_margin_top = 2.0
		style.content_margin_bottom = 2.0
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", style)
		chip.tooltip_text = "ЭТАЖ %d" % node_floor
		var text := "%d" % node_floor
		if is_done:
			text = "ГОТОВО"
		elif is_boss:
			text = "Б%d" % node_floor
		var label := UiStyle.make_label(text, 11, accent if not is_done else UiStyle.COLOR_GREEN)
		chip.add_child(label)
		_track_row.add_child(chip)


func hide_screen() -> void:
	visible = false


func _build_option_card(option: RouteOption, index: int) -> PanelContainer:
	var accent := _accent_for(option.kind)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 386.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 12))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var kind_label := UiStyle.make_label(_kind_label(option.kind), 11, accent.lightened(0.18))
	kind_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kind_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(kind_label)
	var emblem_row := HBoxContainer.new()
	emblem_row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(emblem_row)
	var emblem_panel := PanelContainer.new()
	var emblem_style := StyleBoxFlat.new()
	emblem_style.bg_color = Color(accent.r * 0.2, accent.g * 0.2, accent.b * 0.26, 0.96)
	emblem_style.border_color = accent
	emblem_style.border_width_left = 2
	emblem_style.border_width_top = 2
	emblem_style.border_width_right = 2
	emblem_style.border_width_bottom = 2
	emblem_style.corner_radius_top_left = 36
	emblem_style.corner_radius_top_right = 36
	emblem_style.corner_radius_bottom_right = 36
	emblem_style.corner_radius_bottom_left = 36
	emblem_style.content_margin_left = 8.0
	emblem_style.content_margin_right = 8.0
	emblem_style.content_margin_top = 8.0
	emblem_style.content_margin_bottom = 8.0
	emblem_panel.add_theme_stylebox_override("panel", emblem_style)
	emblem_row.add_child(emblem_panel)
	var icon := CardIcon.new().setup(_icon_type(option.kind), 56.0)
	emblem_panel.add_child(icon)
	var title_text := option.title
	if option.kind == RouteOption.Kind.BOSS and not option.boss_name.is_empty():
		title_text = option.boss_name
	var title := UiStyle.make_label(title_text, 21, UiStyle.COLOR_WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	if option.preview_target > 0:
		var target_text := "ЦЕЛЬ: %d" % option.preview_target
		if option.kind == RouteOption.Kind.SKIP:
			target_text = "ЦЕЛЬ ЭТАЖА %d: %d" % [option.target_floor, option.preview_target]
			if option.target_growth_percent != 0:
				target_text += " (%+d%% К ОБЫЧНОМУ %d)" % [
					option.target_growth_percent,
					option.skipped_floor,
				]
		elif option.target_growth_percent > 0:
			target_text += " (+%d%% К ОБЫЧНОМУ)" % option.target_growth_percent
		var target_label := UiStyle.make_label(target_text, 14, accent.lightened(0.2))
		target_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		target_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(target_label)
	var description := ColorText.make_label(option.description, 12, UiStyle.COLOR_MUTED)
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	if option.kind == RouteOption.Kind.BOSS and not option.boss_description.is_empty():
		var threat_panel := PanelContainer.new()
		threat_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_PINK, 7))
		box.add_child(threat_panel)
		var threat_box := VBoxContainer.new()
		threat_box.add_theme_constant_override("separation", 1)
		threat_panel.add_child(threat_box)
		threat_box.add_child(UiStyle.make_label("МЕХАНИКА БОССА", 11, UiStyle.COLOR_PINK))
		var threat_text := ColorText.make_label(option.boss_description, 11, UiStyle.COLOR_WHITE)
		threat_box.add_child(threat_text)
	if option.kind == RouteOption.Kind.SKIP:
		var loss_panel := PanelContainer.new()
		loss_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_RED, 7))
		box.add_child(loss_panel)
		var loss_box := VBoxContainer.new()
		loss_box.add_theme_constant_override("separation", 1)
		loss_panel.add_child(loss_box)
		var loss_header := UiStyle.make_label("ТЕРЯЕШЬ:", 11, UiStyle.COLOR_RED.lightened(0.2))
		loss_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		loss_box.add_child(loss_header)
		var loss_text := ColorText.make_label(
			"ЗОЛОТО ЭТАЖА: %d, ДИЛЕММУ, ОЧКИ И МЕТУ ЗА ЭТАЖ" % option.skipped_gold_loss,
			10,
			UiStyle.COLOR_WHITE
		)
		loss_box.add_child(loss_text)
		var tag_panel := PanelContainer.new()
		tag_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_GREEN, 7))
		box.add_child(tag_panel)
		var tag_box := VBoxContainer.new()
		tag_box.add_theme_constant_override("separation", 1)
		tag_panel.add_child(tag_box)
		var tag_header := UiStyle.make_label("ВЗАМЕН: %s" % option.tag_title, 12, UiStyle.COLOR_GREEN)
		tag_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tag_box.add_child(tag_header)
		var tag_description := ColorText.make_label(option.tag_description, 10, UiStyle.COLOR_WHITE)
		tag_box.add_child(tag_description)
		if not option.skip_penalty_text.is_empty():
			var penalty_label := ColorText.make_label(option.skip_penalty_text, 10, UiStyle.COLOR_PINK)
			tag_box.add_child(penalty_label)
	elif option.kind == RouteOption.Kind.ELITE:
		var deal_panel := PanelContainer.new()
		deal_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 7))
		box.add_child(deal_panel)
		var deal_box := VBoxContainer.new()
		deal_box.add_theme_constant_override("separation", 1)
		deal_panel.add_child(deal_box)
		deal_box.add_child(UiStyle.make_label("СДЕЛКА:", 11, UiStyle.COLOR_YELLOW))
		var deal_text := ColorText.make_label(
			"РИСК: +%d%% ЦЕЛИ, СЛУЧАЙНОЕ ПРОКЛЯТИЕ И 2 ПРАВИЛА / ВЫГОДА: +%d ЗОЛОТА И РЕЛИКВИЯ" % [
				option.target_growth_percent,
				option.elite_gold_bonus,
			],
			10,
			UiStyle.COLOR_WHITE
		)
		deal_box.add_child(deal_text)
	var button := Button.new()
	button.text = _button_text(option.kind)
	button.custom_minimum_size = Vector2(0.0, 44.0)
	UiStyle.style_button(button, 15, accent if option.kind != RouteOption.Kind.SKIP else UiStyle.COLOR_GREEN)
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
			return "МИНИ-БОСС: ВЫСОКАЯ ЦЕЛЬ, ПРОКЛЯТИЕ И РЕЛИКВИЯ"
		RouteOption.Kind.BOSS:
			return "БОСС АКТА"
		RouteOption.Kind.SKIP:
			return "ПРОПУСК / БЕЗ НАГРАДЫ И МАГАЗИНА"
	return "ОБЫЧНЫЙ ЭТАЖ"


static func _button_text(kind: RouteOption.Kind) -> String:
	match kind:
		RouteOption.Kind.ELITE:
			return "В БОЙ С МИНИ-БОССОМ"
		RouteOption.Kind.BOSS:
			return "В БОЙ С БОССОМ"
		RouteOption.Kind.SKIP:
			return "ПРОПУСТИТЬ ЭТАЖ"
	return "ВЫБРАТЬ ЭТАЖ"
