class_name RewardTable
extends RefCounted

const REWARD_OPTION_COUNT := 3

class OfferTemplate extends RefCounted:
	var type: RewardOffer.Type
	var id: StringName
	var display_name: String
	var description: String
	var value: int
	var rarity: RewardOffer.Rarity
	var min_floor: int
	var payload: Dictionary

	func _init(
		p_type: RewardOffer.Type,
		p_id: StringName,
		p_display_name: String,
		p_description: String,
		p_value: int,
		p_rarity: RewardOffer.Rarity,
		p_min_floor: int,
		p_payload: Dictionary = {}
	) -> void:
		type = p_type
		id = p_id
		display_name = p_display_name
		description = p_description
		value = p_value
		rarity = p_rarity
		min_floor = p_min_floor
		payload = p_payload


var _templates: Array[OfferTemplate] = []


func _init() -> void:
	_build_catalogs()
	_add_shard_templates()


static func upgraded_card_id(card_id: StringName) -> StringName:
	match card_id:
		&"red_orb":
			return &"red_laser"
		&"blue_ice":
			return &"blue_glacier"
		&"green_growth":
			return &"green_forest"
		&"purple_vortex":
			return &"purple_maelstrom"
		&"orange_ram":
			return &"orange_avalanche"
	return &""


func generate_options(
	rng: RandomNumberGenerator,
	floor_number: int,
	floor_type: FloorData.FloorType,
	run_state: RunState
) -> Array[RewardOffer]:
	var available := _available_templates(floor_number, run_state)
	var safe_templates: Array[OfferTemplate] = []
	var other_templates: Array[OfferTemplate] = []
	for template in available:
		if _is_safe_template(template):
			safe_templates.append(template)
		else:
			other_templates.append(template)
	var offers: Array[RewardOffer] = []
	var used_ids: Array[StringName] = []
	_pick_and_append(rng, safe_templates, floor_number, floor_type, used_ids, offers)
	var build_templates: Array[OfferTemplate] = []
	for template in other_templates:
		if template.type == RewardOffer.Type.CARD \
				or (template.type == RewardOffer.Type.UPGRADE and template.id == RewardOffer.UPGRADE_CARD_ID):
			build_templates.append(template)
	if not build_templates.is_empty():
		_pick_and_append(rng, build_templates, floor_number, floor_type, used_ids, offers)
	if floor_type == FloorData.FloorType.BOSS:
		var relic_candidates: Array[OfferTemplate] = []
		for template in other_templates:
			if template.type == RewardOffer.Type.RELIC and not used_ids.has(template.id):
				relic_candidates.append(template)
		if not relic_candidates.is_empty():
			_pick_and_append(rng, relic_candidates, floor_number, floor_type, used_ids, offers)
	while offers.size() < REWARD_OPTION_COUNT:
		var candidates: Array[OfferTemplate] = []
		for template in other_templates:
			if used_ids.has(template.id):
				continue
			if template.type == RewardOffer.Type.CARD and offers.size() < REWARD_OPTION_COUNT - 1 and _has_card_offer(offers):
				continue
			candidates.append(template)
		if candidates.is_empty():
			for template in other_templates:
				if not used_ids.has(template.id):
					candidates.append(template)
		if candidates.is_empty():
			for template in safe_templates:
				if not used_ids.has(template.id):
					candidates.append(template)
		if candidates.is_empty():
			break
		_pick_and_append(rng, candidates, floor_number, floor_type, used_ids, offers)
	if offers.size() < REWARD_OPTION_COUNT:
		push_error("Reward table produced only %d offers." % offers.size())
	return offers


