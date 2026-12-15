class_name BossCatalog
extends RefCounted

const MECHANIC_BAN_COLOR := &"ban_color"
const MECHANIC_FREEZE_ROW := &"freeze_row"
const MECHANIC_GRAVITY_SHIFT := &"gravity_shift"
const MECHANIC_FREEZE_CELLS := &"freeze_cells"
const MECHANIC_TURN_TAX := &"turn_tax"
const MECHANIC_MIN_GROUP_FOUR := &"min_group_four"
const MECHANIC_BLOCK_LEVER := &"block_lever"
const MECHANIC_CHARGE_DRAIN := &"charge_drain"


static func all_bosses() -> Array[Dictionary]:
	return [
		{
			"id": &"color_buyer",
			"name": "СКУПЩИК ЦВЕТА",
			"mechanic": MECHANIC_BAN_COLOR,
			"description": "Запрещает цвет: матчи этого цвета приносят 50% очков.",
			"param": 0,
		},
		{
			"id": &"ice_director",
			"name": "ЛЕДЯНОЙ ДИРЕКТОР",
			"mechanic": MECHANIC_FREEZE_ROW,
			"description": "Замораживает ряд клеток на старте: лёд разбивается матчем.",
			"param": 0,
		},
		{
			"id": &"carnival_king",
			"name": "КОРОЛЬ БАЛАГАНА",
			"mechanic": MECHANIC_GRAVITY_SHIFT,
			"description": "Каждый 2-й ход меняет гравитацию стола на 90°.",
			"param": 2,
		},
		{
			"id": &"snow_queen",
			"name": "СНЕЖНАЯ КОРОЛЕВА",
			"mechanic": MECHANIC_FREEZE_CELLS,
			"description": "На старте замораживает 6 случайных клеток.",
			"param": 6,
		},
		{
			"id": &"clockmaker",
			"name": "ЧАСОВЩИК",
			"mechanic": MECHANIC_TURN_TAX,
			"description": "На бой с боссом даётся на 1 ход меньше.",
			"param": 1,
		},
		{
			"id": &"stone_judge",
			"name": "КАМЕННЫЙ СУДЬЯ",
			"mechanic": MECHANIC_MIN_GROUP_FOUR,
			"description": "Группы из 3 фишек дают только 50% очков.",
			"param": 0,
		},
		{
			"id": &"iron_warden",
			"name": "ЖЕЛЕЗНЫЙ СТОРОЖ",
			"mechanic": MECHANIC_BLOCK_LEVER,
			"description": "Рычаг на этом этаже заблокирован.",
			"param": 0,
		},
		{
			"id": &"ash_mage",
			"name": "ПЕПЕЛЬНЫЙ МАГ",
			"mechanic": MECHANIC_CHARGE_DRAIN,
			"description": "В конце каждого хода сжигает 1 заряд рычага.",
			"param": 1,
		},
	]


static func pick_for_floor(
	seed_value: int,
	floor_number: int,
	run_state: RunState = null
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, floor_number, "boss_archetype"])
	var bosses := all_bosses()
	var boss: Dictionary = bosses[rng.randi_range(0, bosses.size() - 1)].duplicate(true)
	var mechanic: StringName = boss.get("mechanic", &"")
	var half_board := mini(
		GridManager.DEFAULT_SIZE.y - 2,
		maxi(int(GridManager.DEFAULT_SIZE.y / 2) - 1, 0)
	)
	var boss_rng := RandomNumberGenerator.new()
	boss_rng.seed = hash([seed_value, floor_number, "boss_param"])
	match mechanic:
		MECHANIC_BAN_COLOR:
			var colors: Array[int] = []
			var color_counts: Dictionary = {}
			if run_state != null:
				for card_id in run_state.deck:
					var card := CardCatalog.get_card(card_id)
					if card != null and card.color >= 0:
						if not colors.has(card.color):
							colors.append(card.color)
						color_counts[card.color] = int(color_counts.get(card.color, 0)) + 1
			if colors.is_empty():
				for piece_type in GridManager.PIECE_TYPES:
					colors.append(piece_type)
			var ban_candidates: Array[int] = []
			if colors.size() > 1:
				var dominant := colors[0]
				for color in colors:
					if int(color_counts.get(color, 0)) > int(color_counts.get(dominant, 0)):
						dominant = color
				for color in colors:
					if color != dominant:
						ban_candidates.append(color)
			if ban_candidates.is_empty():
				for piece_type in GridManager.PIECE_TYPES:
					if not colors.has(piece_type):
						ban_candidates.append(piece_type)
			if ban_candidates.is_empty():
				ban_candidates = colors
			boss["color"] = ban_candidates[boss_rng.randi_range(0, ban_candidates.size() - 1)]
		MECHANIC_FREEZE_ROW:
			boss["param"] = boss_rng.randi_range(1, maxi(half_board, 1))
		_:
			pass
	return boss
