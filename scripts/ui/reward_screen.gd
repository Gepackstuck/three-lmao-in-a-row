class_name RewardScreen
extends CanvasLayer

signal reward_chosen(index: int)
signal buy_requested(offer_index: int)
signal reroll_requested
signal continue_requested

var _options_row: HBoxContainer
var _title_label: Label
var _subtitle_label: Label
var _panel: PanelContainer


func _ready() -> void:
	layer = 20
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(UiStyle.make_dim_rect())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 50)
	margin.add_theme_constant_override("margin_right", 50)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(980.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 20, 20))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	_title_label = UiStyle.make_label("ВЫБЕРИ НАГРАДУ", 30, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)
	_subtitle_label = UiStyle.make_label("", 14, UiStyle.COLOR_MUTED)
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle_label)
	_options_row = HBoxContainer.new()
	_options_row.add_theme_constant_override("separation", 14)
	box.add_child(_options_row)
	var hint := UiStyle.make_label("ВЫБЕРИ ОДНУ НАГРАДУ - ПОСЛЕ НЕЁ ОТКРОЕТСЯ МАГАЗИН", 12, UiStyle.COLOR_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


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
	UiStyle.play_panel_intro(_panel)


func show_intermission(
	offers: Array[RewardOffer],
	title: String,
	deck_ids: Array[StringName],
	_shop_entries: Array[Dictionary],
	_gold: int,
	_can_reroll: bool,
	_deck_summary_text: String,
	_reroll_cost: int = 5
) -> void:
	show_offers(offers, title, deck_ids)


func update_shop(
	_shop_entries: Array[Dictionary],
	_gold: int,
	_can_reroll: bool,
	_deck_summary_text: String,
	_reroll_cost: int = 5
) -> void:
	pass


func mark_reward_chosen(_index: int) -> void:
	pass


func hide_screen() -> void:
	visible = false


func _build_offer_card(
	offer: RewardOffer,
	index: int,
	deck_ids: Array[StringName]
) -> PanelContainer:
	var accent := _offer_accent(offer)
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
	var icon_color := _offer_icon_color(offer)
	top_row.add_child(CardIcon.new().setup(icon_color, 44.0))
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	top_row.add_child(title_box)
	title_box.add_child(UiStyle.make_label(_type_label(offer.type), 13, accent))
	var name_label := UiStyle.make_label(
		offer.display_name.to_upper(),
		23,
		_offer_name_color(offer)
	)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(name_label)
	var badges := _offer_badges(offer)
	if not badges.is_empty():
		box.add_child(UiStyle.make_label(badges, 16, UiStyle.COLOR_CYAN))
	var description := UiStyle.make_label(offer.description, 14, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var impact := impact_text(offer, deck_ids)
	if not impact.is_empty():
		var impact_label := UiStyle.make_label(impact, 13, UiStyle.COLOR_GREEN)
		impact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(impact_label)
	var button := Button.new()
	button.name = "ClaimButton"
	button.text = "ВЗЯТЬ"
	UiStyle.style_button(button, 21)
	button.pressed.connect(_on_offer_pressed.bind(index))
	box.add_child(button)
	var fx := CardHoverFx.new()
	panel.add_child(fx)
	fx.setup(panel, accent, offer.rarity == RewardOffer.Rarity.RARE, float(index) * 0.06)
	return panel


func _on_offer_pressed(index: int) -> void:
	reward_chosen.emit(index)


static func impact_text(offer: RewardOffer, deck_ids: Array[StringName]) -> String:
	if offer == null:
		return ""
	if offer.type == RewardOffer.Type.RELIC:
		return "РАБОТАЕТ ВЕСЬ ЗАБЕГ"
	if offer.type != RewardOffer.Type.CARD and offer.type != RewardOffer.Type.UPGRADE:
		return ""
	var probe_deck: Array[StringName] = []
	for card_id in deck_ids:
		probe_deck.append(card_id)
	var target_color := -1
	var before_state := RunState.new()
	before_state.deck = probe_deck.duplicate()
	var after_state := RunState.new()
	after_state.deck = probe_deck.duplicate()
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card == null:
			return ""
		target_color = card.color
		after_state.deck.append(offer.id)
	else:
		var from_id := StringName(str(offer.payload.get("from", "")))
		var to_id := StringName(str(offer.payload.get("to", "")))
		var to_card := CardCatalog.get_card(to_id)
		if to_card == null or from_id == &"":
			return ""
		target_color = to_card.color
		var replaced := false
		for card_index in after_state.deck.size():
			if not replaced and after_state.deck[card_index] == from_id:
				after_state.deck[card_index] = to_id
				replaced = true
	if target_color < 0:
		var any_card := CardCatalog.get_card(offer.id)
		if offer.type == RewardOffer.Type.CARD and any_card != null \
				and any_card.color == CardResource.ANY_COLOR:
			return "АКТИВИРУЕТ ВСЕ КАРТЫ КОЛОДЫ"
		return ""
	var before_score := _typical_match_score(before_state, target_color)
	var after_score := _typical_match_score(after_state, target_color)
	if before_score == after_score:
		return "ДОБАВИТ НОВЫЙ ЭФФЕКТ В КОЛОДУ"
	return "ПРИМЕР ГРУППЫ 3: СЕЙЧАС %d ОЧКОВ, СТАНЕТ %d" % [before_score, after_score]


static func _typical_match_score(state: RunState, piece_type: int) -> int:
	var group := MatchThreeLogic.MatchGroup.new()
	group.piece_type = piece_type
	group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	group.tier = MatchThreeLogic.Tier.BASE
	var deck_manager := DeckManager.new(null, null, state, EventRNG.new(0, 1))
	var preview := deck_manager.preview_match_group(group)
	return int(preview.get("score", 0))


func _deck_subtitle(deck_ids: Array[StringName]) -> String:
	if deck_ids.is_empty():
		return "СОБИРАЙ КОЛОДУ ПОД СВОЙ ЦВЕТ: КАРТЫ ДОБАВЛЯЮТ СИЛУ И МНОЖИТЕЛЬ"
	var full_prefix := ""
	if deck_ids.size() >= RunState.MAX_DECK_SIZE:
		full_prefix = "КОЛОДА ПОЛНА (%d): НОВЫЕ КАРТЫ НЕДОСТУПНЫ / " % RunState.MAX_DECK_SIZE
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
		return full_prefix + "В КОЛОДЕ ПОКА ТОЛЬКО РАДУЖНЫЕ КАРТЫ"
	return full_prefix + "КОЛОДА: %s" % ", ".join(names)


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


func _offer_accent(offer: RewardOffer) -> Color:
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card != null and card.color >= 0:
			return PieceVisual.color_for(card.color).lightened(0.18)
	return _rarity_color(offer.rarity)


func _offer_name_color(offer: RewardOffer) -> Color:
	var piece_type := _offer_card_color(offer)
	if piece_type >= 0:
		return PieceVisual.color_for(piece_type).lightened(0.28)
	return UiStyle.COLOR_WHITE


func _offer_card_color(offer: RewardOffer) -> int:
	if offer.type == RewardOffer.Type.CARD:
		var card := CardCatalog.get_card(offer.id)
		if card != null:
			return card.color
	elif offer.type == RewardOffer.Type.UPGRADE:
		var to_id := StringName(str(offer.payload.get("to", "")))
		var to_card := CardCatalog.get_card(to_id)
		if to_card != null:
			return to_card.color
		var from_id := StringName(str(offer.payload.get("from", "")))
		var from_card := CardCatalog.get_card(from_id)
		if from_card != null:
			return from_card.color
	return -1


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
