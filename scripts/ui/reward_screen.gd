class_name RewardScreen
extends CanvasLayer

signal reward_chosen(index: int)
signal buy_requested(offer_index: int)
signal reroll_requested
signal continue_requested

var _options_row: HBoxContainer
var _title_label: Label
var _subtitle_label: RichTextLabel
var _slots_label: Label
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
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(1000.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 16))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	box.add_child(header_row)
	_title_label = UiStyle.make_label("ВЫБЕРИ НАГРАДУ", 28, UiStyle.COLOR_YELLOW)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_title_label)
	_slots_label = UiStyle.make_label("КОЛОДА: 0 / %d" % RunState.MAX_DECK_SIZE, 15, UiStyle.COLOR_CYAN)
	_slots_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(_slots_label)
	_subtitle_label = ColorText.make_label("", 13, UiStyle.COLOR_MUTED)
	box.add_child(_subtitle_label)
	_options_row = HBoxContainer.new()
	_options_row.add_theme_constant_override("separation", 12)
	_options_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_options_row)
	var hint := UiStyle.make_label(
		"ВЫБЕРИ ОДНУ НАГРАДУ - ПОСЛЕ НЕЁ ОТКРОЕТСЯ МАГАЗИН / КОЛОДА: ДО %d КАРТ" % RunState.MAX_DECK_SIZE,
		11,
		UiStyle.COLOR_MUTED
	)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	UiStyle.attach_viewport_fit(_panel, 14.0)


func show_offers(
	offers: Array[RewardOffer],
	title: String = "ВЫБЕРИ НАГРАДУ",
	deck_ids: Array[StringName] = []
) -> void:
	_title_label.text = title
	_slots_label.text = "КОЛОДА: %d / %d" % [deck_ids.size(), RunState.MAX_DECK_SIZE]
	_slots_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_PINK if deck_ids.size() >= RunState.MAX_DECK_SIZE else UiStyle.COLOR_CYAN
	)
	ColorText.set_plain_text(_subtitle_label, _deck_subtitle(deck_ids))
	UiStyle.clear_children(_options_row)
	for index in offers.size():
		_options_row.add_child(_build_offer_card(offers[index], index, deck_ids))
	if offers.is_empty():
		_options_row.add_child(UiStyle.make_label("НАГРАД НЕТ", 20, UiStyle.COLOR_MUTED))
	visible = true
	UiStyle.apply_viewport_fit(_panel)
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
) -> CardView:
	var accent := _offer_accent(offer)
	var icon_color := _offer_icon_color(offer)
	var card: CardResource = null
	if offer.type == RewardOffer.Type.CARD:
		card = CardCatalog.get_card(offer.id)
	var tier := 0
	var effect_type: StringName = &"spawn_gold_cells"
	if card != null:
		tier = card.tier
		effect_type = card.effect_type
	if offer.type == RewardOffer.Type.UPGRADE:
		tier = 1
		effect_type = &"spawn_rainbow_cells"
	elif offer.type == RewardOffer.Type.RELIC:
		effect_type = &"spawn_gold_cells"
	var deck_full := deck_ids.size() >= RunState.MAX_DECK_SIZE
	var blocked := offer.type == RewardOffer.Type.CARD and deck_full
	var synergy := offer_synergy_text(offer, deck_ids)
	var synergy_color := UiStyle.COLOR_CYAN
	if offer_strengthens_main_color(offer, deck_ids):
		synergy_color = UiStyle.COLOR_YELLOW
	var button_text := "ВЗЯТЬ"
	if blocked:
		button_text = "НЕТ МЕСТА"
	var actions: Array = [
		{
			"text": button_text,
			"accent": UiStyle.COLOR_YELLOW,
			"font_size": 19,
			"disabled": blocked,
			"callback": Callable(self, "_on_offer_pressed").bind(index),
		},
	]
	var view := CardView.new()
	view.custom_minimum_size = Vector2(0.0, 330.0)
	view.setup({
		"kind": _type_label(offer.type),
		"title": offer.display_name,
		"card_id": offer.id,
		"icon_color": icon_color,
		"tier": tier,
		"effect_type": String(effect_type),
		"accent": accent,
		"name_color": _offer_name_color(offer),
		"badges": _offer_badges(offer),
		"description": offer.description,
		"synergy": synergy,
		"synergy_color": synergy_color,
		"impact": impact_text(offer, deck_ids),
		"foil": offer.rarity == RewardOffer.Rarity.RARE,
		"intro_delay": float(index) * 0.06,
		"actions": actions,
	})
	return view


