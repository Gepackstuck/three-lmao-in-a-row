class_name RuleJournal
extends CanvasLayer

signal closed

var _content: VBoxContainer


func _ready() -> void:
	layer = 20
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
	panel.custom_minimum_size = Vector2(900.0, 540.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 16))
	center.add_child(panel)
	UiStyle.attach_viewport_fit(panel, 14.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UiStyle.make_label("ЖУРНАЛ ПРАВИЛ", 32, UiStyle.COLOR_YELLOW))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	scroll.add_child(_content)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ (J)"
	UiStyle.style_button(close_button, 24, UiStyle.COLOR_YELLOW)
	close_button.pressed.connect(_on_close_pressed)
	box.add_child(close_button)


func show_journal(
	mutations: Array[Dictionary],
	active_shards: Array[Dictionary],
	side_effects: Array[Dictionary]
) -> void:
	UiStyle.clear_children(_content)
	_content.add_child(UiStyle.make_label("АКТИВНЫЕ ОСКОЛКИ", 24, UiStyle.COLOR_YELLOW))
	if active_shards.is_empty():
		_content.add_child(UiStyle.make_label("НЕТ АКТИВНЫХ ОСКОЛКОВ", 16, UiStyle.COLOR_MUTED))
	for shard in active_shards:
		_content.add_child(UiStyle.make_label(
			"%s - ОСТАЛОСЬ ХОДОВ: %d" % [str(shard.get("name", "")).to_upper(), int(shard.get("remaining", 0))],
			16,
			UiStyle.COLOR_WHITE
		))
	_content.add_child(UiStyle.make_label("МУТАЦИИ КОЛОДЫ", 24, UiStyle.COLOR_PINK))
	for mutation in mutations:
		var discovered := bool(mutation.get("discovered", false))
		var active := bool(mutation.get("active", false))
		var color := UiStyle.COLOR_WHITE if discovered else UiStyle.COLOR_MUTED
		if active and discovered:
			color = UiStyle.COLOR_GREEN
		var header := str(mutation.get("name", "???"))
		if active:
			header += " [АКТИВНА]"
		if not discovered:
			header += " [НАБЛЮДЕНИЯ %d/3]" % int(mutation.get("observations", 0))
		_content.add_child(UiStyle.make_label(header, 24, color))
		var body := UiStyle.make_label(str(mutation.get("description", "")), 16, UiStyle.COLOR_WHITE if discovered else UiStyle.COLOR_MUTED)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(body)
	_content.add_child(UiStyle.make_label("ПУЛ ПОБОЧНЫХ ЭФФЕКТОВ", 24, UiStyle.COLOR_CYAN))
	for effect in side_effects:
		var type_value := int(effect.get("type", 0))
		var sign_text := "0"
		var color := UiStyle.COLOR_WHITE
		if type_value <= 2:
			sign_text = "+"
			color = UiStyle.COLOR_GREEN
		elif type_value <= 5:
			sign_text = "-"
			color = UiStyle.COLOR_RED
		var text := "%s %s (ВЕС %.1f, ЭТАЖИ %d-%d)" % [
			sign_text,
			str(effect.get("display_name", "")).to_upper(),
			float(effect.get("weight", 0.0)),
			int(effect.get("min_floor", 1)),
			int(effect.get("max_floor", 99)),
		]
		_content.add_child(UiStyle.make_label(text, 16, color))
	visible = true


func hide_screen() -> void:
	visible = false


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
