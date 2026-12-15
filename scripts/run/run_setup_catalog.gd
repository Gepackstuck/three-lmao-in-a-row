class_name RunSetupCatalog
extends RefCounted

const DEFAULT_STAKE_RULE := {
	"target_step": 0.08,
	"turn_penalty_from": 3,
	"second_turn_penalty_from": 7,
	"charge_penalty_from": 6,
	"charge_penalty_step": 1,
	"gold_penalty_from": 99,
	"gold_penalty_step": 0,
}


static func all_decks() -> Array[Dictionary]:
	return [
		{
			"id": &"base",
			"title": "БАЗОВАЯ",
			"description": "По одной карте стартовых цветов: множитель, иней и рост.",
			"cards": [&"red_orb", &"blue_ice", &"green_growth"],
			"accent": Color(0.58, 0.86, 1.0, 1.0),
			"passive_title": "ГИБКОСТЬ",
			"passive_description": "Первый реролл магазина на каждом этаже бесплатный.",
			"bonuses": {"free_rerolls": 1},
			"stake_rule": {},
		},
		{
			"id": &"red",
			"title": "КРАСНЫЙ АЗАРТ",
			"description": "Два красных шара и синий лёд: быстрее растёт множитель, меньше контроля.",
			"cards": [&"red_orb", &"red_orb", &"blue_ice"],
			"accent": Color(1.0, 0.35, 0.42, 1.0),
			"passive_title": "АЗАРТ",
			"passive_description": "+1 к максимуму зарядов рычага.",
			"bonuses": {"gravity_charges": 1},
			"stake_rule": {
				"target_step": 0.09,
				"turn_penalty_from": 4,
				"second_turn_penalty_from": 7,
				"charge_penalty_from": 5,
			},
		},
		{
			"id": &"ice",
			"title": "ЛЕДЯНОЙ КОНТРОЛЬ",
			"description": "Два синих льда и зелёный рост: иней на клетках, сила и новые фишки.",
			"cards": [&"blue_ice", &"blue_ice", &"green_growth"],
			"accent": Color(0.36, 0.78, 1.0, 1.0),
			"passive_title": "ХОЛОДНЫЙ РАСЧЁТ",
			"passive_description": "Иней приносит +30 очков вместо +20.",
			"bonuses": {"ice_break_bonus": 10},
			"stake_rule": {
				"target_step": 0.07,
				"turn_penalty_from": 2,
				"second_turn_penalty_from": 6,
				"charge_penalty_from": 7,
			},
		},
		{
			"id": &"growth",
			"title": "ЗЕЛЁНЫЙ РОСТ",
			"description": "Два зелёных роста и красный шар: больше новых фишек и шансов на каскады.",
			"cards": [&"green_growth", &"green_growth", &"red_orb"],
			"accent": Color(0.35, 0.9, 0.45, 1.0),
			"passive_title": "РАЗРАСТАНИЕ",
			"passive_description": "Каждый каскад со 2-го шага даёт +15 очков.",
			"bonuses": {"cascade_score": 15},
			"stake_rule": {
				"target_step": 0.08,
				"turn_penalty_from": 3,
				"second_turn_penalty_from": 7,
				"charge_penalty_from": 5,
			},
		},
		{
			"id": &"yellow",
			"title": "ЖЁЛТЫЙ ПРОРЫВ",
			"description": "Жёлтые искра и монета плюс красный шар: много силы и бонус за каждую жёлтую карту.",
			"cards": [&"yellow_spark", &"yellow_coin", &"red_orb"],
			"accent": Color(1.0, 0.82, 0.28, 1.0),
			"passive_title": "ЗОЛОТОЙ ЗАПАС",
			"passive_description": "+25 золота на старте.",
			"bonuses": {"gold": 25},
			"stake_rule": {
				"target_step": 0.08,
				"turn_penalty_from": 4,
				"second_turn_penalty_from": 7,
				"charge_penalty_from": 6,
				"gold_penalty_from": 4,
				"gold_penalty_step": 10,
			},
		},
		{
			"id": &"purple",
			"title": "ФИОЛЕТОВЫЙ КОНТУР",
			"description": "Фиолетовые вихрь и батарея: заряд рычага и множитель за счёт контроля темпа.",
			"cards": [&"purple_vortex", &"purple_battery", &"blue_ice"],
			"accent": Color(0.7, 0.45, 1.0, 1.0),
			"passive_title": "КОНТУР",
			"passive_description": "Каждый каскад со 2-го шага даёт +1 заряд рычага.",
			"bonuses": {"cascade_charge": 1},
			"stake_rule": {
				"target_step": 0.07,
				"turn_penalty_from": 4,
				"second_turn_penalty_from": 7,
				"charge_penalty_from": 3,
			},
		},
		{
			"id": &"orange",
			"title": "ОРАНЖЕВЫЙ ШТУРМ",
			"description": "Оранжевые таран и бочка плюс зелёный рост: убирают лишние фишки и ускоряют каскады.",
			"cards": [&"orange_ram", &"orange_barrel", &"green_growth"],
			"accent": Color(1.0, 0.52, 0.2, 1.0),
			"passive_title": "ШТУРМ",
			"passive_description": "Первый этаж каждого акта начинается с +1 ходом.",
			"bonuses": {"turns": 1},
			"stake_rule": {
				"target_step": 0.09,
				"turn_penalty_from": 2,
				"second_turn_penalty_from": 6,
				"charge_penalty_from": 5,
			},
		},
		{
			"id": &"gambler",
			"title": "ШУЛЕР",
			"description": "Два красных шара и жёлтая монета: ставка на жирные комбо за счёт одного хода.",
			"cards": [&"red_orb", &"red_orb", &"yellow_coin"],
			"accent": Color(1.0, 0.3, 0.55, 1.0),
			"passive_title": "ВА-БАНК",
			"passive_description": "Комбо-бонус за ход удваивается, но на каждом этаже на 1 ход меньше.",
			"bonuses": {"combo_multiplier": 2, "turn_modifier": -1},
			"stake_rule": {
				"target_step": 0.09,
				"turn_penalty_from": 3,
				"second_turn_penalty_from": 6,
				"charge_penalty_from": 5,
			},
		},
		{
			"id": &"mechanic",
			"title": "МЕХАНИК",
			"description": "Синий лёд, фиолетовая батарея и красный шар: рычаг и контроль поля.",
			"cards": [&"blue_ice", &"purple_battery", &"red_orb"],
			"accent": Color(0.42, 0.72, 1.0, 1.0),
			"passive_title": "ПРОФИЛАКТИКА",
			"passive_description": "Каждый 2-й этаж начинается с дополнительным бесплатным рычагом.",
			"bonuses": {"free_lever_interval": 2},
			"stake_rule": {
				"target_step": 0.08,
				"turn_penalty_from": 3,
				"second_turn_penalty_from": 7,
				"charge_penalty_from": 5,
			},
		},
		{
			"id": &"collector",
			"title": "КОЛЛЕКЦИОНЕР",
			"description": "Старт с двумя случайными картами, но каждый этаж требует больше очков.",
			"cards": [&"red_orb", &"blue_ice", &"green_growth"],
			"accent": Color(0.62, 0.92, 0.62, 1.0),
			"passive_title": "ТРОФЕИ",
			"passive_description": "Старт с 2 дополнительными случайными картами, но цель этажей выше на 15%.",
			"bonuses": {"starting_random_cards": 2, "target_percent": 15},
			"stake_rule": {
				"target_step": 0.08,
				"turn_penalty_from": 3,
				"second_turn_penalty_from": 7,
				"charge_penalty_from": 6,
			},
		},
	]


