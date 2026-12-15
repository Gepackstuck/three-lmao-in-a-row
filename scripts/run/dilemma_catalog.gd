class_name DilemmaCatalog
extends RefCounted

const EFFECT_GOLD := &"gold"
const EFFECT_PAY_GOLD := &"pay_gold"
const EFFECT_TURNS_NEXT := &"turns_next"
const EFFECT_FREE_LEVER_NEXT := &"free_lever_next"
const EFFECT_UPGRADE_NEXT := &"upgrade_next"
const EFFECT_CURSE := &"curse"
const EFFECT_RELIC := &"relic"
const EFFECT_CARD := &"card"


static func should_offer(_seed_value: int, floor_number: int) -> bool:
	return floor_number > 0 and floor_number % 4 == 2


static func generate(seed_value: int, floor_number: int, run_state: RunState) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, floor_number, "dilemma"])
	var templates: Array[StringName] = [
		&"tax_inspector",
		&"color_contract",
		&"lever_bargain",
		&"workshop_deal",
	]
	if floor_number >= 3 and not _available_relics(run_state).is_empty():
		templates.append(&"dark_bargain")
	if floor_number >= 2 and (run_state == null or not run_state.is_deck_full()):
		templates.append(&"smuggler")
	var template_id: StringName = templates[rng.randi_range(0, templates.size() - 1)]
	match template_id:
		&"color_contract":
			return _color_contract(rng, floor_number, run_state)
		&"lever_bargain":
			return _lever_bargain(rng, floor_number, run_state)
		&"workshop_deal":
			return _workshop_deal(rng, floor_number, run_state)
		&"dark_bargain":
			return _dark_bargain(rng, floor_number, run_state)
		&"smuggler":
			return _smuggler(rng, floor_number, run_state)
	return _tax_inspector(rng, floor_number, run_state)


static func apply_choice(choice: Dictionary, run_state: RunState) -> void:
	if run_state == null or choice == null:
		return
	var effects_value: Variant = choice.get("effects", [])
	if not effects_value is Array:
		return
	var effects: Array = effects_value
	for effect_value in effects:
		if not effect_value is Dictionary:
			continue
		var effect: Dictionary = effect_value
		var effect_type := StringName(str(effect.get("type", "")))
		match effect_type:
			EFFECT_GOLD:
				run_state.add_gold(maxi(int(effect.get("value", 0)), 0))
			EFFECT_PAY_GOLD:
				run_state.spend_gold(maxi(int(effect.get("value", 0)), 0))
			EFFECT_TURNS_NEXT:
				run_state.pending_route_turns += maxi(int(effect.get("value", 1)), 1)
			EFFECT_FREE_LEVER_NEXT:
				run_state.pending_route_free_levers += maxi(int(effect.get("value", 1)), 1)
			EFFECT_UPGRADE_NEXT:
				run_state.pending_route_upgrades += maxi(int(effect.get("value", 1)), 1)
			EFFECT_CURSE:
				var curse_id := StringName(str(effect.get("id", "")))
				if curse_id != &"":
					run_state.pending_floor_curse_id = curse_id
			EFFECT_RELIC:
				var relic_id := StringName(str(effect.get("id", "")))
				if run_state.add_relic(relic_id):
					RelicEffects.apply_acquire(relic_id, run_state)
					run_state.record_relic_pick(relic_id)
			EFFECT_CARD:
				var card_id := StringName(str(effect.get("id", "")))
				if run_state.add_card(card_id):
					run_state.record_card_pick(card_id)


