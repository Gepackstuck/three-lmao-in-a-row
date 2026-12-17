class_name MainMenuScreen
extends CanvasLayer

signal new_run_requested
signal continue_requested
signal daily_requested
signal leaderboard_requested
signal progress_requested
signal puzzle_requested
signal workshop_requested
signal tutorial_requested
signal settings_requested
signal ascension_changed(level: int)
signal sound_toggled
signal quit_requested

var _meta
var _muted := false
var _run_active := false
var _title_label: Label
var _subtitle_label: Label
var _profile_label: Label
var _record_label: Label
var _profile_title_label: Label
var _continue_button: Button
var _new_run_button: Button
var _sound_button: Button
var _menu_panel: PanelContainer
var _title_time := 0.0
var _profile_panel: PanelContainer
var _title_box: VBoxContainer


func _ready() -> void:
	layer = 24
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.012, 0.01, 0.035, 0.12)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var profile_panel := PanelContainer.new()
	_profile_panel = profile_panel
	profile_panel.anchor_left = 0.0
	profile_panel.anchor_top = 0.0
	profile_panel.offset_left = 24.0
	profile_panel.offset_top = 22.0
	profile_panel.offset_right = 320.0
	profile_panel.offset_bottom = 122.0
	profile_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 12, 8))
	root.add_child(profile_panel)
	var profile_box := VBoxContainer.new()
	profile_box.add_theme_constant_override("separation", 1)
	profile_panel.add_child(profile_box)
	profile_box.add_child(UiStyle.make_label("ПРОФИЛЬ", 12, UiStyle.COLOR_MUTED))
	_profile_label = UiStyle.make_label("МОНЕТЫ МАСТЕРСКОЙ: 0", 16, UiStyle.COLOR_CYAN)
	profile_box.add_child(_profile_label)
	_record_label = UiStyle.make_label("РЕКОРД: 0", 13, UiStyle.COLOR_YELLOW)
	profile_box.add_child(_record_label)
	_profile_title_label = UiStyle.make_label("ТИТУЛ: НОВИЧОК", 12, UiStyle.COLOR_PINK)
	profile_box.add_child(_profile_title_label)

	var center := VBoxContainer.new()
	_title_box = center
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.0
	center.anchor_bottom = 0.0
	center.offset_left = -520.0
	center.offset_right = 520.0
	center.offset_top = 72.0
	center.offset_bottom = 360.0
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 4)
	root.add_child(center)
	var emblem := TextureRect.new()
	emblem.name = "CascadeEmblem"
	emblem.texture = preload("res://assets/ui/cascade_emblem.svg")
	emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem.custom_minimum_size = Vector2(0, 144)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(emblem)
	_title_label = UiStyle.make_label("КАСКАД", 124, UiStyle.COLOR_GOLD_BRIGHT)
	_title_label.add_theme_font_override("font", preload("res://assets/ui/brand_font.tres"))
	_title_label.add_theme_color_override("font_outline_color", Color("583266"))
	_title_label.add_theme_constant_override("outline_size", 4)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.0, 0.05, 0.9))
	_title_label.add_theme_constant_override("shadow_offset_x", 4)
	_title_label.add_theme_constant_override("shadow_offset_y", 6)
	center.add_child(_title_label)
	_subtitle_label = UiStyle.make_label("П Е Р Е Г Р Е В", 20, UiStyle.COLOR_CYAN)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_subtitle_label)

	_menu_panel = PanelContainer.new()
	_menu_panel.anchor_left = 0.5
	_menu_panel.anchor_right = 0.5
	_menu_panel.anchor_top = 1.0
	_menu_panel.anchor_bottom = 1.0
	_menu_panel.offset_left = -430.0
	_menu_panel.offset_right = 430.0
	_menu_panel.offset_top = -188.0
	_menu_panel.offset_bottom = -34.0
	var menu_style := StyleBoxFlat.new()
	menu_style.bg_color = Color(0.035, 0.03, 0.085, 0.38)
	menu_style.border_color = Color(1.0, 0.81, 0.46, 0.32)
	menu_style.border_width_top = 1
	menu_style.border_width_bottom = 1
	menu_style.corner_radius_top_left = 18
	menu_style.corner_radius_top_right = 18
	menu_style.corner_radius_bottom_right = 18
	menu_style.corner_radius_bottom_left = 18
	menu_style.content_margin_left = 18.0
	menu_style.content_margin_right = 18.0
	menu_style.content_margin_top = 12.0
	menu_style.content_margin_bottom = 12.0
	_menu_panel.add_theme_stylebox_override("panel", menu_style)
	root.add_child(_menu_panel)
	var menu_box := VBoxContainer.new()
	menu_box.add_theme_constant_override("separation", 8)
	_menu_panel.add_child(menu_box)
	var primary_row := HBoxContainer.new()
	primary_row.alignment = BoxContainer.ALIGNMENT_CENTER
	primary_row.add_theme_constant_override("separation", 10)
	menu_box.add_child(primary_row)
	_continue_button = Button.new()
	_continue_button.text = "ПРОДОЛЖИТЬ"
	_continue_button.custom_minimum_size = Vector2(240.0, 56.0)
	UiStyle.style_button(_continue_button, 22, UiStyle.COLOR_GREEN)
	_continue_button.pressed.connect(func() -> void: continue_requested.emit())
	primary_row.add_child(_continue_button)
	_new_run_button = Button.new()
	_new_run_button.text = "ИГРАТЬ"
	_new_run_button.custom_minimum_size = Vector2(420.0, 60.0)
	UiStyle.style_button(_new_run_button, 30, UiStyle.COLOR_YELLOW)
	_new_run_button.pressed.connect(func() -> void: new_run_requested.emit())
	primary_row.add_child(_new_run_button)
	var secondary_row := HBoxContainer.new()
	secondary_row.alignment = BoxContainer.ALIGNMENT_CENTER
	secondary_row.add_theme_constant_override("separation", 8)
	menu_box.add_child(secondary_row)
	var collection_button := _make_secondary("ПРОГРЕСС", 16)
	collection_button.pressed.connect(func() -> void: progress_requested.emit())
	secondary_row.add_child(collection_button)
	var leaderboard_button := _make_secondary("РЕЙТИНГ", 16)
	leaderboard_button.pressed.connect(func() -> void: leaderboard_requested.emit())
	secondary_row.add_child(leaderboard_button)
	var workshop_button := _make_secondary("МАСТЕРСКАЯ", 16)
	workshop_button.pressed.connect(func() -> void: workshop_requested.emit())
	secondary_row.add_child(workshop_button)
	var puzzle_button := _make_secondary("ГОЛОВОЛОМКИ", 15)
	puzzle_button.pressed.connect(func() -> void: puzzle_requested.emit())
	secondary_row.add_child(puzzle_button)
	var settings_button := _make_secondary("НАСТРОЙКИ", 14)
	settings_button.pressed.connect(func() -> void: settings_requested.emit())
	secondary_row.add_child(settings_button)
	_sound_button = _make_secondary("ЗВУК: ВКЛ", 14)
	_sound_button.pressed.connect(func() -> void: sound_toggled.emit())
	secondary_row.add_child(_sound_button)
	var quit_button := _make_secondary("ВЫХОД", 14)
	quit_button.pressed.connect(func() -> void: quit_requested.emit())
	secondary_row.add_child(quit_button)
	var icon_row := HBoxContainer.new()
	icon_row.anchor_left = 0.5
	icon_row.anchor_right = 0.5
	icon_row.anchor_top = 0.0
	icon_row.anchor_bottom = 0.0
	icon_row.offset_left = -190.0
	icon_row.offset_right = 190.0
	icon_row.offset_top = 278.0
	icon_row.offset_bottom = 330.0
	icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_row.add_theme_constant_override("separation", 14)
	root.add_child(icon_row)
	for piece_type in GridManager.PIECE_TYPES:
		var token := CardIcon.new().setup(piece_type, 34.0)
		icon_row.add_child(token)
	icon_row.visible = false
	icon_row.process_mode = Node.PROCESS_MODE_ALWAYS
	set_meta("icon_row", icon_row)
	_menu_panel.custom_minimum_size = Vector2(1020.0, 0.0)
	_menu_panel.set_meta("viewport_fit_align", "bottom")
	UiStyle.attach_viewport_fit(_menu_panel, 18.0)
	get_viewport().size_changed.connect(_layout_menu)
	_layout_menu()

