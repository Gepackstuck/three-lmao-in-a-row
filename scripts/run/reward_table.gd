class_name RewardTable
extends RefCounted

const REWARD_OPTION_COUNT := 3
const RARITY_COMMON := 0
const RARITY_UNCOMMON := 1
const RARITY_RARE := 2

class OfferTemplate extends RefCounted:
	var type: RewardOffer.Type
	var id: StringName
	var display_name: String
	var description: String
	var value: int
	var rarity: RewardOffer.Rarity
	var min_floor: int
	var payload: Dictionary
	var color: int = -1

	func _init(
		p_type: RewardOffer.Type,
		p_id: StringName,
		p_display_name: String,
		p_description: String,
		p_value: int,
		p_rarity: RewardOffer.Rarity,
		p_min_floor: int,
		p_payload: Dictionary = {},
		p_color: int = -1
	) -> void:
		type = p_type
		id = p_id
		display_name = p_display_name
		description = p_description
		value = p_value
		rarity = p_rarity
		min_floor = p_min_floor
		payload = p_payload
		color = p_color


static func upgraded_card_id(card_id: StringName) -> StringName:
	var card := CardCatalog.get_card(card_id)
	if card == null:
		return &""
	return card.upgrade_id


func generate_options(
	rng: RandomNumberGenerator,
	floor_number: int,
	floor_type: FloorData.FloorType,
	run_state: RunState
) -> Array[RewardOffer]:
	var deck_colors := _deck_colors(run_state)
	var card_templates := _card_templates_for_state(run_state)
	var relic_templates := _relic_templates(run_state)
	var upgrade_template := _build_card_upgrade_template(run_state)
	var offers: Array[RewardOffer] = []
	var used_ids: Array[StringName] = []
	var matching: Array[OfferTemplate] = []
	for template in card_templates:
		if deck_colors.has(template.color):
			matching.append(template)
	if upgrade_template != null:
		matching.append(upgrade_template)
	_append_pick(rng, matching, floor_number, floor_type, used_ids, offers)
	var fresh: Array[OfferTemplate] = []
	for template in card_templates:
		if not deck_colors.has(template.color) and not used_ids.has(template.id):
			fresh.append(template)
	for template in relic_templates:
		if not used_ids.has(template.id):
			fresh.append(template)
	_append_pick(rng, fresh, floor_number, floor_type, used_ids, offers)
	var rest: Array[OfferTemplate] = []
	for template in card_templates:
		if not used_ids.has(template.id):
			rest.append(template)
	for template in relic_templates:
		if not used_ids.has(template.id):
			rest.append(template)
	if upgrade_template != null and not used_ids.has(upgrade_template.id):
		rest.append(upgrade_template)
	if floor_type == FloorData.FloorType.BOSS or floor_type == FloorData.FloorType.ELITE:
		var has_relic_offer := false
		for offer in offers:
			if offer.type == RewardOffer.Type.RELIC:
				has_relic_offer = true
		if not has_relic_offer:
			var guaranteed_relics: Array[OfferTemplate] = []
			for template in rest:
				if template.type == RewardOffer.Type.RELIC and not used_ids.has(template.id):
					guaranteed_relics.append(template)
			if not guaranteed_relics.is_empty():
				_append_pick(rng, guaranteed_relics, floor_number, floor_type, used_ids, offers)
	while offers.size() < REWARD_OPTION_COUNT and not rest.is_empty():
		_append_pick(rng, rest, floor_number, floor_type, used_ids, offers)
		var filtered: Array[OfferTemplate] = []
		for template in rest:
			if not used_ids.has(template.id):
				filtered.append(template)
		rest = filtered
	for fallback_index in range(offers.size(), REWARD_OPTION_COUNT):
		var reserve := RewardOffer.new()
		reserve.type = RewardOffer.Type.GOLD
		reserve.id = RewardOffer.GOLD_ID
		reserve.value = 12 + floor_number * 2 + fallback_index * 4
		reserve.display_name = "Золотой резерв"
		reserve.description = "+%d золота. Колода и реликвии заполнены — награда остаётся полезной." % reserve.value
		reserve.rarity = RewardOffer.Rarity.COMMON
		offers.append(reserve)
	if floor_type == FloorData.FloorType.BOSS or floor_type == FloorData.FloorType.ELITE:
		_apply_compound_variants(rng, offers, run_state)
	return offers


