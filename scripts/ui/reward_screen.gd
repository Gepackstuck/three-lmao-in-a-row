class_name RewardScreen
extends CanvasLayer

signal reward_chosen(index: int)

var _options_row: HBoxContainer
var _title_label: Label
var _subtitle_label: Label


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
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	_title_label = UiStyle.make_label("ВЫБЕРИ НАГРАДУ", 32, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)
	_subtitle_label = UiStyle.make_label("", 15, UiStyle.COLOR_MUTED)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle_label)
	_options_row = HBoxContainer.new()
	_options_row.add_theme_constant_override("separation", 16)
	box.add_child(_options_row)


func show_offers(
	offers: Array[RewardOffer],
	title: String = "ВЫБЕРИ НАГРАДУ",
	deck_ids: Array[StringName] = []
) -> void:
	_title_label.text = title
	_subtitle_label.text = _deck_subtitle(deck_ids)
	UiStyle.clear_children(_options_row)
	for index in offers.size():
		_options_row.add_child(_build_offer_card(offers[index], index, deck_ids))
	visible = true


func hide_screen() -> void:
	visible = false


func _build_offer_card(
	offer: RewardOffer,
	index: int,
	deck_ids: Array[StringName]
) -> PanelContainer:
	var accent := _offer_accent(offer)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(310.0, 300.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	box.add_child(top_row)
	var icon_color := _offer_icon_color(offer)
	top_row.add_child(CardIcon.new().setup(icon_color, 46.0))
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	top_row.add_child(title_box)
	title_box.add_child(UiStyle.make_label(_type_label(offer.type), 15, accent))
	var name_label := UiStyle.make_label(offer.display_name.to_upper(), 23, UiStyle.COLOR_WHITE)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(name_label)
	var badges := _offer_badges(offer)
	if not badges.is_empty():
		box.add_child(UiStyle.make_label(badges, 16, UiStyle.COLOR_CYAN))
	var description := UiStyle.make_label(offer.description, 15, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var synergy := _synergy_text(offer, deck_ids)
	if not synergy.is_empty():
		box.add_child(UiStyle.make_label(synergy, 13, UiStyle.COLOR_GREEN))
	var button := Button.new()
	button.text = "ВЗЯТЬ"
	UiStyle.style_button(button, 24)
	button.pressed.connect(_on_offer_pressed.bind(index))
	box.add_child(button)
	var fx := CardHoverFx.new()
	panel.add_child(fx)
	fx.setup(panel, accent, offer.rarity == RewardOffer.Rarity.RARE, float(index) * 0.06)
	return panel


func _on_offer_pressed(index: int) -> void:
	reward_chosen.emit(index)


func _deck_subtitle(deck_ids: Array[StringName]) -> String:
	if deck_ids.is_empty():
		return "СОБИРАЙ КОЛОДУ ПОД СВОЙ ЦВЕТ: КАРТЫ ДАЮТ ЧИПЫ И МНОЖИТЕЛЬ"
	var names: Array[String] = []
	for piece_type in GridManager.PIECE_TYPES:
		var count := 0
		for card_id in deck_ids:
			var card := CardCatalog.get_card(card_id)
			if card != null and card.color == piece_type:
				count += 1
		if count > 0:
			names.append("%s: %d" % [_color_name(piece_type), count])
	if names.is_empty():
		return "В КОЛОДЕ ПОКА ТОЛЬКО РАДУЖНЫЕ КАРТЫ"
	return "ТВОЯ КОЛОДА - %s. ВЫБИРАЙ, ЧТО УСИЛИТ БИЛД" % ", ".join(names)


static func _color_name(piece_type: int) -> String:
	match piece_type:
		GridManager.PieceType.RED:
			return "КРАСНЫЕ"
		GridManager.PieceType.BLUE:
			return "СИНИЕ"
		GridManager.PieceType.GREEN:
			return "ЗЕЛЁНЫЕ"
		GridManager.PieceType.YELLOW:
			return "ЖЁЛТЫЕ"
		GridManager.PieceType.PURPLE:
			return "ФИОЛЕТОВЫЕ"
		GridManager.PieceType.ORANGE:
			return "ОРАНЖЕВЫЕ"
	return "РАДУЖНЫЕ"


func _synergy_text(offer: RewardOffer, deck_ids: Array[StringName]) -> String:
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card != null and card.color >= 0:
			var matches := 0
			for card_id in deck_ids:
				var owned := CardCatalog.get_card(card_id)
				if owned != null and owned.color == card.color:
					matches += 1
			if matches > 0:
				return "СИНЕРГИЯ: В КОЛОДЕ ЕСТЬ %s (%d ШТ.)" % [_color_name(card.color), matches]
		return "НОВЫЙ ЦВЕТ ДЛЯ КОЛОДЫ"
	if offer.type == RewardOffer.Type.UPGRADE:
		return "УСИЛИТ КАРТУ В ТВОЕЙ КОЛОДЕ"
	return "ПАССИВНЫЙ БОНУС НА ВЕСЬ ЗАБЕГ"


func _offer_accent(offer: RewardOffer) -> Color:
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card != null and card.color >= 0:
			return PieceVisual.color_for(card.color).lightened(0.18)
	return _rarity_color(offer.rarity)


func _offer_icon_color(offer: RewardOffer) -> int:
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card != null:
			return card.color
	elif offer.type == RewardOffer.Type.UPGRADE:
		var from_id := StringName(str(offer.payload.get("from", "")))
		var from_card := CardCatalog.get_card(from_id)
		if from_card != null:
			return from_card.color
	return -1


func _offer_badges(offer: RewardOffer) -> String:
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card != null:
			return Hud._card_badges(card)
	return ""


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
			return "ОСКОЛОК"
	return "НАГРАДА"


func _rarity_color(rarity: RewardOffer.Rarity) -> Color:
	match rarity:
		RewardOffer.Rarity.UNCOMMON:
			return UiStyle.COLOR_CYAN
		RewardOffer.Rarity.RARE:
			return UiStyle.COLOR_YELLOW
	return Color(0.66, 0.62, 0.86, 1.0)