static func all_stakes() -> Array[Dictionary]:
	return [
		{
			"level": 0,
			"title": "РАЗМИНКА",
			"description": "Базовые правила колоды без дополнительных штрафов.",
			"accent": Color(0.58, 0.86, 1.0, 1.0),
		},
		{
			"level": 1,
			"title": "СТАВКА I",
			"description": "Первый шаг сложности с правилами конкретной колоды.",
			"accent": Color(0.66, 0.96, 0.7, 1.0),
		},
		{
			"level": 2,
			"title": "СТАВКА II",
			"description": "Цель растёт, начинают подключаться штрафы колоды.",
			"accent": Color(1.0, 0.81, 0.46, 1.0),
		},
		{
			"level": 3,
			"title": "СТАВКА III",
			"description": "Штрафы колоды усиливаются, растёт цена ошибки.",
			"accent": Color(1.0, 0.62, 0.36, 1.0),
		},
		{
			"level": 4,
			"title": "СТАВКА IV",
			"description": "Жёсткие ограничения и повышенная цель.",
			"accent": Color(1.0, 0.52, 0.84, 1.0),
		},
		{
			"level": 5,
			"title": "СТАВКА V",
			"description": "Опасные штрафы и урезанные ресурсы.",
			"accent": Color(1.0, 0.35, 0.42, 1.0),
		},
		{
			"level": 6,
			"title": "СТАВКА VI",
			"description": "Максимальное давление целей и ресурсов.",
			"accent": Color(1.0, 0.3, 0.55, 1.0),
		},
		{
			"level": 7,
			"title": "СТАВКА VII",
			"description": "Финальная сложность колоды: все её штрафы на максимуме.",
			"accent": Color(0.95, 0.2, 0.32, 1.0),
		},
	]