static func _apply_compound_variants(
	rng: RandomNumberGenerator,
	offers: Array[RewardOffer],
	run_state: RunState
) -> void:
	if run_state == null:
		return
	for offer in offers:
		if offer.type != RewardOffer.Type.UPGRADE or offer.id != RewardOffer.UPGRADE_CARD_ID:
			continue
		if offer.payload.has("remove_card") or run_state.deck.size() <= 1:
			break
		if rng.randf() > 0.72:
			break
		var from_id := StringName(str(offer.payload.get("from", "")))
		var to_id := StringName(str(offer.payload.get("to", "")))
		var remove_id := _pick_cleanup_card(run_state, from_id)
		if remove_id == &"":
			break
		var to_card := CardCatalog.get_card(to_id)
		var from_card := CardCatalog.get_card(from_id)
		var remove_card := CardCatalog.get_card(remove_id)
		if to_card == null or from_card == null or remove_card == null:
			break
		offer.payload["remove_card"] = String(remove_id)
		offer.display_name = "Улучшение + чистка"
		offer.description = "Улучшить %s до %s и убрать %s." % [
			from_card.display_name,
			to_card.display_name,
			remove_card.display_name,
		]
		break
	for offer in offers:
		if offer.type != RewardOffer.Type.RELIC or offer.payload.has("curse"):
			continue
		if rng.randf() > 0.5:
			continue
		var curse_id := _pick_curse_id(rng, run_state)
		if curse_id == &"":
			continue
		offer.payload["curse"] = String(curse_id)
		offer.description += "

ЦЕНА: следующий этаж - %s." % curse_description(curse_id)
		break


static func _pick_cleanup_card(run_state: RunState, keep_id: StringName) -> StringName:
	var counts: Dictionary = {}
	for card_id in run_state.deck:
		counts[card_id] = int(counts.get(card_id, 0)) + 1
	for card_id in run_state.deck:
		if card_id != keep_id and int(counts.get(card_id, 1)) >= 2:
			return card_id
	for index in range(run_state.deck.size() - 1, -1, -1):
		var card_id := run_state.deck[index]
		if card_id != keep_id:
			return card_id
	return &""


static func _pick_curse_id(rng: RandomNumberGenerator, run_state: RunState) -> StringName:
	if rng.randf() < 0.5:
		return &"curse_turn"
	var color_counts: Dictionary = {}
	var colors: Array[int] = []
	for card_id in run_state.deck:
		var card := CardCatalog.get_card(card_id)
		if card == null or card.color < 0:
			continue
		if not colors.has(card.color):
			colors.append(card.color)
		color_counts[card.color] = int(color_counts.get(card.color, 0)) + 1
	if colors.is_empty():
		return &"curse_turn"
	var main_color: int = colors[0]
	for color in colors:
		if int(color_counts.get(color, 0)) > int(color_counts.get(main_color, 0)):
			main_color = color
	return StringName("bane_%s" % _curse_color_key(main_color))


static func _curse_color_key(color: int) -> String:
	match color:
		GridManager.PieceType.RED:
			return "red"
		GridManager.PieceType.BLUE:
			return "blue"
		GridManager.PieceType.GREEN:
			return "green"
		GridManager.PieceType.YELLOW:
			return "yellow"
		GridManager.PieceType.PURPLE:
			return "purple"
		GridManager.PieceType.ORANGE:
			return "orange"
	return "red"


static func curse_description(curse_id: StringName) -> String:
	match curse_id:
		&"curse_turn":
			return "-1 ХОД НА СЛЕДУЮЩЕМ ЭТАЖЕ"
		&"bane_red":
			return "ЗАПРЕЩЕНЫ КРАСНЫЕ ФИШКИ"
		&"bane_blue":
			return "ЗАПРЕЩЕНЫ СИНИЕ ФИШКИ"
		&"bane_green":
			return "ЗАПРЕЩЕНЫ ЗЕЛЁНЫЕ ФИШКИ"
		&"bane_yellow":
			return "ЗАПРЕЩЕНЫ ЖЁЛТЫЕ ФИШКИ"
		&"bane_purple":
			return "ЗАПРЕЩЕНЫ ФИОЛЕТОВЫЕ ФИШКИ"
		&"bane_orange":
			return "ЗАПРЕЩЕНЫ ОРАНЖЕВЫЕ ФИШКИ"
	return str(curse_id).to_upper()


