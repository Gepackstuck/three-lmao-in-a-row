class_name ShopScreen
extends CanvasLayer

signal burn_requested(card_id: StringName)
signal merge_requested(card_id: StringName)
signal continue_requested

const BURN_COST := 10
const MERGE_COST := 10

var _title_label: Label
var _gold_label: Label
var _cards_box: VBoxContainer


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
	panel.custom_minimum_size = Vector2(820.0, 540.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 20))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_title_label = UiStyle.make_label("ЛАВКА", 32, UiStyle.COLOR_YELLOW)
	box.add_child(_title_label)
	_gold_label = UiStyle.make_label("ЗОЛОТО: 0", 24, UiStyle.COLOR_YELLOW)
	box.add_child(_gold_label)
	box.add_child(UiStyle.make_label("СЖЕЧЬ КАРТУ: %d ЗОЛОТА, СЛИТЬ ДВЕ ОДИНАКОВЫЕ: %d ЗОЛОТА" % [BURN_COST, MERGE_COST], 16, UiStyle.COLOR_MUTED))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_cards_box)
	var continue_button := Button.new()
	continue_button.text = "ДАЛЬШЕ"
	UiStyle.style_button(continue_button, 24)
	continue_button.pressed.connect(_on_continue_pressed)
	box.add_child(continue_button)


func show_shop(cards: Array[Dictionary], gold: int) -> void:
	_gold_label.text = "ЗОЛОТО: %d" % gold
	UiStyle.clear_children(_cards_box)
	for entry in cards:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var card_id := StringName(str(entry.get("id", "")))
		var label := UiStyle.make_label(
			"%s x%d - %s" % [str(entry.get("name", "")).to_upper(), int(entry.get("count", 0)), str(entry.get("description", ""))],
			16,
			UiStyle.COLOR_WHITE
		)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		if bool(entry.get("can_burn", false)):
			var burn_button := Button.new()
			burn_button.text = "СЖЕЧЬ %d" % BURN_COST
			UiStyle.style_button(burn_button, 16, Color(0.86, 0.38, 0.44, 1.0))
			burn_button.pressed.connect(_on_burn_pressed.bind(card_id))
			row.add_child(burn_button)
		if bool(entry.get("can_merge", false)):
			var merge_button := Button.new()
			merge_button.text = "СЛИТЬ %d" % MERGE_COST
			UiStyle.style_button(merge_button, 16, UiStyle.COLOR_YELLOW)
			merge_button.pressed.connect(_on_merge_pressed.bind(card_id))
			row.add_child(merge_button)
		_cards_box.add_child(row)
	visible = true


func hide_screen() -> void:
	visible = false


func _on_burn_pressed(card_id: StringName) -> void:
	burn_requested.emit(card_id)


func _on_merge_pressed(card_id: StringName) -> void:
	merge_requested.emit(card_id)


func _on_continue_pressed() -> void:
	continue_requested.emit()
