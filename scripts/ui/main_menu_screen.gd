class_name MainMenuScreen
extends CanvasLayer

signal new_run_requested
signal continue_requested
signal daily_requested
signal leaderboard_requested
signal progress_requested
signal workshop_requested
signal tutorial_requested
signal ascension_changed(level: int)
signal sound_toggled
signal quit_requested

const ASCENSION_MAX_LEVEL := 5

var _meta
var _currency_label: Label
var _ascension_badge: Label
var _stats_grid: GridContainer
var _daily_label: Label
var _daily_best_label: Label
var _totals_label: Label
var _ascension_label: Label
var _ascension_hint: Label
var _ascension_minus: Button
var _ascension_plus: Button
var _continue_button: Button
var _new_run_button: Button
var _daily_button: Button
var _sound_button: Button
var _run_active := false
var _muted := false
var _ascension_locked := true
var _current_ascension := 0


func _ready() -> void:
	layer = 24
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.012, 0.01, 0.035, 0.58)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1000.0, 500.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 20, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	box.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", -2)
	header.add_child(title_box)
	title_box.add_child(UiStyle.make_label("3 IN A ROW", 44, UiStyle.COLOR_YELLOW))
	title_box.add_child(UiStyle.make_label("GRAVITY LEVER / MATCH-3", 15, UiStyle.COLOR_CYAN))
	var header_right := VBoxContainer.new()
	header_right.add_theme_constant_override("separation", 0)
	header_right.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(header_right)
	_currency_label = UiStyle.make_label("МЕТА-ВАЛЮТА: 0", 21, UiStyle.COLOR_CYAN)
	_currency_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header_right.add_child(_currency_label)
	_ascension_badge = UiStyle.make_label("ИСПЫТАНИЕ: A0", 15, UiStyle.COLOR_PINK)
	_ascension_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header_right.add_child(_ascension_badge)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.58, 0.86, 1.0, 0.22)
	box.add_child(divider)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.05
	body.add_child(left)
	left.add_child(UiStyle.make_label("ТВОЙ ПРОГРЕСС", 15, UiStyle.COLOR_MUTED))
	_stats_grid = GridContainer.new()
	_stats_grid.columns = 3
	_stats_grid.add_theme_constant_override("h_separation", 8)
	_stats_grid.add_theme_constant_override("v_separation", 8)
	left.add_child(_stats_grid)
	var daily_panel := PanelContainer.new()
	daily_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_PINK, 10))
	left.add_child(daily_panel)
	var daily_box := VBoxContainer.new()
	daily_box.add_theme_constant_override("separation", 0)
	daily_panel.add_child(daily_box)
	_daily_label = UiStyle.make_label("ДЕЙЛИ-ЗАБЕГ", 14, UiStyle.COLOR_PINK)
	daily_box.add_child(_daily_label)
	_daily_best_label = UiStyle.make_label("ЛУЧШИЙ РЕЗУЛЬТАТ СЕГОДНЯ: 0", 16, UiStyle.COLOR_WHITE)
	daily_box.add_child(_daily_best_label)
	var ascension_panel := PanelContainer.new()
	ascension_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 10))
	left.add_child(ascension_panel)
	var ascension_row := HBoxContainer.new()
	ascension_row.add_theme_constant_override("separation", 8)
	ascension_panel.add_child(ascension_row)
	var ascension_text_box := VBoxContainer.new()
	ascension_text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ascension_text_box.add_theme_constant_override("separation", 0)
	ascension_row.add_child(ascension_text_box)
	_ascension_label = UiStyle.make_label("ИСПЫТАНИЕ: A0 / 5", 16, UiStyle.COLOR_YELLOW)
	ascension_text_box.add_child(_ascension_label)
	_ascension_hint = UiStyle.make_label("", 12, UiStyle.COLOR_MUTED)
	_ascension_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ascension_text_box.add_child(_ascension_hint)
	_ascension_minus = Button.new()
	_ascension_minus.text = "-"
	UiStyle.style_secondary_button(_ascension_minus, 18)
	_ascension_minus.pressed.connect(_on_ascension_minus)
	ascension_row.add_child(_ascension_minus)
	_ascension_plus = Button.new()
	_ascension_plus.text = "+"
	UiStyle.style_secondary_button(_ascension_plus, 18)
	_ascension_plus.pressed.connect(_on_ascension_plus)
	ascension_row.add_child(_ascension_plus)
	_totals_label = UiStyle.make_label("", 12, UiStyle.COLOR_MUTED)
	_totals_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_totals_label)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 9)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UiStyle.make_label("ГЛАВНОЕ МЕНЮ", 15, UiStyle.COLOR_MUTED))
	_continue_button = Button.new()
	_continue_button.text = "ПРОДОЛЖИТЬ ЗАБЕГ"
	_continue_button.custom_minimum_size = Vector2(0.0, 50.0)
	UiStyle.style_button(_continue_button, 24, UiStyle.COLOR_GREEN)
	_continue_button.pressed.connect(func() -> void: continue_requested.emit())
	right.add_child(_continue_button)
	_new_run_button = Button.new()
	_new_run_button.text = "НОВЫЙ ЗАБЕГ"
	_new_run_button.custom_minimum_size = Vector2(0.0, 54.0)
	UiStyle.style_button(_new_run_button, 26, UiStyle.COLOR_YELLOW)
	_new_run_button.pressed.connect(func() -> void: new_run_requested.emit())
	right.add_child(_new_run_button)
	_daily_button = Button.new()
	_daily_button.text = "ДЕЙЛИ-ЗАБЕГ"
	_daily_button.custom_minimum_size = Vector2(0.0, 46.0)
	UiStyle.style_button(_daily_button, 22, UiStyle.COLOR_PINK)
	_daily_button.pressed.connect(func() -> void: daily_requested.emit())
	right.add_child(_daily_button)
	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 8)
	right.add_child(progress_row)
	var leaderboard_button := Button.new()
	leaderboard_button.text = "ЛИДЕРБОРД"
	leaderboard_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(leaderboard_button, 18)
	leaderboard_button.pressed.connect(func() -> void: leaderboard_requested.emit())
	progress_row.add_child(leaderboard_button)
	var progress_button := Button.new()
	progress_button.text = "ПРОГРЕСС"
	progress_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(progress_button, 18)
	progress_button.pressed.connect(func() -> void: progress_requested.emit())
	progress_row.add_child(progress_button)
	var support_row := HBoxContainer.new()
	support_row.add_theme_constant_override("separation", 8)
	right.add_child(support_row)
	var workshop_button := Button.new()
	workshop_button.text = "МАСТЕРСКАЯ"
	workshop_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(workshop_button, 17)
	workshop_button.pressed.connect(func() -> void: workshop_requested.emit())
	support_row.add_child(workshop_button)
	var tutorial_button := Button.new()
	tutorial_button.text = "ОБУЧЕНИЕ"
	tutorial_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(tutorial_button, 17)
	tutorial_button.pressed.connect(func() -> void: tutorial_requested.emit())
	support_row.add_child(tutorial_button)
	var utility_row := HBoxContainer.new()
	utility_row.add_theme_constant_override("separation", 8)
	right.add_child(utility_row)
	_sound_button = Button.new()
	_sound_button.text = "ЗВУК: ВКЛ"
	_sound_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(_sound_button, 16)
	_sound_button.pressed.connect(func() -> void: sound_toggled.emit())
	utility_row.add_child(_sound_button)
	var quit_button := Button.new()
	quit_button.text = "ВЫХОД"
	quit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(quit_button, 16)
	quit_button.pressed.connect(func() -> void: quit_requested.emit())
	utility_row.add_child(quit_button)
	var footer := UiStyle.make_label(
		"РЕЙТИНГ, РЕКОРДЫ И ДОСТИЖЕНИЯ ХРАНЯТСЯ ЛОКАЛЬНО НА ЭТОМ УСТРОЙСТВЕ",
		12,
		UiStyle.COLOR_MUTED
	)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(footer)