func _on_offer_pressed(index: int) -> void:
	reward_chosen.emit(index)


static func deck_color_summary(deck_ids: Array[StringName]) -> Dictionary:
	var counts: Dictionary = {}
	for card_id in deck_ids:
		var card := CardCatalog.get_card(card_id)
		if card != null and card.color >= 0:
			counts[card.color] = int(counts.get(card.color, 0)) + 1
	var main_color := -1
	var main_count := 0
	for piece_type in GridManager.PIECE_TYPES:
		var count := int(counts.get(piece_type, 0))
		if count > main_count:
			main_count = count
			main_color = piece_type
	var synergy_edges := 0
	for card_id in deck_ids:
		var card := CardCatalog.get_card(card_id)
		if card == null or card.synergy_color < 0 or card.synergy_color == card.color:
			continue
		if counts.has(card.synergy_color) and counts.has(card.color):
			synergy_edges += 1
	var warning := ""
	if counts.size() >= 4 and synergy_edges == 0:
		warning = "ВНИМАНИЕ: %d ЦВЕТОВ БЕЗ СИНЕРГИИ - ТРУДНО СОБИРАТЬ КОМБО" % counts.size()
	return {
		"counts": counts,
		"color": main_color,
		"count": main_count,
		"name": _color_name(main_color) if main_color >= 0 else "",
		"distinct": counts.size(),
		"synergy_edges": synergy_edges,
		"warning": warning,
	}


static func offer_target_color(offer: RewardOffer) -> int:
	if offer == null:
		return -1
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


static func offer_strengthens_main_color(
	offer: RewardOffer,
	deck_ids: Array[StringName]
) -> bool:
	var summary := deck_color_summary(deck_ids)
	var main_color := int(summary.get("color", -1))
	if main_color < 0:
		return false
	return offer_target_color(offer) == main_color


static func offer_synergy_text(offer: RewardOffer, deck_ids: Array[StringName]) -> String:
	if offer == null or offer.type == RewardOffer.Type.RELIC:
		return ""
	var after_deck: Array[StringName] = deck_ids.duplicate()
	if offer.type == RewardOffer.Type.CARD:
		if CardCatalog.get_card(offer.id) == null:
			return ""
		after_deck.append(offer.id)
	elif offer.type == RewardOffer.Type.UPGRADE:
		var from_id := StringName(str(offer.payload.get("from", "")))
		var to_id := StringName(str(offer.payload.get("to", "")))
		var index := after_deck.find(from_id)
		if index < 0 or CardCatalog.get_card(to_id) == null:
			return ""
		after_deck[index] = to_id
		var remove_id := StringName(str(offer.payload.get("remove_card", "")))
		if remove_id != &"" and after_deck.size() > 1:
			after_deck.erase(remove_id)
	else:
		return ""
	var before := deck_color_summary(deck_ids)
	var after := deck_color_summary(after_deck)
	if int(before.get("color", -1)) == int(after.get("color", -1)):
		return ""
	var names := ["КРАСНЫЙ", "СИНИЙ", "ЗЕЛЁНЫЙ", "ЖЁЛТЫЙ", "ФИОЛЕТОВЫЙ", "ОРАНЖЕВЫЙ"]
	return "ОСНОВНОЙ ЦВЕТ СТАНЕТ: %s" % names[int(after["color"])]