func generate_shop_options(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Array[RewardOffer]:
	var candidates := _card_templates_for_shop(run_state)
	candidates.append_array(_relic_templates(run_state))
	var upgrade_template := _build_card_upgrade_template(run_state)
	if upgrade_template != null:
		candidates.append(upgrade_template)
	var offers: Array[RewardOffer] = []
	var used_ids: Array[StringName] = []
	var featured: Array[OfferTemplate] = []
	for template in candidates:
		if template.rarity != RewardOffer.Rarity.COMMON:
			featured.append(template)
	if not featured.is_empty():
		_append_pick(rng, featured, floor_number, FloorData.FloorType.ELITE, used_ids, offers)
	while offers.size() < REWARD_OPTION_COUNT:
		var available: Array[OfferTemplate] = []
		for template in candidates:
			if not used_ids.has(template.id):
				available.append(template)
		if available.is_empty():
			break
		_append_pick(rng, available, floor_number, FloorData.FloorType.NORMAL, used_ids, offers)
	return offers


static func card_sell_price(card_id: StringName, floor_number: int) -> int:
	var card := CardCatalog.get_card(card_id)
	if card == null:
		return 1
	var offer := RewardOffer.new()
	offer.type = RewardOffer.Type.CARD
	offer.id = card.id
	offer.display_name = card.display_name
	if card.tier == CardResource.TierValue.ENHANCED:
		offer.rarity = RewardOffer.Rarity.UNCOMMON
	elif card.tier == CardResource.TierValue.RARE:
		offer.rarity = RewardOffer.Rarity.RARE
	if card.offer_rarity >= 0:
		offer.rarity = clampi(card.offer_rarity, 0, 2) as RewardOffer.Rarity
	var base_price := offer_price(offer, floor_number)
	return maxi(1, int(floor(float(base_price) * 0.5)))


static func offer_price(
	offer: RewardOffer,
	floor_number: int,
	run_state: RunState = null
) -> int:
	if offer == null:
		return 0
	var base := 8 + floor_number
	match offer.type:
		RewardOffer.Type.CARD:
			if offer.rarity == RewardOffer.Rarity.UNCOMMON:
				base += 5
			elif offer.rarity == RewardOffer.Rarity.RARE:
				base += 12
		RewardOffer.Type.RELIC:
			base += 4
			if offer.rarity == RewardOffer.Rarity.UNCOMMON:
				base += 5
			elif offer.rarity == RewardOffer.Rarity.RARE:
				base += 12
			if run_state != null:
				base += run_state.relic_ids.size() * 3
		RewardOffer.Type.UPGRADE:
			base += 3
		_:
			base += 2
	return base


func _append_pick(
	rng: RandomNumberGenerator,
	candidates: Array[OfferTemplate],
	floor_number: int,
	floor_type: FloorData.FloorType,
	used_ids: Array[StringName],
	offers: Array[RewardOffer]
) -> void:
	var available: Array[OfferTemplate] = []
	for template in candidates:
		if not used_ids.has(template.id):
			available.append(template)
	if available.is_empty():
		return
	var total_weight := 0.0
	for template in available:
		total_weight += _template_weight(template, floor_number, floor_type)
	var roll := rng.randf() * total_weight
	var accumulated := 0.0
	var chosen := available[available.size() - 1]
	for template in available:
		accumulated += _template_weight(template, floor_number, floor_type)
		if roll <= accumulated:
			chosen = template
			break
	used_ids.append(chosen.id)
	offers.append(_create_offer(chosen, floor_number, floor_type))


func _template_weight(
	template: OfferTemplate,
	floor_number: int,
	floor_type: FloorData.FloorType
) -> float:
	var base_weight := 5.0
	match template.rarity:
		RewardOffer.Rarity.UNCOMMON:
			base_weight = 3.0
		RewardOffer.Rarity.RARE:
			base_weight = 1.4
	if template.rarity == RewardOffer.Rarity.UNCOMMON:
		base_weight *= 1.0 + 0.05 * float(floor_number - 1)
	elif template.rarity == RewardOffer.Rarity.RARE:
		base_weight *= 1.0 + 0.12 * float(floor_number - 1)
	if template.type == RewardOffer.Type.RELIC:
		base_weight *= 0.45
	elif template.type == RewardOffer.Type.UPGRADE:
		base_weight *= 1.15
	if floor_type == FloorData.FloorType.ELITE and template.rarity != RewardOffer.Rarity.COMMON:
		base_weight *= 1.5
	elif floor_type == FloorData.FloorType.BOSS:
		if template.type == RewardOffer.Type.RELIC or template.rarity == RewardOffer.Rarity.RARE:
			base_weight *= 2.2
	return maxf(base_weight, 0.01)


func _create_offer(
	template: OfferTemplate,
	_floor_number: int,
	_floor_type: FloorData.FloorType
) -> RewardOffer:
	var offer := RewardOffer.new()
	offer.type = template.type
	offer.id = template.id
	offer.display_name = template.display_name
	offer.description = template.description
	offer.rarity = template.rarity
	offer.payload = template.payload.duplicate(true)
	offer.value = template.value
	return offer


func _deck_colors(run_state: RunState) -> Dictionary:
	var colors: Dictionary = {}
	if run_state == null:
		return colors
	for card_id in run_state.deck:
		var card := CardCatalog.get_card(card_id)
		if card != null and card.color >= 0:
			colors[card.color] = int(colors.get(card.color, 0)) + 1
	return colors


func _card_templates() -> Array[OfferTemplate]:
	var templates: Array[OfferTemplate] = []
	for card in CardCatalog.all_cards():
		var rarity := RewardOffer.Rarity.COMMON
		if card.tier == CardResource.TierValue.ENHANCED:
			rarity = RewardOffer.Rarity.UNCOMMON
		elif card.tier == CardResource.TierValue.RARE:
			rarity = RewardOffer.Rarity.RARE
		if card.offer_rarity >= 0:
			rarity = clampi(card.offer_rarity, 0, 2) as RewardOffer.Rarity
		templates.append(OfferTemplate.new(
			RewardOffer.Type.CARD,
			card.id,
			card.display_name,
			card.description,
			0,
			rarity,
			1,
			{},
			card.color
		))
	return templates


func _card_templates_for_state(run_state: RunState) -> Array[OfferTemplate]:
	var templates := _card_templates()
	if run_state == null:
		return templates
	if run_state.is_deck_full():
		return []
	return _filter_card_templates(templates, run_state)


func _card_templates_for_shop(run_state: RunState) -> Array[OfferTemplate]:
	var templates := _card_templates()
	if run_state == null:
		return templates
	return _filter_card_templates(templates, run_state)


func _filter_card_templates(
	templates: Array[OfferTemplate],
	run_state: RunState
) -> Array[OfferTemplate]:
	var filtered: Array[OfferTemplate] = []
	for template in templates:
		if template.rarity != RewardOffer.Rarity.COMMON and run_state.deck.has(template.id):
			continue
		filtered.append(template)
	return filtered


func _relic_templates(run_state: RunState) -> Array[OfferTemplate]:
	var templates: Array[OfferTemplate] = []
	if run_state != null and run_state.is_relic_full():
		return templates
	for relic in RelicEffects.all_relics():
		if run_state != null and run_state.relic_ids.has(relic.id):
			continue
		var rarity := RewardOffer.Rarity.COMMON
		if relic.rarity == 2:
			rarity = RewardOffer.Rarity.UNCOMMON
		elif relic.rarity >= 3:
			rarity = RewardOffer.Rarity.RARE
		templates.append(OfferTemplate.new(
			RewardOffer.Type.RELIC,
			relic.id,
			relic.display_name,
			relic.description,
			relic.effect_value,
			rarity,
			1
		))
	return templates


func _build_card_upgrade_template(run_state: RunState) -> OfferTemplate:
	if run_state == null:
		return null
	var counts: Dictionary = {}
	for card_id in run_state.deck:
		counts[card_id] = int(counts.get(card_id, 0)) + 1
	var chosen_id: StringName = &""
	for card_id in run_state.deck:
		if int(counts.get(card_id, 0)) >= 2 and upgraded_card_id(card_id) != &"":
			chosen_id = card_id
			break
	if chosen_id == &"":
		for card_id in run_state.deck:
			if upgraded_card_id(card_id) != &"":
				chosen_id = card_id
				break
	if chosen_id == &"":
		return null
	var chosen_upgrade := upgraded_card_id(chosen_id)
	var from_card := CardCatalog.get_card(chosen_id)
	var to_card := CardCatalog.get_card(chosen_upgrade)
	if from_card == null or to_card == null:
		return null
	return OfferTemplate.new(
		RewardOffer.Type.UPGRADE,
		RewardOffer.UPGRADE_CARD_ID,
		"Улучшение карты",
		"%s В %s" % [from_card.display_name, to_card.display_name],
		0,
		RewardOffer.Rarity.UNCOMMON,
		1,
		{"from": chosen_id, "to": chosen_upgrade},
		from_card.color
	)