func generate_shop_options(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Array[RewardOffer]:
	var candidates: Array[OfferTemplate] = []
	for template in _available_templates(floor_number, run_state):
		if template.type == RewardOffer.Type.CARD \
				or template.type == RewardOffer.Type.RELIC \
				or (template.type == RewardOffer.Type.UPGRADE and template.id == RewardOffer.UPGRADE_CARD_ID):
			candidates.append(template)
	var offers: Array[RewardOffer] = []
	var used_ids: Array[StringName] = []
	while offers.size() < REWARD_OPTION_COUNT and not candidates.is_empty():
		var available_candidates: Array[OfferTemplate] = []
		for template in candidates:
			if not used_ids.has(template.id):
				available_candidates.append(template)
		if available_candidates.is_empty():
			break
		var picked := _pick_weighted(
			rng,
			available_candidates,
			floor_number,
			FloorData.FloorType.SHOP
		)
		used_ids.append(picked.id)
		offers.append(_create_offer(picked, floor_number, FloorData.FloorType.SHOP))
	return offers


static func offer_price(offer: RewardOffer, floor_number: int) -> int:
	if offer == null:
		return 0
	var base := 10 + floor_number * 2
	match offer.type:
		RewardOffer.Type.CARD:
			if offer.rarity == RewardOffer.Rarity.UNCOMMON:
				base += 8
			elif offer.rarity == RewardOffer.Rarity.RARE:
				base += 18
		RewardOffer.Type.RELIC:
			base += 5
			if offer.rarity == RewardOffer.Rarity.UNCOMMON:
				base += 8
			elif offer.rarity == RewardOffer.Rarity.RARE:
				base += 18
		RewardOffer.Type.UPGRADE:
			base += 4
		_:
			base += 2
	return base


func _has_card_offer(offers: Array[RewardOffer]) -> bool:
	for offer in offers:
		if offer.type == RewardOffer.Type.CARD or offer.type == RewardOffer.Type.UPGRADE:
			return true
	return false


func _pick_and_append(
	rng: RandomNumberGenerator,
	candidates: Array[OfferTemplate],
	floor_number: int,
	floor_type: FloorData.FloorType,
	used_ids: Array[StringName],
	offers: Array[RewardOffer]
) -> void:
	if candidates.is_empty():
		return
	var template := _pick_weighted(rng, candidates, floor_number, floor_type)
	used_ids.append(template.id)
	offers.append(_create_offer(template, floor_number, floor_type))


func _pick_weighted(
	rng: RandomNumberGenerator,
	candidates: Array[OfferTemplate],
	floor_number: int,
	floor_type: FloorData.FloorType
) -> OfferTemplate:
	var total_weight := 0.0
	for template in candidates:
		total_weight += _template_weight(template, floor_number, floor_type)
	var roll := rng.randf() * total_weight
	var accumulated := 0.0
	for template in candidates:
		accumulated += _template_weight(template, floor_number, floor_type)
		if roll <= accumulated:
			return template
	return candidates[candidates.size() - 1]


func _template_weight(
	template: OfferTemplate,
	floor_number: int,
	floor_type: FloorData.FloorType
) -> float:
	var base_weight: float
	match template.rarity:
		RewardOffer.Rarity.UNCOMMON:
			base_weight = 3.0
		RewardOffer.Rarity.RARE:
			base_weight = 1.4
		_:
			base_weight = 5.0
	if template.rarity == RewardOffer.Rarity.UNCOMMON:
		base_weight *= 1.0 + 0.05 * float(floor_number - 1)
	elif template.rarity == RewardOffer.Rarity.RARE:
		base_weight *= 1.0 + 0.12 * float(floor_number - 1)
	if _is_safe_template(template):
		if template.type == RewardOffer.Type.GOLD:
			base_weight = 2.4 if floor_type == FloorData.FloorType.BOSS else 2.0
		else:
			base_weight = 1.4
	elif floor_type == FloorData.FloorType.ELITE:
		if template.type == RewardOffer.Type.RELIC or template.rarity != RewardOffer.Rarity.COMMON:
			base_weight *= 1.5
	elif floor_type == FloorData.FloorType.BOSS:
		if template.type == RewardOffer.Type.RELIC:
			base_weight *= 2.5
		elif template.rarity == RewardOffer.Rarity.RARE:
			base_weight *= 2.0
		elif template.rarity == RewardOffer.Rarity.COMMON and template.type == RewardOffer.Type.CARD:
			base_weight *= 0.4
		elif template.type == RewardOffer.Type.UPGRADE:
			base_weight *= 1.2
	return maxf(base_weight, 0.0)


func _create_offer(
	template: OfferTemplate,
	floor_number: int,
	floor_type: FloorData.FloorType
) -> RewardOffer:
	var offer := RewardOffer.new()
	offer.type = template.type
	offer.id = template.id
	offer.display_name = template.display_name
	offer.description = template.description
	offer.rarity = template.rarity
	offer.payload = template.payload.duplicate(true)
	if template.type == RewardOffer.Type.GOLD:
		offer.value = _gold_value(floor_number, floor_type)
	else:
		offer.value = template.value
	return offer


func _gold_value(floor_number: int, floor_type: FloorData.FloorType) -> int:
	if floor_type == FloorData.FloorType.BOSS:
		return 20 + floor_number * 3
	return 10 + floor_number * 2


func _available_templates(floor_number: int, run_state: RunState) -> Array[OfferTemplate]:
	var available: Array[OfferTemplate] = []
	for template in _templates:
		if template.min_floor > floor_number:
			continue
		if template.type == RewardOffer.Type.RELIC \
				and run_state != null \
				and run_state.relic_ids.has(template.id):
			continue
		if template.type == RewardOffer.Type.CARD \
				and run_state != null \
				and not run_state.unlocked_cards.is_empty() \
				and not run_state.unlocked_cards.has(template.id):
			continue
		available.append(template)
	if run_state != null:
		var upgrade_template := _build_card_upgrade_template(run_state)
		if upgrade_template != null:
			available.append(upgrade_template)
	return available


func _build_card_upgrade_template(run_state: RunState) -> OfferTemplate:
	for card_id in run_state.deck:
		var upgraded_id := upgraded_card_id(card_id)
		if upgraded_id == &"":
			continue
		return OfferTemplate.new(
			RewardOffer.Type.UPGRADE,
			RewardOffer.UPGRADE_CARD_ID,
			"Улучшение карты",
			"%s В %s" % [_card_name(card_id), _card_name(upgraded_id)],
			0,
			RewardOffer.Rarity.UNCOMMON,
			1,
			{"from": card_id, "to": upgraded_id}
		)
	return null


func _card_name(card_id: StringName) -> String:
	for template in _templates:
		if template.type == RewardOffer.Type.CARD and template.id == card_id:
			return template.display_name
	return String(card_id)


func _is_safe_template(template: OfferTemplate) -> bool:
	if template.type == RewardOffer.Type.GOLD:
		return true
	if template.type != RewardOffer.Type.UPGRADE:
		return false
	return template.id == RewardOffer.UPGRADE_HEAL_ID or template.id == RewardOffer.UPGRADE_MAX_HP_ID


func _build_catalogs() -> void:
	_templates = [
		_card(&"red_orb", "Красный шар", "Тройка красных: +15 очков.", RewardOffer.Rarity.COMMON, 1),
		_card(&"blue_ice", "Синий лёд", "Тройка синих: замораживает случайную фишку на 2 хода.", RewardOffer.Rarity.COMMON, 1),
		_card(&"green_growth", "Зелёный рост", "Тройка зелёных: создаёт 2 новые фишки в пустых клетках.", RewardOffer.Rarity.COMMON, 1),
		_card(&"yellow_spark", "Жёлтая искра", "Тройка жёлтых: +10 очков.", RewardOffer.Rarity.COMMON, 1),
		_card(&"orange_ram", "Оранжевый таран", "Тройка оранжевых: снимает 3 случайные фишки.", RewardOffer.Rarity.COMMON, 1),
		_card(&"purple_vortex", "Фиолетовый вихрь", "Тройка фиолетовых: +1 заряд рычага.", RewardOffer.Rarity.COMMON, 2),
		_card(&"red_laser", "Красный лазер", "4+ красных в группе: +25 очков и очистка ряда.", RewardOffer.Rarity.UNCOMMON, 2),
		_card(&"blue_glacier", "Синий айсберг", "4+ синих в группе: замораживает 2 фишки на 2 хода.", RewardOffer.Rarity.UNCOMMON, 2),
		_card(&"green_forest", "Зелёный лес", "4+ зелёных в группе: создаёт 4 новые фишки.", RewardOffer.Rarity.UNCOMMON, 2),
		_card(&"yellow_bolt", "Жёлтая молния", "4+ жёлтых в группе: очищает весь столбец.", RewardOffer.Rarity.UNCOMMON, 2),
		_card(&"purple_maelstrom", "Фиолетовый водоворот", "4+ фиолетовых в группе: +2 заряда рычага.", RewardOffer.Rarity.UNCOMMON, 3),
		_card(&"orange_avalanche", "Оранжевая лавина", "4+ оранжевых в группе: снимает 5 случайных фишек.", RewardOffer.Rarity.UNCOMMON, 3),
		_card(&"rainbow_bridge", "Радужный мост", "5+ в группе или сложная форма: активирует эффекты всех карт колоды.", RewardOffer.Rarity.RARE, 4),
		_relic(&"charge_core", "Зарядное ядро", "Максимум зарядов рычага +1 и ещё +1 заряд сейчас.", RewardOffer.Rarity.COMMON, 1, 1),
		_relic(&"gold_magnet", "Золотой магнит", "Золото за этаж увеличивается на 25%.", RewardOffer.Rarity.COMMON, 1, 25),
		_relic(&"stone_heart", "Каменное сердце", "Максимум HP +10 и +10 HP сразу.", RewardOffer.Rarity.COMMON, 1, 10),
		_relic(&"echo_cascade", "Эхо каскада", "Каждый каскад глубиной 2+ даёт +1 заряд рычага.", RewardOffer.Rarity.UNCOMMON, 2, 1),
		_relic(&"free_lever", "Свободный рычаг", "Даёт +1 поворот рычага на каждом этаже (всего 2), заряды не тратятся.", RewardOffer.Rarity.UNCOMMON, 2, 0),
		_relic(&"red_lens", "Красная линза", "Карты красного цвета срабатывают дважды.", RewardOffer.Rarity.RARE, 3, 2),
		_relic(&"second_wind", "Второе дыхание", "Первое смертельное повреждение за забег оставляет 1 HP.", RewardOffer.Rarity.RARE, 3, 1),
		_relic(&"rainbow_prism", "Радужная призма", "Радужный мост активирует эффекты карт колоды дважды.", RewardOffer.Rarity.RARE, 4, 2),
		OfferTemplate.new(
			RewardOffer.Type.GOLD,
			RewardOffer.GOLD_ID,
			"Золото",
			"Добавляет золото в казну забега.",
			0,
			RewardOffer.Rarity.COMMON,
			1
		),
		_heal_upgrade(&"heal", "Восстановление", "Восстановить 8 HP.", 8, RewardOffer.Rarity.COMMON, 1),
		_heal_upgrade(&"max_hp", "Закалка", "Максимум HP +5 и восстановить 5 HP.", 5, RewardOffer.Rarity.COMMON, 1),
		OfferTemplate.new(
			RewardOffer.Type.UPGRADE,
			RewardOffer.UPGRADE_GRAVITY_CHARGE_ID,
			"Резерв рычага",
			"Максимум зарядов рычага +1 и +1 заряд сейчас.",
			1,
			RewardOffer.Rarity.UNCOMMON,
			2
		),
	]


func _add_shard_templates() -> void:
	for path in RuleShardManager.DEFAULT_SHARD_PATHS:
		var resource: Resource = load(path)
		if not resource is RuleShardResource:
			continue
		var shard: RuleShardResource = resource
		var rarity := RewardOffer.Rarity.COMMON
		if shard.rarity == 2:
			rarity = RewardOffer.Rarity.UNCOMMON
		elif shard.rarity >= 3:
			rarity = RewardOffer.Rarity.RARE
		_templates.append(OfferTemplate.new(
			RewardOffer.Type.SHARD,
			shard.id,
			shard.display_name,
			shard.description,
			shard.duration_turns,
			rarity,
			maxi(shard.rarity, 1),
			{"shard_id": shard.id}
		))


func _card(
	id: StringName,
	display_name: String,
	description: String,
	rarity: RewardOffer.Rarity,
	min_floor: int
) -> OfferTemplate:
	return OfferTemplate.new(
		RewardOffer.Type.CARD,
		id,
		display_name,
		description,
		0,
		rarity,
		min_floor
	)


func _relic(
	id: StringName,
	display_name: String,
	description: String,
	rarity: RewardOffer.Rarity,
	min_floor: int,
	value: int
) -> OfferTemplate:
	return OfferTemplate.new(
		RewardOffer.Type.RELIC,
		id,
		display_name,
		description,
		value,
		rarity,
		min_floor
	)


func _heal_upgrade(
	id: StringName,
	display_name: String,
	description: String,
	value: int,
	rarity: RewardOffer.Rarity,
	min_floor: int
) -> OfferTemplate:
	return OfferTemplate.new(
		RewardOffer.Type.UPGRADE,
		id,
		display_name,
		description,
		value,
		rarity,
		min_floor
	)
