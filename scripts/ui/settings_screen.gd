class_name SettingsScreen
extends CanvasLayer

signal setting_changed(key: String, value: int)
signal sound_toggled
signal fullscreen_toggled
signal closed

const SETTING_ROWS: Array[Dictionary] = [
	{"key": "master_volume", "title": "ОБЩАЯ ГРОМКОСТЬ", "description": "Громкость всех звуков игры"},
	{"key": "music_volume", "title": "МУЗЫКА", "description": "Громкость фоновой музыки"},
	{"key": "sfx_volume", "title": "ЭФФЕКТЫ", "description": "Громкость звуков матчей, карт и интерфейса"},
	{"key": "screen_shake", "title": "ТРЯСКА КАМЕРЫ", "description": "Сила тряски при матчах, рычаге и взрывах"},
	{"key": "fx_intensity", "title": "СИЛА ЭФФЕКТОВ", "description": "Яркость вспышек, варпа и количество частиц"},
]

var _currency_label: Label
var _rows_box: VBoxContainer
var _sound_button: Button
var _terminal_button: Button
var _move_confirm_button: Button
var _fullscreen_button: Button
var _sliders: Dictionary = {}
var _value_labels: Dictionary = {}
var _meta
var _muted := false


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
	panel.custom_minimum_size = Vector2(760.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 18, 18))
	center.add_child(panel)
	UiStyle.attach_viewport_fit(panel, 16.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	box.add_child(top_row)
	var title := UiStyle.make_label("НАСТРОЙКИ", 32, UiStyle.COLOR_CYAN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title)
	_currency_label = UiStyle.make_label("", 14, UiStyle.COLOR_MUTED)
	_currency_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_currency_label)
	var subtitle := UiStyle.make_label("ЗВУК, УПРАВЛЕНИЕ И СИЛА ЭФФЕКТОВ", 14, UiStyle.COLOR_MUTED)
	box.add_child(subtitle)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 8)
	box.add_child(_rows_box)
	for setting_row in SETTING_ROWS:
		_rows_box.add_child(_build_setting_row(setting_row))
	_terminal_button = Button.new()
	_terminal_button.text = "АВТОМАТ: ТЕРМИНАЛ"
	_terminal_button.tooltip_text = "Переключает экранчик и классические кнопки автомата; старое оформление сохранено"
	UiStyle.style_secondary_button(_terminal_button, 16)
	_terminal_button.pressed.connect(func() -> void:
		if _meta == null: return
		var enabled: bool = _meta.get_setting("terminal_console") == 0
		_terminal_button.text = "АВТОМАТ: ТЕРМИНАЛ" if enabled else "АВТОМАТ: КЛАССИКА"
		setting_changed.emit("terminal_console", 100 if enabled else 0)
	)
	box.add_child(_terminal_button)
	_move_confirm_button = Button.new()
	_move_confirm_button.text = "ПОДТВЕРЖДЕНИЕ ХОДА: ВКЛ"
	_move_confirm_button.tooltip_text = "Показывает прогноз и ждёт подтверждения; выключите, чтобы ход выполнялся сразу"
	UiStyle.style_secondary_button(_move_confirm_button, 16)
	_move_confirm_button.pressed.connect(func() -> void:
		if _meta == null: return
		var enabled: bool = _meta.get_setting("move_confirm") <= 0
		_move_confirm_button.text = "ПОДТВЕРЖДЕНИЕ ХОДА: ВКЛ" if enabled else "ПОДТВЕРЖДЕНИЕ ХОДА: ВЫКЛ"
		setting_changed.emit("move_confirm", 100 if enabled else 0)
	)
	box.add_child(_move_confirm_button)
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	box.add_child(bottom_row)
	_sound_button = Button.new()
	_sound_button.text = "ЗВУК: ВКЛ"
	UiStyle.style_secondary_button(_sound_button, 16)
	_sound_button.pressed.connect(func() -> void: sound_toggled.emit())
	bottom_row.add_child(_sound_button)
	_fullscreen_button = Button.new()
	_fullscreen_button.text = "ПОЛНЫЙ ЭКРАН (F11)"
	UiStyle.style_secondary_button(_fullscreen_button, 16)
	_fullscreen_button.pressed.connect(func() -> void: fullscreen_toggled.emit())
	bottom_row.add_child(_fullscreen_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(close_button, 22)
	close_button.pressed.connect(_on_close_pressed)
	bottom_row.add_child(close_button)


func _build_setting_row(setting_row: Dictionary) -> PanelContainer:
	var key := str(setting_row.get("key", ""))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	info.add_child(UiStyle.make_label(str(setting_row.get("title", "")), 16, UiStyle.COLOR_WHITE))
	var description := UiStyle.make_label(str(setting_row.get("description", "")), 12, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(description)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.custom_minimum_size = Vector2(230.0, 0.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider_changed.bind(key))
	row.add_child(slider)
	_sliders[key] = slider
	var value_label := UiStyle.make_label("100%", 16, UiStyle.COLOR_YELLOW)
	value_label.custom_minimum_size = Vector2(56.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(value_label)
	_value_labels[key] = value_label
	return panel


func show_settings(meta, muted: bool = false) -> void:
	if meta == null:
		return
	_meta = meta
	_muted = muted
	_currency_label.text = "МОНЕТЫ МАСТЕРСКОЙ: %d" % int(meta.meta_currency)
	if _sound_button != null:
		_sound_button.text = "ЗВУК: ВЫКЛ" if muted else "ЗВУК: ВКЛ"
	for setting_row in SETTING_ROWS:
		var key := str(setting_row.get("key", ""))
		var value := int(meta.get_setting(key))
		if _sliders.has(key):
			var slider: HSlider = _sliders[key]
			slider.set_value_no_signal(float(value))
		if _value_labels.has(key):
			var value_label: Label = _value_labels[key]
			value_label.text = "%d%%" % value
	_terminal_button.text = "АВТОМАТ: ТЕРМИНАЛ" if meta.get_setting("terminal_console") > 0 else "АВТОМАТ: КЛАССИКА"
	_move_confirm_button.text = "ПОДТВЕРЖДЕНИЕ ХОДА: ВКЛ" if meta.get_setting("move_confirm") > 0 else "ПОДТВЕРЖДЕНИЕ ХОДА: ВЫКЛ"
	visible = true


func hide_screen() -> void:
	visible = false


func _on_slider_changed(value: float, key: String) -> void:
	var rounded := int(round(value / 5.0)) * 5
	if _value_labels.has(key):
		var value_label: Label = _value_labels[key]
		value_label.text = "%d%%" % rounded
	setting_changed.emit(key, rounded)


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
