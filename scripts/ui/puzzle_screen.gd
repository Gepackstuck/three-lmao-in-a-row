class_name PuzzleScreen
extends CanvasLayer

signal puzzle_chosen(puzzle_id: StringName)
signal closed

var _panel: PanelContainer
var _list_box: VBoxContainer
var _subtitle_label: Label


func _ready() -> void:
	layer = 24
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(UiStyle.make_dim_rect())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(900.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 20, 18))
	center.add_child(_panel)
	UiStyle.attach_viewport_fit(_panel, 14.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var title := UiStyle.make_label("ГОЛОВОЛОМКИ", 32, UiStyle.COLOR_CYAN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_subtitle_label = UiStyle.make_label("", 13, UiStyle.COLOR_MUTED)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, 420.0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)
	var back_button := Button.new()
	back_button.text = "НАЗАД"
	back_button.custom_minimum_size = Vector2(180.0, 46.0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiStyle.style_secondary_button(back_button, 18)
	back_button.pressed.connect(func() -> void: closed.emit())
	box.add_child(back_button)


func show_puzzles(puzzles: Array[Dictionary], stats: Dictionary = {}) -> void:
	var completed: Dictionary = {}
	var completed_value: Variant = stats.get("completed", {})
	if completed_value is Dictionary:
		var completed_data: Dictionary = completed_value
		completed = completed_data
	_subtitle_label.text = "ФИКСИРОВАННОЕ ПОЛЕ И ЦЕЛЬ ЗА N ХОДОВ / ПРОЙДЕНО ГОЛОВОЛОМОК: %d ИЗ %d" % [
		completed.size(),
		puzzles.size(),
	]
	UiStyle.clear_children(_list_box)
	for puzzle in puzzles:
		_list_box.add_child(_build_puzzle_row(puzzle, completed))
	visible = true
	UiStyle.play_panel_intro(_panel)


func hide_screen() -> void:
	visible = false


func _build_puzzle_row(puzzle: Dictionary, completed: Dictionary) -> PanelContainer:
	var puzzle_id: StringName = puzzle.get("id", &"")
	var accent := UiStyle.COLOR_CYAN
	if completed.has(String(puzzle_id)):
		accent = UiStyle.COLOR_GREEN
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 2)
	row.add_child(text_box)
	text_box.add_child(UiStyle.make_label(str(puzzle.get("title", "")).to_upper(), 21, accent.lightened(0.2)))
	var description := UiStyle.make_label(str(puzzle.get("description", "")), 13, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(description)
	var rules_text := "ЦЕЛЬ: %d / ХОДОВ: %d" % [
		int(puzzle.get("target_score", 0)),
		int(puzzle.get("turn_limit", 0)),
	]
	if completed.has(String(puzzle_id)):
		rules_text += " / ПРОЙДЕНО"
	text_box.add_child(UiStyle.make_label(rules_text, 12, UiStyle.COLOR_YELLOW))
	var play_button := Button.new()
	play_button.text = "ИГРАТЬ"
	play_button.custom_minimum_size = Vector2(130.0, 44.0)
	UiStyle.style_button(play_button, 18, accent)
	play_button.pressed.connect(func() -> void: puzzle_chosen.emit(puzzle_id))
	row.add_child(play_button)
	return panel