static func deck_by_id(deck_id: StringName) -> Dictionary:
	for deck in all_decks():
		if deck.get("id", &"") == deck_id:
			return deck
	return all_decks()[0]


static func stake_by_level(level: int) -> Dictionary:
	var stakes := all_stakes()
	var clamped := clampi(level, 0, stakes.size() - 1)
	return stakes[clamped]


static func max_stake_level() -> int:
	return all_stakes().size() - 1


static func deck_index(deck_id: StringName) -> int:
	var decks := all_decks()
	for index in decks.size():
		if decks[index].get("id", &"") == deck_id:
			return index
	return -1


static func deck_passive_text(deck_id: StringName) -> String:
	var deck := deck_by_id(deck_id)
	return "%s: %s" % [
		str(deck.get("passive_title", "ОСОБЕННОСТЬ")),
		str(deck.get("passive_description", "")),
	]


static func stake_rule_for_deck(deck_id: StringName) -> Dictionary:
	var rule := DEFAULT_STAKE_RULE.duplicate(true)
	var deck := deck_by_id(deck_id)
	var overrides_value: Variant = deck.get("stake_rule", {})
	if overrides_value is Dictionary:
		var overrides: Dictionary = overrides_value
		for key in overrides.keys():
			rule[str(key)] = overrides[key]
	return rule


static func stake_effects_for(deck_id: StringName, level: int) -> Dictionary:
	var clamped := clampi(level, 0, max_stake_level())
	var rule := stake_rule_for_deck(deck_id)
	var step := float(rule.get("target_step", 0.08))
	var turn_penalty := 0
	if clamped >= int(rule.get("turn_penalty_from", 3)):
		turn_penalty += 1
	if clamped >= int(rule.get("second_turn_penalty_from", 7)):
		turn_penalty += 1
	var charge_penalty := 0
	if clamped >= int(rule.get("charge_penalty_from", 6)):
		charge_penalty = maxi(int(rule.get("charge_penalty_step", 1)), 1)
	var gold_penalty := 0
	var gold_from := int(rule.get("gold_penalty_from", 99))
	if clamped >= gold_from:
		gold_penalty = maxi(int(rule.get("gold_penalty_step", 10)), 0) * (clamped - gold_from + 1)
	return {
		"target_multiplier": 1.0 + step * float(clamped),
		"target_bonus_percent": int(round(step * 100.0 * float(clamped))),
		"turn_penalty": turn_penalty,
		"charge_penalty": charge_penalty,
		"gold_penalty": gold_penalty,
	}


static func stake_rule_text(deck_id: StringName, level: int) -> String:
	var clamped := clampi(level, 0, max_stake_level())
	if clamped == 0:
		return "СТАВКА A0: БАЗОВЫЕ ПРАВИЛА КОЛОДЫ."
	var effects := stake_effects_for(deck_id, clamped)
	var parts: Array[String] = []
	parts.append("ЦЕЛЬ +%d%%" % int(effects.get("target_bonus_percent", 0)))
	var turn_penalty := int(effects.get("turn_penalty", 0))
	if turn_penalty > 0:
		parts.append("-%d ХОД%s" % [turn_penalty, "А" if turn_penalty > 1 else ""])
	var charge_penalty := int(effects.get("charge_penalty", 0))
	if charge_penalty > 0:
		parts.append("-%d ЗАРЯД" % charge_penalty)
	var gold_penalty := int(effects.get("gold_penalty", 0))
	if gold_penalty > 0:
		parts.append("-%d ЗОЛОТА НА СТАРТЕ" % gold_penalty)
	return "A%d: %s" % [clamped, ", ".join(parts)]