func _make_secondary(text: String, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 38.0)
	UiStyle.style_secondary_button(button, font_size)
	return button


func _process(delta: float) -> void:
	if not visible or _title_label == null:
		return
	_title_time += delta
	_title_label.rotation = sin(_title_time * 0.9) * 0.008
	_title_label.scale = Vector2.ONE * (1.0 + sin(_title_time * 1.4) * 0.012)
	var icon_row_value: Variant = get_meta("icon_row", null)
	if icon_row_value is HBoxContainer:
		var icon_row: HBoxContainer = icon_row_value
		for index in icon_row.get_child_count():
			var token: Control = icon_row.get_child(index)
			token.pivot_offset = token.size * 0.5
			token.scale = Vector2.ONE * (1.0 + sin(_title_time * 1.8 + float(index) * 0.7) * 0.08)
			token.rotation = sin(_title_time * 1.3 + float(index) * 0.9) * 0.12


func show_menu(meta, muted: bool = false, run_active: bool = false) -> void:
	if meta == null:
		return
	_meta = meta
	_muted = muted
	_run_active = run_active
	_subtitle_label.text = "П Е Р Е Г Р Е В  /  ПАУЗА" if run_active else "П Е Р Е Г Р Е В"
	_profile_label.text = "МОНЕТЫ МАСТЕРСКОЙ: %d" % int(meta.meta_currency)
	_record_label.text = "РЕКОРД: %s / ЛУЧШИЙ ЭТАЖ: %d" % [
		UiStyle.format_number(int(meta.best_run_score)),
		int(meta.best_floor),
	]
	_profile_title_label.text = "ТИТУЛ: %s" % str(meta.get_equipped_title())
	_continue_button.visible = _run_active
	_sound_button.text = "ЗВУК: ВЫКЛ" if _muted else "ЗВУК: ВКЛ"
	visible = true
	_title_time = 0.0
	_title_label.pivot_offset = _title_label.size * 0.5
	UiStyle.play_panel_intro(_menu_panel)


func hide_screen() -> void:
	visible = false


func _layout_menu() -> void:
	if _title_box == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	_profile_panel.visible = viewport_size.x >= 1200.0
	_title_label.add_theme_font_size_override("font_size", mini(124, int(viewport_size.x / 9.0)))
	_title_box.scale = Vector2.ONE * minf(1.0, minf(viewport_size.x / 1280.0, viewport_size.y / 720.0))
	_title_box.pivot_offset = Vector2(_title_box.size.x * 0.5, 0)
	_title_box.offset_top = maxf(24.0, viewport_size.y * 0.12)
	_title_box.offset_bottom = _title_box.offset_top + 228.0
	var icons: HBoxContainer = get_meta("icon_row")
	icons.offset_top = _title_box.offset_top + 206.0
	icons.offset_bottom = icons.offset_top + 52.0
