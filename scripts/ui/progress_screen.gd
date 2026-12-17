class_name ProgressScreen
extends CanvasLayer

signal closed
signal collection_requested

var _meta
var _currency_label: Label
var _stats_grid: GridContainer
var _totals_label: Label
var _achievements_header: Label
var _achievements_grid: GridContainer
var _scroll: ScrollContainer


func _ready() -> void:
	layer = 27
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(UiStyle.make_dim_rect())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1060.0, 616.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 18, 16))
	center.add_child(panel)
	UiStyle.attach_viewport_fit(panel, 14.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)
	var title := UiStyle.make_label("ПРОГРЕСС", 34, UiStyle.COLOR_CYAN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_currency_label = UiStyle.make_label("МОНЕТЫ МАСТЕРСКОЙ: 0", 18, UiStyle.COLOR_YELLOW)
	_currency_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_currency_label)
	box.add_child(UiStyle.make_label("СТАТИСТИКА ЗА ВСЕ ЗАБЕГИ И ДОСТИЖЕНИЯ", 13, UiStyle.COLOR_MUTED))
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 5
	_stats_grid.add_theme_constant_override("h_separation", 8)
	_stats_grid.add_theme_constant_override("v_separation", 8)
	box.add_child(_stats_grid)
	_totals_label = UiStyle.make_label("", 13, UiStyle.COLOR_MUTED)
	_totals_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_totals_label)
	var ach_header_row := HBoxContainer.new()
	ach_header_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(ach_header_row)
	_achievements_header = UiStyle.make_label("ДОСТИЖЕНИЯ", 19, UiStyle.COLOR_YELLOW)
	_achievements_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_header_row.add_child(_achievements_header)
	var hint := UiStyle.make_label("ОТКРЫТЫЕ ДОСТИЖЕНИЯ ПОКАЗЫВАЮТ ПРОГРЕСС", 12, UiStyle.COLOR_MUTED)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ach_header_row.add_child(hint)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_achievements_grid = GridContainer.new()
	_achievements_grid.columns = 2
	_achievements_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_achievements_grid.add_theme_constant_override("h_separation", 8)
	_achievements_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_achievements_grid)
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	box.add_child(footer_row)
	var footer_label := UiStyle.make_label(
		"СТАТИСТИКА И ДОСТИЖЕНИЯ СОХРАНЯЮТСЯ АВТОМАТИЧЕСКИ",
		13,
		UiStyle.COLOR_MUTED
	)
	footer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer_row.add_child(footer_label)
	var collection_button := Button.new()
	collection_button.text = "КОЛЛЕКЦИЯ КАРТ"
	collection_button.custom_minimum_size = Vector2(210.0, 0.0)
	UiStyle.style_secondary_button(collection_button, 18)
	collection_button.pressed.connect(func() -> void: collection_requested.emit())
	footer_row.add_child(collection_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ (ESC)"
	close_button.custom_minimum_size = Vector2(190.0, 0.0)
	UiStyle.style_button(close_button, 20)
	close_button.pressed.connect(_on_close_pressed)
	footer_row.add_child(close_button)


func show_progress(meta) -> void:
	if meta == null:
		return
	_meta = meta
	_currency_label.text = "МОНЕТЫ МАСТЕРСКОЙ: %d" % int(meta.meta_currency)
	_rebuild_stats()
	_rebuild_achievements()
	visible = true
	_scroll.scroll_vertical = 0


func hide_screen() -> void:
	visible = false


func _rebuild_stats() -> void:
	UiStyle.clear_children(_stats_grid)
	if _meta == null:
		return
	var meta = _meta
	var win_rate := float(meta.get_win_rate()) * 100.0
	var best_ascension := "-"
	if int(meta.best_ascension_cleared) >= 0:
		best_ascension = "A%d" % int(meta.best_ascension_cleared)
	_add_stat("ЗАБЕГОВ", str(int(meta.runs_played)), UiStyle.COLOR_WHITE)
	_add_stat("ПОБЕД", str(int(meta.wins)), UiStyle.COLOR_GREEN)
	_add_stat("ДОЛЯ ПОБЕД", "%.0f%%" % win_rate, UiStyle.COLOR_CYAN)
	_add_stat("ЛУЧШИЙ ЭТАЖ", "%d / 12" % int(meta.best_floor), UiStyle.COLOR_CYAN)
	_add_stat("ЛУЧШИЙ СЧЁТ", UiStyle.format_number(int(meta.best_run_score)), UiStyle.COLOR_YELLOW)
	_add_stat("СЕРИЯ ПОБЕД", "%d / %d" % [int(meta.win_streak), int(meta.best_win_streak)], UiStyle.COLOR_GREEN)
	_add_stat("СЕРИЯ ИСПЫТАНИЕ ДНЯ", "%d / %d" % [int(meta.daily_streak), int(meta.best_daily_streak)], UiStyle.COLOR_PINK)
	_add_stat("ИСПЫТАНИЕ ДНЯОВ", str(int(meta.daily_runs_played)), UiStyle.COLOR_PINK)
	_add_stat("ЛУЧШИЙ ИСПЫТАНИЕ ДНЯ", UiStyle.format_number(int(meta.best_daily_score)), UiStyle.COLOR_YELLOW)
	_add_stat("ЛУЧШАЯ СТАВКА", best_ascension, UiStyle.COLOR_PINK)
	var upgrade_levels := 0
	for upgrade_id in ["start_gold", "extra_gravity_charge", "shop_discount"]:
		upgrade_levels += int(meta.upgrade_level(upgrade_id))
	_totals_label.text = "ЭТАЖЕЙ ПРОЙДЕНО: %d / ЗОЛОТА СОБРАНО: %s / УЛУЧШЕНИЙ КУПЛЕНО: %d / МАКС; КОЛОДА: %d / МАКС; РЕЛИКВИЙ: %d" % [
		int(meta.total_floors_cleared),
		UiStyle.format_number(int(meta.total_gold)),
		upgrade_levels,
		int(meta.max_deck_size),
		int(meta.max_relic_count),
	]


func _add_stat(title: String, value: String, accent: Color) -> void:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0.0, 60.0)
	tile.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 8))
	_stats_grid.add_child(tile)
	var tile_box := VBoxContainer.new()
	tile_box.add_theme_constant_override("separation", 0)
	tile.add_child(tile_box)
	tile_box.add_child(UiStyle.make_label(title, 11, UiStyle.COLOR_MUTED))
	var value_label := UiStyle.make_label(value, 19, accent)
	value_label.clip_text = true
	tile_box.add_child(value_label)