static func _tax_inspector(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Dictionary:
	var gold_big := 12 + floor_number * 2 + rng.randi_range(0, 6)
	var gold_small := 5 + floor_number
	var cost := 6 + floor_number * 2
	var choices: Array[Dictionary] = [
		{
			"title": "ВЗЯТЬ +%d ЗОЛОТА" % gold_big,
			"description": "СЛЕДУЮЩИЙ ЭТАЖ: -1 ХОД",
			"effects": [
				{"type": EFFECT_GOLD, "value": gold_big},
				{"type": EFFECT_CURSE, "id": "curse_turn"},
			],
		},
		{
			"title": "ЗАПЛАТИТЬ %d ЗОЛОТА" % cost,
			"description": "СЛЕДУЮЩИЙ ЭТАЖ: +1 ХОД",
			"enabled": run_state == null or run_state.gold >= cost,
			"tooltip": "Не хватает золота",
			"effects": [
				{"type": EFFECT_PAY_GOLD, "value": cost},
				{"type": EFFECT_TURNS_NEXT, "value": 1},
			],
		},
		{
			"title": "БЕЗ РИСКА",
			"description": "+%d ЗОЛОТА" % gold_small,
			"effects": [{"type": EFFECT_GOLD, "value": gold_small}],
		},
	]
	return {
		"title": "НАЛОГОВЫЙ ИНСПЕКТОР",
		"body": "На пути стоит инспектор. Он готов договориться: плати, бери золото или ищи компромисс.",
		"choices": choices,
	}


static func _color_contract(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Dictionary:
	var main_color := _main_deck_color(run_state)
	var curse_id := StringName("bane_%s" % _color_key(main_color))
	var gold_big := 14 + floor_number * 2 + rng.randi_range(0, 8)
	var gold_small := 6 + floor_number
	var upgrade_cost := 6 + floor_number * 2
	var can_upgrade := _has_upgradeable_card(run_state)
	var can_afford_upgrade := can_upgrade and (run_state == null or run_state.gold >= upgrade_cost)
	var choices: Array[Dictionary] = [
		{
			"title": "ПОДПИСАТЬ КОНТРАКТ",
			"description": "+%d ЗОЛОТА / СЛЕДУЮЩИЙ ЭТАЖ: ЗАПРЕЩЕНЫ %s" % [
				gold_big,
				_color_name(main_color),
			],
			"effects": [
				{"type": EFFECT_GOLD, "value": gold_big},
				{"type": EFFECT_CURSE, "id": String(curse_id)},
			],
		},
		{
			"title": "КУПИТЬ ПОДГОТОВКУ",
			"description": "УЛУЧШИТЬ КАРТУ НА СЛЕДУЮЩЕМ ЭТАЖЕ / -%d ЗОЛОТА" % upgrade_cost,
			"enabled": can_afford_upgrade,
			"tooltip": "Не хватает золота или карт для улучшения",
			"effects": [
				{"type": EFFECT_PAY_GOLD, "value": upgrade_cost},
				{"type": EFFECT_UPGRADE_NEXT, "value": 1},
			],
		},
		{
			"title": "УЙТИ ОТ СДЕЛКИ",
			"description": "+%d ЗОЛОТА" % gold_small,
			"effects": [{"type": EFFECT_GOLD, "value": gold_small}],
		},
	]
	return {
		"title": "ЦВЕТОВОЙ КОНТРАКТ",
		"body": "Торговец предлагает золото за временный запрет цвета или платную подготовку к следующему этажу.",
		"choices": choices,
	}


static func _lever_bargain(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Dictionary:
	var levers := 1
	var gold_big := 10 + floor_number * 2 + rng.randi_range(0, 6)
	var gold_small := 5 + floor_number
	var choices: Array[Dictionary] = [
		{
			"title": "ЗАРЯДИТЬ РЫЧАГ x%d" % levers,
			"description": "СЛЕДУЮЩИЙ ЭТАЖ: +%d БЕСПЛАТНЫЙ РЫЧАГ / -1 ХОД" % levers,
			"effects": [
				{"type": EFFECT_FREE_LEVER_NEXT, "value": levers},
				{"type": EFFECT_CURSE, "id": "curse_turn"},
			],
		},
		{
			"title": "ВЗЯТЬ ЗОЛОТО",
			"description": "+%d ЗОЛОТА / СЛЕДУЮЩИЙ ЭТАЖ: -1 ХОД" % gold_big,
			"effects": [
				{"type": EFFECT_GOLD, "value": gold_big},
				{"type": EFFECT_CURSE, "id": "curse_turn"},
			],
		},
		{
			"title": "ПРОЙТИ МИМО",
			"description": "+%d ЗОЛОТА" % gold_small,
			"effects": [{"type": EFFECT_GOLD, "value": gold_small}],
		},
	]
	return {
		"title": "МАСТЕР РЫЧАГА",
		"body": "Возле аппарата ждёт механик. Он может перегрузить гравитационный контур, но время на этаже сожмётся.",
		"choices": choices,
	}


static func _workshop_deal(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Dictionary:
	var cost := 6 + floor_number * 2
	var gold_small := 4 + floor_number
	var can_upgrade := _has_upgradeable_card(run_state)
	var choices: Array[Dictionary] = [
		{
			"title": "ПОДГОНКА ЗА ХОД",
			"description": "УЛУЧШИТЬ КАРТУ НА СЛЕДУЮЩЕМ ЭТАЖЕ / -1 ХОД",
			"enabled": can_upgrade,
			"tooltip": "Нет карт для улучшения",
			"effects": [
				{"type": EFFECT_UPGRADE_NEXT, "value": 1},
				{"type": EFFECT_CURSE, "id": "curse_turn"},
			],
		},
		{
			"title": "ЗАПЛАТИТЬ %d ЗОЛОТА" % cost,
			"description": "УЛУЧШИТЬ КАРТУ НА СЛЕДУЮЩЕМ ЭТАЖЕ",
			"enabled": can_upgrade and (run_state == null or run_state.gold >= cost),
			"tooltip": "Не хватает золота или карт для улучшения",
			"effects": [
				{"type": EFFECT_PAY_GOLD, "value": cost},
				{"type": EFFECT_UPGRADE_NEXT, "value": 1},
			],
		},
		{
			"title": "ПРОПУСТИТЬ",
			"description": "+%d ЗОЛОТА" % gold_small,
			"effects": [{"type": EFFECT_GOLD, "value": gold_small}],
		},
	]
	return {
		"title": "ПОЛЕВАЯ МАСТЕРСКАЯ",
		"body": "Мастер готов улучшить карту, если ты уступишь ему время или заплатишь золотом.",
		"choices": choices,
	}


static func _dark_bargain(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Dictionary:
	var relics := _available_relics(run_state)
	var relic_id := &""
	if not relics.is_empty():
		relic_id = relics[rng.randi_range(0, relics.size() - 1)]
	var relic := RelicEffects.get_relic(relic_id)
	var gold_small := 5 + floor_number
	var relic_cost := 16 + floor_number * 4
	var relic_name := relic.display_name.to_upper() if relic != null else "РЕЛИКВИЯ"
	var can_buy := relic != null and (run_state == null or run_state.gold >= relic_cost)
	var choices: Array[Dictionary] = [
		{
			"title": "ВЗЯТЬ РЕЛИКВИЮ",
			"description": "%s / СЛЕДУЮЩИЙ ЭТАЖ: -1 ХОД" % relic_name,
			"enabled": relic != null,
			"tooltip": "Реликвии закончились",
			"effects": [
				{"type": EFFECT_RELIC, "id": String(relic_id)},
				{"type": EFFECT_CURSE, "id": "curse_turn"},
			],
		},
		{
			"title": "КУПИТЬ РЕЛИКВИЮ",
			"description": "%s / -%d ЗОЛОТА" % [relic_name, relic_cost],
			"enabled": can_buy,
			"tooltip": "Не хватает золота или реликвии закончились",
			"effects": [
				{"type": EFFECT_PAY_GOLD, "value": relic_cost},
				{"type": EFFECT_RELIC, "id": String(relic_id)},
			],
		},
		{
			"title": "ОТКАЗАТЬСЯ",
			"description": "+%d ЗОЛОТА" % gold_small,
			"effects": [{"type": EFFECT_GOLD, "value": gold_small}],
		},
	]
	return {
		"title": "ТЁМНАЯ СДЕЛКА",
		"body": "В тени автомата блестит реликвия. Её можно забрать за время следующего этажа или выкупить.",
		"choices": choices,
	}


static func _smuggler(
	rng: RandomNumberGenerator,
	floor_number: int,
	run_state: RunState
) -> Dictionary:
	var card_id := _pick_smuggler_card(rng, run_state)
	var card := CardCatalog.get_card(card_id)
	var card_name := card.display_name.to_upper() if card != null else "СЛУЧАЙНАЯ КАРТА"
	var gold_small := 5 + floor_number
	var card_cost := 10 + floor_number * 2
	if run_state != null and run_state.is_deck_full():
		return {
			"title": "КОНТРАБАНДИСТ",
			"body": "Для новых карт места нет. Контрабандист предлагает припасы для твоей колоды.",
			"choices": [
				{"title": "ЗАБРАТЬ ПРИПАСЫ", "description": "+%d золота" % gold_small, "effects": [{"type": EFFECT_GOLD, "value": gold_small}]},
				{"title": "ПОДГОТОВИТЬ СЛЕДУЮЩИЙ ЭТАЖ", "description": "+1 ход на следующем этаже", "effects": [{"type": EFFECT_TURNS_NEXT, "value": 1}]},
			],
		}
	var can_take := card != null and (run_state == null or not run_state.is_deck_full())
	var can_buy := can_take and (run_state == null or run_state.gold >= card_cost)
	var choices: Array[Dictionary] = [
		{
			"title": "ВЗЯТЬ КАРТУ: %s" % card_name,
			"description": "СЛЕДУЮЩИЙ ЭТАЖ: -1 ХОД",
			"enabled": can_take,
			"tooltip": "Колода заполнена",
			"effects": [
				{"type": EFFECT_CARD, "id": String(card_id)},
				{"type": EFFECT_CURSE, "id": "curse_turn"},
			],
		},
		{
			"title": "КУПИТЬ КАРТУ: %s" % card_name,
			"description": "-%d ЗОЛОТА" % card_cost,
			"enabled": can_buy,
			"tooltip": "Не хватает золота или колода заполнена",
			"effects": [
				{"type": EFFECT_PAY_GOLD, "value": card_cost},
				{"type": EFFECT_CARD, "id": String(card_id)},
			],
		},
		{
			"title": "ОТКАЗАТЬСЯ",
			"description": "+%d ЗОЛОТА" % gold_small,
			"effects": [{"type": EFFECT_GOLD, "value": gold_small}],
		},
	]
	return {
		"title": "КОНТРАБАНДИСТ",
		"body": "В углу стоит контрабандист с картой в рукаве. Он отдаст её за время следующего этажа или за золото.",
		"choices": choices,
	}


static func _pick_smuggler_card(rng: RandomNumberGenerator, run_state: RunState) -> StringName:
	var main_color := _main_deck_color(run_state)
	var main_color_cards: Array[StringName] = []
	var other_cards: Array[StringName] = []
	for card in CardCatalog.all_cards():
		if run_state != null and run_state.deck.has(card.id):
			continue
		if card.color == main_color and card.tier >= CardResource.TierValue.ENHANCED:
			main_color_cards.append(card.id)
		elif card.color == main_color:
			other_cards.append(card.id)
	if not main_color_cards.is_empty():
		return main_color_cards[rng.randi_range(0, main_color_cards.size() - 1)]
	if not other_cards.is_empty():
		return other_cards[rng.randi_range(0, other_cards.size() - 1)]
	var all_ids := CardCatalog.get_card_ids()
	if all_ids.is_empty():
		return &""
	return all_ids[rng.randi_range(0, all_ids.size() - 1)]


static func _available_relics(run_state: RunState) -> Array[StringName]:
	var result: Array[StringName] = []
	for relic in RelicEffects.all_relics():
		if run_state != null and run_state.relic_ids.has(relic.id):
			continue
		result.append(relic.id)
	return result


static func _has_upgradeable_card(run_state: RunState) -> bool:
	if run_state == null:
		return false
	for card_id in run_state.deck:
		if RewardTable.upgraded_card_id(card_id) != &"":
			return true
	return false


static func _main_deck_color(run_state: RunState) -> int:
	var counts: Dictionary = {}
	if run_state != null:
		for card_id in run_state.deck:
			var card := CardCatalog.get_card(card_id)
			if card == null or card.color < 0:
				continue
			counts[card.color] = int(counts.get(card.color, 0)) + 1
	var best_color := GridManager.PieceType.RED
	var best_count := 0
	for color in GridManager.PIECE_TYPES:
		var count := int(counts.get(color, 0))
		if count > best_count:
			best_count = count
			best_color = color
	return best_color


static func _color_key(color: int) -> String:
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


static func _color_name(color: int) -> String:
	match color:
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
	return "КРАСНЫЕ"
