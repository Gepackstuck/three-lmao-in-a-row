class_name TutorialScreen
extends CanvasLayer

signal closed

var _pages: Array[Dictionary] = []
var _page_index: int = 0
var _title_label: Label
var _page_label: Label
var _body_label: Label
var _hint_label: Label
var _back_button: Button
var _next_button: Button


func _ready() -> void:
	layer = 25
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
	panel.custom_minimum_size = Vector2(900.0, 500.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 20))
	center.add_child(panel)
	UiStyle.attach_viewport_fit(panel, 14.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	box.add_child(top_row)
	_title_label = UiStyle.make_label("ОБУЧЕНИЕ", 32, UiStyle.COLOR_YELLOW)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_title_label)
	_page_label = UiStyle.make_label("1 / 7", 16, UiStyle.COLOR_MUTED)
	_page_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_page_label)
	_body_label = UiStyle.make_label("", 18, UiStyle.COLOR_WHITE)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.custom_minimum_size = Vector2(840.0, 210.0)
	_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body_label)
	_hint_label = UiStyle.make_label("", 18, UiStyle.COLOR_GREEN)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(840.0, 54.0)
	box.add_child(_hint_label)
	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 12)
	box.add_child(buttons_row)
	_back_button = Button.new()
	_back_button.text = "НАЗАД"
	UiStyle.style_secondary_button(_back_button, 20)
	_back_button.pressed.connect(previous_page)
	buttons_row.add_child(_back_button)
	_next_button = Button.new()
	_next_button.text = "ДАЛЕЕ"
	_next_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(_next_button, 24, UiStyle.COLOR_YELLOW)
	_next_button.pressed.connect(next_page)
	buttons_row.add_child(_next_button)
	var skip_button := Button.new()
	skip_button.text = "ПРОПУСТИТЬ"
	UiStyle.style_secondary_button(skip_button, 16)
	skip_button.pressed.connect(close)
	buttons_row.add_child(skip_button)


func show_tutorial(pages: Array[Dictionary]) -> void:
	_pages = pages
	_page_index = 0
	_render()
	visible = true


func next_page() -> void:
	if _pages.is_empty():
		close()
		return
	if _page_index < _pages.size() - 1:
		_page_index += 1
		_render()
		return
	close()


func previous_page() -> void:
	if _page_index <= 0:
		return
	_page_index -= 1
	_render()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func hide_screen() -> void:
	visible = false


func is_open() -> bool:
	return visible


func get_page_index() -> int:
	return _page_index


func get_page_count() -> int:
	return _pages.size()


func _render() -> void:
	if _pages.is_empty():
		return
	var page := _pages[_page_index]
	_title_label.text = str(page.get("title", "ОБУЧЕНИЕ"))
	_body_label.text = str(page.get("body", ""))
	_hint_label.text = str(page.get("hint", ""))
	_page_label.text = "%d / %d" % [_page_index + 1, _pages.size()]
	_back_button.disabled = _page_index == 0
	if _page_index == _pages.size() - 1:
		_next_button.text = "ПОНЯТНО, ИГРАТЬ!"
	else:
		_next_button.text = "ДАЛЕЕ"