func _rebuild_achievements() -> void:
	UiStyle.clear_children(_achievements_grid)
	if _meta == null:
		return
	var achievements: Array[Dictionary] = _meta.get_achievements()
	var unlocked_count := 0
	for achievement in achievements:
		if bool(achievement.get("unlocked", false)):
			unlocked_count += 1
	_achievements_header.text = "ДОСТИЖЕНИЯ: %d / %d" % [unlocked_count, achievements.size()]
	var index := 0
	for achievement in achievements:
		_achievements_grid.add_child(_build_achievement(achievement, index))
		index += 1


func _build_achievement(achievement: Dictionary, index: int) -> PanelContainer:
	var unlocked := bool(achievement.get("unlocked", false))
	var accent := UiStyle.COLOR_GREEN if unlocked else Color(0.48, 0.45, 0.68, 1.0)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 62.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var icon := CardIcon.new().setup(-1, 34.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.modulate = accent
	row.add_child(icon)
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 0)
	row.add_child(text_box)
	text_box.add_child(UiStyle.make_label(str(achievement.get("name", "")), 17, accent))
	var description := UiStyle.make_label(str(achievement.get("description", "")), 12, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(description)
	var status_box := VBoxContainer.new()
	status_box.custom_minimum_size = Vector2(86.0, 0.0)
	status_box.alignment = BoxContainer.ALIGNMENT_CENTER
	status_box.add_theme_constant_override("separation", 0)
	row.add_child(status_box)
	var status_text := "ОТКРЫТО" if unlocked else str(achievement.get("progress", ""))
	var status_label := UiStyle.make_label(status_text, 13, accent)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_box.add_child(status_label)
	if unlocked:
		var progress_label := UiStyle.make_label(str(achievement.get("progress", "")), 12, UiStyle.COLOR_MUTED)
		progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_box.add_child(progress_label)
	return panel


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
