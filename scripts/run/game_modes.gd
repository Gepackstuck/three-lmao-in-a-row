class_name GameModes
extends RefCounted

const DAILY_MODIFIERS: Array[Dictionary] = [
	{
		"id": &"gold_rush",
		"title": "ЗОЛОТАЯ ЛИХОРАДКА",
		"description": "Старт с +50 золота.",
		"effect": &"start_gold",
		"value": 50,
	},
	{
		"id": &"charged",
		"title": "ЗАРЯЖЕННЫЙ ДЕНЬ",
		"description": "+1 к максимуму зарядов рычага.",
		"effect": &"gravity_charges",
		"value": 1,
	},
	{
		"id": &"swift",
		"title": "БЫСТРЫЙ ДЕНЬ",
		"description": "+1 ход на каждом этаже.",
		"effect": &"flat_turns",
		"value": 1,
	},
	{
		"id": &"haggler_day",
		"title": "ДЕНЬ СКИДОК",
		"description": "+1 бесплатный реролл магазина на каждом этаже.",
		"effect": &"free_rerolls",
		"value": 1,
	},
	{
		"id": &"collector_day",
		"title": "ДЕНЬ ТРОФЕЕВ",
		"description": "Старт с 1 дополнительной случайной картой.",
		"effect": &"random_card",
		"value": 1,
	},
]

const WEEKLY_RULES: Array[Dictionary] = [
	{
		"title": "НЕДЕЛЯ СКОРОСТИ",
		"description": "Цель +20%, но на каждом этаже на 1 ход меньше. +40 золота на старте.",
		"target_percent": 20,
		"turn_modifier": -1,
		"bonus_gold": 40,
	},
	{
		"title": "НЕДЕЛЯ БОГАТСТВА",
		"description": "Цель +25%, старт с +80 золота.",
		"target_percent": 25,
		"bonus_gold": 80,
	},
	{
		"title": "НЕДЕЛЯ РЫЧАГА",
		"description": "Цель +20%, каждый 2-й этаж начинается с бесплатного рычага.",
		"target_percent": 20,
		"free_lever_interval": 2,
	},
	{
		"title": "НЕДЕЛЯ КОМБО",
		"description": "Цель +18%, комбо-бонусы за ход удваиваются.",
		"target_percent": 18,
		"combo_multiplier": 2,
	},
]


static func daily_modifier_for_date(date_key: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([date_key, "daily_modifier"])
	var chosen: Dictionary = DAILY_MODIFIERS[rng.randi_range(0, DAILY_MODIFIERS.size() - 1)]
	return chosen.duplicate(true)


static func daily_modifier_by_id(modifier_id: StringName) -> Dictionary:
	for modifier in DAILY_MODIFIERS:
		if modifier.get("id", &"") == modifier_id:
			return modifier.duplicate(true)
	return {}


static func weekly_key_for_date(date_key: String) -> String:
	var parts := date_key.split("-", false)
	if parts.size() < 3:
		return "W0000"
	if not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return "W0000"
	var date_dict := {
		"year": int(parts[0]),
		"month": int(parts[1]),
		"day": int(parts[2]),
		"hour": 0,
		"minute": 0,
		"second": 0,
	}
	var unix_time := Time.get_unix_time_from_datetime_dict(date_dict)
	var week_index := int(floor(float(unix_time) / 604800.0))
	return "W%d" % week_index


static func current_weekly_key() -> String:
	var date_dict := Time.get_date_dict_from_system()
	return weekly_key_for_date("%04d-%02d-%02d" % [
		int(date_dict.get("year", 2026)),
		int(date_dict.get("month", 1)),
		int(date_dict.get("day", 1)),
	])


static func weekly_challenge(week_key: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([week_key, "weekly_challenge"])
	var rule: Dictionary = WEEKLY_RULES[rng.randi_range(0, WEEKLY_RULES.size() - 1)]
	var challenge := rule.duplicate(true)
	challenge["key"] = week_key
	challenge["seed"] = absi(hash([week_key, "weekly_seed"]))
	challenge["deck_id"] = &"base"
	return challenge
