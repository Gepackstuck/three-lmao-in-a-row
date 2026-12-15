class_name UpgradePickScreen
extends CanvasLayer

signal card_chosen(card_id: StringName)

var _panel: PanelContainer
var _title_label: Label
var _subtitle_label: Label
var _list_box: VBoxContainer


func _ready() -> void:
	layer = 22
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
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(820.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_GREEN, 20, 18))
	center.add_child(_panel)
	UiStyle.attach_viewport_fit(_panel, 14.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	_title_label = UiStyle.make_label("ВЫБЕРИ КАРТУ ДЛЯ УЛУЧШЕНИЯ", 30, UiStyle.COLOR_GREEN)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)
	_subtitle_label = UiStyle.make_label("", 14, UiStyle.COLOR_MUTED)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle_label)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0.0, 360.0)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_box)


func show_choices(entries: Array[Dictionary], remaining: int) -> void:
	_subtitle_label.text = "ПРОПУСК ЭТАЖА: ОСТАЛОСЬ УЛУЧШЕНИЙ %d / ВЫБЕРИ КАРТУ ИЗ КОЛОДЫ" % remaining
	UiStyle.clear_children(_list_box)
	for entry in entries:
		_list_box.add_child(_build_entry_row(entry))
	visible = true
	UiStyle.play_panel_intro(_panel)


func hide_screen() -> void:
	visible = false


func _build_entry_row(entry: Dictionary) -> PanelContainer:
	var card_id := StringName(str(entry.get("card_id", "")))
	var piece_color := int(entry.get("color", -1))
	var accent := UiStyle.COLOR_GREEN
	if piece_color >= 0:
		accent = PieceVisual.color_for(piece_color).lightened(0.24)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	row.add_child(CardIcon.new().setup(piece_color, 34.0))
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 2)
	row.add_child(text_box)
	var count := int(entry.get("count", 1))
	var title_text := str(entry.get("from_name", "")).to_upper()
	if count > 1:
		title_text += " x%d" % count
	text_box.add_child(UiStyle.make_label(title_text, 20, accent.lightened(0.2)))
	var upgrade_text := UiStyle.make_label(
		"%s  >  %s" % [str(entry.get("from_name", "")), str(entry.get("to_name", ""))],
		13,
		UiStyle.COLOR_CYAN
	)
	upgrade_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(upgrade_text)
	var description_text := UiStyle.make_label(str(entry.get("description", "")), 12, UiStyle.COLOR_MUTED)
	description_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_box.add_child(description_text)
	var choose_button := Button.new()
	choose_button.text = "УЛУЧШИТЬ"
	choose_button.custom_minimum_size = Vector2(150.0, 44.0)
	UiStyle.style_button(choose_button, 17, UiStyle.COLOR_GREEN)
	choose_button.pressed.connect(func() -> void: card_chosen.emit(card_id))
	row.add_child(choose_button)
	return panel