func show_menu(meta, muted: bool = false, run_active: bool = false) -> void:
	if meta == null:
		return
	_meta = meta
	_muted = muted
	_run_active = run_active
	_currency_label.text = "МЕТА-ВАЛЮТА: %d" % int(meta.meta_currency)
	_current_ascension = int(meta.ascension_level)
	_ascension_locked = not bool(meta.ascension_unlocked())
	_ascension_badge.text = "ИСПЫТАНИЕ: A%d" % _current_ascension
	_ascension_label.text = "ИСПЫТАНИЕ: A%d / %d" % [_current_ascension, ASCENSION_MAX_LEVEL]
	if _ascension_locked:
		_ascension_hint.text = "ЗАКРЫТО ДО ПЕРВОЙ ПОБЕДЫ"
	else:
		_ascension_hint.text = "+8% К ЦЕЛИ ЗА УРОВЕНЬ, С 3 УРОВНЯ -1 ХОД"
	_ascension_minus.disabled = _ascension_locked or _current_ascension <= 0
	_ascension_plus.disabled = _ascension_locked or _current_ascension >= ASCENSION_MAX_LEVEL
	_continue_button.visible = _run_active
	_daily_button.text = "ДЕЙЛИ-ЗАБЕГ: %s" % str(meta.get_daily_date_key())
	_sound_button.text = "ЗВУК: ВЫКЛ" if _muted else "ЗВУК: ВКЛ"
	_currency_label.text = "МЕТА-ВАЛЮТА: %d" % int(meta.meta_currency)
	_rebuild_stats()
	var date_key := str(meta.get_daily_date_key())
	var today_best := int(meta.get_daily_best_for_date(date_key))
	_daily_label.text = "ДЕЙЛИ-ЗАБЕГ %s / СИД %d" % [date_key, int(meta.get_daily_seed())]
	_daily_best_label.text = "ЛУЧШИЙ РЕЗУЛЬТАТ СЕГОДНЯ: %s" % UiStyle.format_number(today_best)
	_totals_label.text = "ЭТАЖЕЙ ПРОЙДЕНО: %d / ЗОЛОТА СОБРАНО: %s / РЕЛИКВИЙ В ЛУЧШЕЙ СБОРКЕ: %d" % [
		int(meta.total_floors_cleared),
		UiStyle.format_number(int(meta.total_gold)),
		int(meta.max_relic_count),
	]
	visible = true


