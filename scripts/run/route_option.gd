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
var skip_penalty_text: String = ""
var target_growth_percent: int = 0
var elite_gold_bonus: int = 0
var boss_id: StringName = &""
var boss_name: String = ""
var boss_mechanic: StringName = &""
var boss_description: String = ""
var boss_color: int = -1
var boss_param: int = 0


static func generate_options(
	seed_value: int,
	next_floor: int,
	max_floors: int = 12,
	target_multiplier: float = 1.0,
	run_state: RunState = null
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
		var picked := BossCatalog.pick_for_floor(seed_value, next_floor, run_state)
		boss.boss_id = picked.get("id", &"")
		boss.boss_name = str(picked.get("name", ""))
		boss.boss_mechanic = picked.get("mechanic", &"")
		boss.boss_color = int(picked.get("color", -1))
		boss.boss_param = int(picked.get("param", 0))
		boss.boss_description = _boss_threat_text(picked)
		boss.description = "Цель x%.2f. Пропустить босса нельзя. Угроза: %s" % [
			FloorGenerator.BOSS_TARGET_MULTIPLIER,
			boss.boss_description,
		]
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
		elite.preview_target = _target_for(next_floor, FloorGenerator.ELITE_TARGET_MULTIPLIER, target_multiplier)
		elite.target_growth_percent = _growth_percent(elite.preview_target, normal_target)
		elite.description = "Мини-босс: цель выше на %d%%, на этаж добавится случайное проклятие и второе правило. За прохождение ты получишь +%d золота и гарантированную реликвию." % [elite.target_growth_percent, elite.elite_gold_bonus]
		options.append(elite)
	if next_floor + 1 <= max_floors and not _is_boss_floor(next_floor + 1):
		var skip := RouteOption.new()
		skip.kind = Kind.SKIP
		skip.skipped_floor = next_floor
		skip.target_floor = next_floor + 1
		skip.skipped_gold_loss = FloorGenerator.BASE_CLEAR_GOLD + next_floor * FloorGenerator.CLEAR_GOLD_PER_FLOOR
		skip.title = "ПРОПУСТИТЬ ЭТАЖ %d" % next_floor
		skip.description = "Ты не играешь этаж %d и не получаешь золото, дилемму, очки и мету за этаж. Спешка: следующий этаж -1 ход. Сразу переходишь на этаж %d." % [next_floor, skip.target_floor]
		skip.skip_penalty_text = "СЛЕДУЮЩИЙ ЭТАЖ: -1 ХОД"
		var skip_multiplier := 1.0
		skip.preview_target = _target_for(skip.target_floor, skip_multiplier, target_multiplier)
		skip.target_growth_percent = _growth_percent(skip.preview_target, normal_target)
		_assign_tag(skip, seed_value, next_floor)
		if skip.tag_id == TAG_TURN:
			skip.description = "Ты не играешь этаж %d и не получаешь золото, дилемму, очки и мету за этаж. Сразу переходишь на этаж %d." % [next_floor, skip.target_floor]
			skip.skip_penalty_text = ""
		options.append(skip)
	return options


static func _boss_threat_text(boss: Dictionary) -> String:
	var text := str(boss.get("description", ""))
	var mechanic: StringName = boss.get("mechanic", &"")
	if mechanic == BossCatalog.MECHANIC_BAN_COLOR:
		var color := int(boss.get("color", -1))
		if color >= 0:
			text += " Цвет: %s." % _color_name(color)
	elif mechanic == BossCatalog.MECHANIC_FREEZE_ROW:
		text += " Ряд: %d." % int(boss.get("param", 0))
	elif mechanic == BossCatalog.MECHANIC_FREEZE_CELLS:
		text += " Клеток: %d." % int(boss.get("param", 0))
	elif mechanic == BossCatalog.MECHANIC_TURN_TAX:
		text += " Штраф: -%d ход." % int(boss.get("param", 1))
	elif mechanic == BossCatalog.MECHANIC_GRAVITY_SHIFT:
		text += " Период: каждый %d-й ход." % int(boss.get("param", 2))
	elif mechanic == BossCatalog.MECHANIC_CHARGE_DRAIN:
		text += " Сжигает %d заряд за ход." % int(boss.get("param", 1))
	return text


static func _color_name(piece_type: int) -> String:
	match piece_type:
		GridManager.PieceType.RED:
			return "КРАСНЫЙ"
		GridManager.PieceType.BLUE:
			return "СИНИЙ"
		GridManager.PieceType.GREEN:
			return "ЗЕЛЁНЫЙ"
		GridManager.PieceType.YELLOW:
			return "ЖЁЛТЫЙ"
		GridManager.PieceType.PURPLE:
			return "ФИОЛЕТОВЫЙ"
		GridManager.PieceType.ORANGE:
			return "ОРАНЖЕВЫЙ"
	return "ЛЮБОЙ"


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
			var gold_value := 20 + 3 * floor_number
			option.tag_id = TAG_GOLD
			option.tag_title = "+%d ЗОЛОТА" % gold_value
			option.tag_description = "Сразу +%d золота в казну." % gold_value
			option.value = gold_value
		1:
			option.tag_id = TAG_TURN
			option.tag_title = "+1 ХОД"
			option.tag_description = "Спешка не действует: следующий этаж начнётся с +1 ходом."
			option.value = 1
		2:
			option.tag_id = TAG_UPGRADE
			option.tag_title = "УЛУЧШЕНИЕ КАРТЫ"
			option.tag_description = "На следующем этаже выбери карту из колоды для бесплатного улучшения."
			option.value = 1
		_:
			option.tag_id = TAG_CASCADE
			option.tag_title = "БЕСПЛАТНЫЙ РЫЧАГ"
			option.tag_description = "Следующий этаж: +1 бесплатный поворот рычага без затрат зарядов."
			option.value = 1
