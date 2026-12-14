class_name RewardScreen
extends CanvasLayer

signal reward_chosen(index: int)

var _options_row: HBoxContainer
var _title_label: Label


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
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 20, 20))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_title_label = UiStyle.make_label("ВЫБЕРИ НАГРАДУ", 32, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)
	var subtitle := UiStyle.make_label("КАРТЫ И УСИЛЕНИЯ РАБОТАЮТ НА ЦВЕТ ИХ ФИШЕК - СОБИРАЙ СВОЮ КОЛОДУ", 15, UiStyle.COLOR_MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subtitle)
	_options_row = HBoxContainer.new()
	_options_row.add_theme_constant_override("separation", 16)
	box.add_child(_options_row)


func show_offers(offers: Array[RewardOffer], title: String = "ВЫБЕРИ НАГРАДУ") -> void:
	_title_label.text = title
	UiStyle.clear_children(_options_row)
	for index in offers.size():
		_options_row.add_child(_build_offer_card(offers[index], index))
	visible = true


func hide_screen() -> void:
	visible = false


func _build_offer_card(offer: RewardOffer, index: int) -> PanelContainer:
	var border := _rarity_color(offer.rarity)
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card != null and card.color >= 0:
			border = PieceVisual.color_for(card.color).lightened(0.18)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300.0, 250.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(border, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(UiStyle.make_label(_type_label(offer.type), 16, border.lightened(0.18)))
	var name_label := UiStyle.make_label(offer.display_name.to_upper(), 24, UiStyle.COLOR_WHITE)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(name_label)
	if offer.type == RewardOffer.Type.GOLD:
		box.add_child(UiStyle.make_label("+%d ЗОЛОТА" % offer.value, 24, UiStyle.COLOR_YELLOW))
	if offer.is_safe():
		box.add_child(UiStyle.make_label("БЕЗОПАСНО", 16, UiStyle.COLOR_GREEN))
	var description := UiStyle.make_label(offer.description, 16, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var button := Button.new()
	button.text = "ВЗЯТЬ"
	UiStyle.style_button(button, 24)
	button.pressed.connect(_on_offer_pressed.bind(index))
	box.add_child(button)
	return panel


func _on_offer_pressed(index: int) -> void:
	reward_chosen.emit(index)


func _type_label(type: RewardOffer.Type) -> String:
	match type:
		RewardOffer.Type.CARD:
			return "КАРТА"
		RewardOffer.Type.RELIC:
			return "РЕЛИКВИЯ"
		RewardOffer.Type.UPGRADE:
			return "УЛУЧШЕНИЕ"
		RewardOffer.Type.GOLD:
			return "ЗОЛОТО"
		RewardOffer.Type.SHARD:
			return "ОСКОЛОК ПРАВИЛ"
	return "НАГРАДА"


func _rarity_color(rarity: RewardOffer.Rarity) -> Color:
	match rarity:
		RewardOffer.Rarity.UNCOMMON:
			return UiStyle.COLOR_CYAN
		RewardOffer.Rarity.RARE:
			return UiStyle.COLOR_YELLOW
	return Color(0.66, 0.62, 0.86, 1.0)