func hide_screen() -> void:
	visible = false


func _rebuild_stats() -> void:
	UiStyle.clear_children(_stats_grid)
	var meta = _meta
	if meta == null:
		return
	var win_rate := float(meta.get_win_rate()) * 100.0
	_add_stat("ПОБЕДЫ", "%d / %d" % [int(meta.wins), int(meta.runs_played)], UiStyle.COLOR_GREEN)
	_add_stat("ЛУЧШИЙ ЭТАЖ", "%d / 12" % int(meta.best_floor), UiStyle.COLOR_CYAN)
	_add_stat("РЕКОРД", UiStyle.format_number(int(meta.best_run_score)), UiStyle.COLOR_YELLOW)
	_add_stat("ВИНРЕЙТ", "%.0f%%" % win_rate, UiStyle.COLOR_CYAN)
	_add_stat("СЕРИЯ ПОБЕД", "%d / %d" % [int(meta.win_streak), int(meta.best_win_streak)], UiStyle.COLOR_GREEN)
	_add_stat("ДЕЙЛИ-СЕРИЯ", "%d / %d" % [int(meta.daily_streak), int(meta.best_daily_streak)], UiStyle.COLOR_PINK)


func _add_stat(title: String, value: String, accent: Color) -> void:
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0.0, 62.0)
	tile.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 8))
	_stats_grid.add_child(tile)
	var tile_box := VBoxContainer.new()
	tile_box.add_theme_constant_override("separation", 0)
	tile.add_child(tile_box)
	tile_box.add_child(UiStyle.make_label(title, 11, UiStyle.COLOR_MUTED))
	tile_box.add_child(UiStyle.make_label(value, 20, accent))


func _on_ascension_minus() -> void:
	if not _ascension_locked and _current_ascension > 0:
		ascension_changed.emit(_current_ascension - 1)


func _on_ascension_plus() -> void:
	if not _ascension_locked and _current_ascension < ASCENSION_MAX_LEVEL:
		ascension_changed.emit(_current_ascension + 1)
