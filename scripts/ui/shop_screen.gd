class_name ShopScreen
extends CanvasLayer

signal burn_requested(card_id: StringName)
signal merge_requested(card_id: StringName)
signal buy_requested(offer_index: int)
signal continue_requested

const BURN_COST := 10
const MERGE_COST := 10

var _title_label: Label
var _gold_label: Label
var _offers_title: Label
var _offers_row: HBoxContainer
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
	panel.custom_minimum_size = Vector2(920.0, 590.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 20))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	box.add_child(top_row)
	_title_label = UiStyle.make_label("ЛАВКА", 32, UiStyle.COLOR_YELLOW)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_title_label)
	_gold_label = UiStyle.make_label("ЗОЛОТО: 0", 24, UiStyle.COLOR_YELLOW)
	_gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_gold_label)
	_offers_title = UiStyle.make_label("КУПИ УСИЛЕНИЕ ДЛЯ СВОЕЙ КОЛОДЫ", 16, UiStyle.COLOR_CYAN)
	box.add_child(_offers_title)
	_offers_row = HBoxContainer.new()
	_offers_row.add_theme_constant_override("separation", 10)
	box.add_child(_offers_row)
	box.add_child(UiStyle.make_label("ИЛИ ИЗМЕНИ КОЛОДУ: СЖЕЧЬ КАРТУ %d ЗОЛОТА, СЛИТЬ ДВЕ ОДИНАКОВЫЕ %d ЗОЛОТА" % [BURN_COST, MERGE_COST], 14, UiStyle.COLOR_MUTED))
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


func show_shop(cards: Array[Dictionary], gold: int, offers: Array[Dictionary] = []) -> void:
	_gold_label.text = "ЗОЛОТО: %d" % gold
	UiStyle.clear_children(_offers_row)
	_offers_title.visible = not offers.is_empty()
	_offers_row.visible = not offers.is_empty()
	for index in offers.size():
		_offers_row.add_child(_build_offer_card(offers[index], index))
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


func _build_offer_card(entry: Dictionary, index: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 146.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var name_label := UiStyle.make_label(str(entry.get("name", "")).to_upper(), 18, UiStyle.COLOR_WHITE)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(name_label)
	var description := UiStyle.make_label(str(entry.get("description", "")), 13, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var price := int(entry.get("price", 0))
	var buy_button := Button.new()
	buy_button.text = "КУПИТЬ %d" % price
	UiStyle.style_button(buy_button, 18)
	buy_button.disabled = not bool(entry.get("can_buy", false))
	buy_button.pressed.connect(func() -> void: buy_requested.emit(index))
	box.add_child(buy_button)
	return panel


func hide_screen() -> void:
	visible = false


func _on_burn_pressed(card_id: StringName) -> void:
	burn_requested.emit(card_id)


func _on_merge_pressed(card_id: StringName) -> void:
	merge_requested.emit(card_id)


func _on_continue_pressed() -> void:
	continue_requested.emit()
