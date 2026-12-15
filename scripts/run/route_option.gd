class_name RouteOption
extends RefCounted

enum Kind { NORMAL, ELITE, BOSS, SKIP }

const TAG_GOLD := &"tag_gold"
const TAG_TURN := &"tag_turn"
const TAG_UPGRADE := &"tag_upgrade"
const TAG_CASCADE := &"tag_cascade"

var kind: Kind = Kind.NORMAL
var target_floor: int = 1
var title: String = ""
var description: String = ""
var tag_id: StringName = &""
var tag_title: String = ""
var tag_description: String = ""
var value: int = 0
var preview_target: int = 0
var skipped_floor: int = 0
var skipped_gold_loss: int = 0
var target_growth_percent: int = 0
var elite_gold_bonus: int = 0


static func generate_options(
	seed_value: int,
	next_floor: int,
	max_floors: int = 12,
	target_multiplier: float = 1.0
) -> Array[RouteOption]:
	var options: Array[RouteOption] = []
	if next_floor <= 0 or next_floor > max_floors:
		return options
	var normal_target := _target_for(next_floor, 1.0, target_multiplier)
	if _is_boss_floor(next_floor):
		var boss := RouteOption.new()
		boss.kind = Kind.BOSS
		boss.target_floor = next_floor
		boss.skipped_floor = next_floor
		boss.title = "БОСС АКТА %d" % _act_for_floor(next_floor)
		boss.description = "Цель x1.2. Пропустить босса нельзя."
		boss.preview_target = _target_for(next_floor, FloorGenerator.BOSS_TARGET_MULTIPLIER, target_multiplier)
		boss.target_growth_percent = _growth_percent(boss.preview_target, normal_target)
		options.append(boss)
		return options
	var normal := RouteOption.new()
	normal.kind = Kind.NORMAL
	normal.target_floor = next_floor
	normal.skipped_floor = next_floor
	normal.title = "ЭТАЖ %d" % next_floor
	normal.description = "Обычный этаж: стандартная цель и награда."
	normal.preview_target = normal_target
	normal.target_growth_percent = 0
	options.append(normal)
	if next_floor >= 3:
		var elite := RouteOption.new()
		elite.kind = Kind.ELITE
		elite.target_floor = next_floor
		elite.skipped_floor = next_floor
		elite.elite_gold_bonus = FloorGenerator.elite_clear_gold_bonus(next_floor)
		elite.title = "МИНИ-БОСС"
		elite.description = "Мини-босс: цель выше на 12%%, на этаж добавится случайное проклятие. В награде гарантирована реликвия, а за прохождение ты получишь +%d золота." % elite.elite_gold_bonus
		elite.preview_target = _target_for(next_floor, FloorGenerator.ELITE_TARGET_MULTIPLIER, target_multiplier)
		elite.target_growth_percent = _growth_percent(elite.preview_target, normal_target)
		options.append(elite)
	if next_floor + 1 <= max_floors:
		var skip := RouteOption.new()
		skip.kind = Kind.SKIP
		skip.skipped_floor = next_floor
		skip.target_floor = next_floor + 1
		skip.skipped_gold_loss = FloorGenerator.BASE_CLEAR_GOLD + next_floor * FloorGenerator.CLEAR_GOLD_PER_FLOOR
		skip.title = "ПРОПУСТИТЬ ЭТАЖ %d" % next_floor
		skip.description = "Ты не играешь этаж %d, не получаешь золото, награду, магазин, очки и мету за этаж. Сразу переходишь на этаж %d." % [next_floor, skip.target_floor]
		var skip_multiplier := 1.0
		if _is_boss_floor(skip.target_floor):
			skip_multiplier = FloorGenerator.BOSS_TARGET_MULTIPLIER
		skip.preview_target = _target_for(skip.target_floor, skip_multiplier, target_multiplier)
		skip.target_growth_percent = _growth_percent(skip.preview_target, normal_target)
		_assign_tag(skip, seed_value, next_floor)
		options.append(skip)
	return options


static func _growth_percent(target: int, baseline: int) -> int:
	if baseline <= 0:
		return 0
	return roundi((float(target) / float(baseline) - 1.0) * 100.0)


static func _target_for(floor_number: int, multiplier: float, stake_multiplier: float = 1.0) -> int:
	return int(round(
		FloorGenerator.base_target_for_floor(floor_number) * multiplier * stake_multiplier / 10.0
	)) * 10


static func _is_boss_floor(floor_number: int) -> bool:
	return floor_number % FloorGenerator.BOSS_FLOOR_INTERVAL == 0 \
		or floor_number == FloorGenerator.FINAL_FLOOR


static func _act_for_floor(floor_number: int) -> int:
	return (floor_number - 1) / 4 + 1


static func _assign_tag(option: RouteOption, seed_value: int, floor_number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, floor_number, "route_tag"])
	match rng.randi_range(0, 3):
		0:
			var gold_value := 30 + 5 * floor_number
			option.tag_id = TAG_GOLD
			option.tag_title = "+%d ЗОЛОТА" % gold_value
			option.tag_description = "Сразу +%d золота в казну." % gold_value
			option.value = gold_value
		1:
			var turn_value := 2 + floor_number / 8
			option.tag_id = TAG_TURN
			option.tag_title = "+%d ХОДА" % turn_value
			option.tag_description = "Следующий этаж начнётся с +%d ходами." % turn_value
			option.value = turn_value
		2:
			var upgrade_count := 1 + floor_number / 6
			option.tag_id = TAG_UPGRADE
			if upgrade_count == 1:
				option.tag_title = "УЛУЧШЕНИЕ КАРТЫ"
				option.tag_description = "На следующем этаже выбери карту из колоды для бесплатного улучшения."
			else:
				option.tag_title = "УЛУЧШЕНИЕ %d КАРТ" % upgrade_count
				option.tag_description = "На следующем этаже выбери %d карты из колоды для бесплатного улучшения." % upgrade_count
			option.value = upgrade_count
		_:
			var free_levers := 1 + floor_number / 4
			option.tag_id = TAG_CASCADE
			option.tag_title = "БЕСПЛАТНЫЙ РЫЧАГ x%d" % free_levers
			option.tag_description = "Следующий этаж: +%d бесплатных поворотов рычага. Они не тратят заряды и не упираются в лимит." % free_levers
			option.value = free_levers
