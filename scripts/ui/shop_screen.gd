class_name ShopScreen
extends CanvasLayer

signal buy_requested(offer_index: int)
signal reroll_requested
signal continue_requested

const REROLL_COST := 5

var _title_label: Label
var _gold_label: Label
var _deck_summary_label: Label
var _offers_row: HBoxContainer
var _reroll_button: Button
var _continue_button: Button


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
	panel.custom_minimum_size = Vector2(980.0, 560.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 20))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	box.add_child(top_row)
	_title_label = UiStyle.make_label("МАГАЗИН", 34, UiStyle.COLOR_YELLOW)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_title_label)
	_gold_label = UiStyle.make_label("ЗОЛОТО: 0", 26, UiStyle.COLOR_YELLOW)
	_gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_gold_label)
	_deck_summary_label = UiStyle.make_label("", 15, UiStyle.COLOR_MUTED)
	_deck_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_deck_summary_label)
	_offers_row = HBoxContainer.new()
	_offers_row.add_theme_constant_override("separation", 12)
	_offers_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_offers_row)
	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 12)
	box.add_child(buttons_row)
	_reroll_button = Button.new()
	_reroll_button.text = "ПЕРЕКРУТИТЬ %d" % REROLL_COST
	UiStyle.style_secondary_button(_reroll_button, 20)
	_reroll_button.pressed.connect(_on_reroll_pressed)
	buttons_row.add_child(_reroll_button)
	_continue_button = Button.new()
	_continue_button.text = "ДАЛЬШЕ"
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(_continue_button, 24)
	_continue_button.pressed.connect(_on_continue_pressed)
	buttons_row.add_child(_continue_button)


func show_shop(
	offers: Array[Dictionary],
	gold: int,
	can_reroll: bool,
	deck_summary_text: String,
	reroll_cost: int = REROLL_COST
) -> void:
	_gold_label.text = "ЗОЛОТО: %d" % gold
	_deck_summary_label.text = deck_summary_text
	_reroll_button.text = "ПЕРЕКРУТИТЬ %d" % reroll_cost
	_reroll_button.disabled = not can_reroll
	UiStyle.clear_children(_offers_row)
	for index in offers.size():
		_offers_row.add_child(_build_offer_card(offers[index], index))
	if offers.is_empty():
		_offers_row.add_child(UiStyle.make_label("ТОВАРЫ РАСПРОДАНЫ", 20, UiStyle.COLOR_MUTED))
	visible = true


func _build_offer_card(entry: Dictionary, index: int) -> PanelContainer:
	var accent: Color = entry.get("accent", UiStyle.COLOR_YELLOW)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 300.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	box.add_child(top_row)
	var icon_color := int(entry.get("icon_color", -1))
	top_row.add_child(CardIcon.new().setup(icon_color, 46.0))
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	top_row.add_child(title_box)
	title_box.add_child(UiStyle.make_label(str(entry.get("kind", "")), 14, accent.lightened(0.2)))
	var name_label := UiStyle.make_label(str(entry.get("name", "")).to_upper(), 21, UiStyle.COLOR_WHITE)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(name_label)
	var badges := str(entry.get("badges", ""))
	if not badges.is_empty():
		box.add_child(UiStyle.make_label(badges, 16, UiStyle.COLOR_CYAN))
	var description := UiStyle.make_label(str(entry.get("description", "")), 14, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var synergy := str(entry.get("synergy", ""))
	if not synergy.is_empty():
		box.add_child(UiStyle.make_label(synergy, 13, UiStyle.COLOR_GREEN))
	var price := int(entry.get("price", 0))
	var buy_button := Button.new()
	buy_button.text = "КУПИТЬ %d" % price
	UiStyle.style_button(buy_button, 20)
	buy_button.disabled = not bool(entry.get("can_buy", false))
	buy_button.pressed.connect(func() -> void: buy_requested.emit(index))
	box.add_child(buy_button)
	var fx := CardHoverFx.new()
	panel.add_child(fx)
	fx.setup(panel, accent, bool(entry.get("foil", false)), float(index) * 0.06)
	return panel


func hide_screen() -> void:
	visible = false


func _on_reroll_pressed() -> void:
	reroll_requested.emit()


func _on_continue_pressed() -> void:
	continue_requested.emit()