static func impact_text(offer: RewardOffer, deck_ids: Array[StringName]) -> String:
	if offer == null:
		return ""
	if offer.type == RewardOffer.Type.RELIC:
		return ""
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
		var remove_text := str(offer.payload.get("remove_card", ""))
		if not remove_text.is_empty() and after_state.deck.size() > 1:
			var remove_id := StringName(remove_text)
			for card_index in after_state.deck.size():
				if after_state.deck[card_index] == remove_id:
					after_state.deck.remove_at(card_index)
					break
	if target_color < 0:
		return ""
	var target_card := CardCatalog.get_card(offer.id if offer.type == RewardOffer.Type.CARD else StringName(str(offer.payload.get("to", ""))))
	var match_size := 3 + target_card.tier
	var before_score := _typical_match_score(before_state, target_color, match_size)
	var after_score := _typical_match_score(after_state, target_color, match_size)
	if before_score == after_score:
		return ""
	return "СОВПАДЕНИЕ %d: %d → %d ОЧКОВ" % [match_size, before_score, after_score]


static func _typical_match_score(state: RunState, piece_type: int, match_size: int = 3) -> int:
	var group := MatchThreeLogic.MatchGroup.new()
	group.piece_type = piece_type
	for index in match_size:
		group.cells.append(Vector2i(index, 0))
	group.tier = match_size - 3
	var deck_manager := DeckManager.new(null, null, state, EventRNG.new(0, 1))
	var preview := deck_manager.preview_match_group(group)
	return int(preview.get("score", 0))


func _deck_subtitle(deck_ids: Array[StringName]) -> String:
	if deck_ids.is_empty():
		return "СОБИРАЙ КОЛОДУ ПОД СВОЙ ЦВЕТ: КАРТЫ ДОБАВЛЯЮТ СИЛУ И МНОЖИТЕЛЬ"
	var full_prefix := ""
	if deck_ids.size() >= RunState.MAX_DECK_SIZE:
		full_prefix = "КОЛОДА ПОЛНА (%d / %d): ПРОДАЙ ИЛИ УЛУЧШИ КАРТУ В МАГАЗИНЕ / " % [
			deck_ids.size(),
			RunState.MAX_DECK_SIZE,
		]
	var summary := deck_color_summary(deck_ids)
	var counts: Dictionary = summary.get("counts", {})
	var names: Array[String] = []
	for piece_type in GridManager.PIECE_TYPES:
		var count := int(counts.get(piece_type, 0))
		if count > 0:
			names.append("%s%s: %d" % [
				ColorText.color_symbol(piece_type),
				_color_name(piece_type),
				count,
			])
	var main_color := int(summary.get("color", -1))
	var main_text := "В КОЛОДЕ ПОКА ТОЛЬКО РАДУЖНЫЕ КАРТЫ"
	if main_color >= 0:
		main_text = "ОСНОВНОЙ ЦВЕТ: %s %s (%d)" % [
			ColorText.color_symbol(main_color),
			str(summary.get("name", "")),
			int(summary.get("count", 0)),
		]
	var result_text := "%s%s" % [full_prefix, main_text]
	if not names.is_empty():
		result_text += " / КОЛОДА: %s" % ", ".join(names)
	var warning := str(summary.get("warning", ""))
	if not warning.is_empty():
		result_text += " / " + warning
	return result_text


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
		if card != null:
			return UiStyle.card_accent(card.color, _rarity_color(offer.rarity))
	elif offer.type == RewardOffer.Type.RELIC:
		var relic := RelicEffects.get_relic(offer.id)
		return UiStyle.relic_accent(relic, _rarity_color(offer.rarity))
	elif offer.type == RewardOffer.Type.UPGRADE:
		return UiStyle.card_accent(
			offer_target_color(offer),
			_rarity_color(offer.rarity)
		)
	return _rarity_color(offer.rarity)


func _offer_name_color(offer: RewardOffer) -> Color:
	if offer.type == RewardOffer.Type.RELIC:
		var relic := RelicEffects.get_relic(offer.id)
		if RelicEffects.target_color(relic) >= 0:
			return UiStyle.relic_accent(relic).lightened(0.12)
		return UiStyle.COLOR_WHITE
	var piece_type := _offer_card_color(offer)
	if piece_type >= 0:
		return PieceVisual.color_for(piece_type).lightened(0.28)
	if piece_type == CardResource.ANY_COLOR:
		return Color(0.94, 0.88, 1.0, 1.0)
	return UiStyle.COLOR_WHITE


func _offer_card_color(offer: RewardOffer) -> int:
	return offer_target_color(offer)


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
