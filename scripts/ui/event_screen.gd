class_name EventScreen
extends CanvasLayer

signal event_choice(choice_index: int)

var _panel: PanelContainer
var _title_label: Label
var _body_label: Label
var _choices_box: VBoxContainer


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
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(760.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 18))
	center.add_child(_panel)
	UiStyle.attach_viewport_fit(_panel, 14.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	_panel.add_child(box)
	_title_label = UiStyle.make_label("СЛУЧАЙ НА ПОМОЙКЕ", 32, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_title_label)
	_body_label = UiStyle.make_label("", 18, UiStyle.COLOR_WHITE)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_body_label)
	_choices_box = VBoxContainer.new()
	_choices_box.add_theme_constant_override("separation", 10)
	box.add_child(_choices_box)


func show_event(title: String, body: String, choices: Array[String]) -> void:
	var entries: Array[Dictionary] = []
	for text in choices:
		entries.append({"title": text, "description": "", "enabled": true, "tooltip": ""})
	_show_entries(title, body, entries)


func show_dilemma(title: String, body: String, choices: Array[Dictionary]) -> void:
	_show_entries(title, body, choices)


func _show_entries(title: String, body: String, choices: Array[Dictionary]) -> void:
	_title_label.text = title
	_body_label.text = body
	UiStyle.clear_children(_choices_box)
	for index in choices.size():
		var choice := choices[index]
		var button := Button.new()
		var choice_title := str(choice.get("title", ""))
		var description := str(choice.get("description", ""))
		var button_text := choice_title
		if not description.is_empty():
			button_text = "%s\n%s" % [choice_title, description]
		button.text = button_text
		button.custom_minimum_size = Vector2(0.0, 58.0 if not description.is_empty() else 46.0)
		var accent := UiStyle.COLOR_YELLOW
		if bool(choice.get("enabled", true)):
			UiStyle.style_button(button, 17, accent)
		else:
			UiStyle.style_button(button, 17, accent)
			button.disabled = true
		button.tooltip_text = str(choice.get("tooltip", ""))
		button.pressed.connect(_choose.bind(index))
		_choices_box.add_child(button)
	visible = true
	UiStyle.apply_viewport_fit(_panel)


func hide_screen() -> void:
	visible = false


func _choose(index: int) -> void:
	event_choice.emit(index)
