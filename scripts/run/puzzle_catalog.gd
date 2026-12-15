class_name PuzzleCatalog
extends RefCounted

const PUZZLE_SIZE := Vector2i(6, 6)
const PUZZLES: Array[Dictionary] = [
	{
		"id": &"first_steps",
		"title": "ПЕРВЫЙ ШАГ",
		"description": "Разомнись на маленьком поле: набери цель за 4 хода.",
		"target_score": 220,
		"turn_limit": 4,
		"deck": [&"red_orb", &"blue_ice", &"green_growth"],
		"special_cells": [
			{"x": 1, "y": 2, "kind": "gold"},
			{"x": 4, "y": 3, "kind": "gold"},
		],
	},
	{
		"id": &"golden_vein",
		"title": "ЗОЛОТАЯ ЖИЛА",
		"description": "Золотые клетки дают золото, но очки всё равно нужно набрать за 5 ходов.",
		"target_score": 480,
		"turn_limit": 5,
		"deck": [&"gold_fever", &"yellow_spark", &"golden_touch"],
		"special_cells": [
			{"x": 0, "y": 1, "kind": "gold"},
			{"x": 2, "y": 2, "kind": "gold"},
			{"x": 5, "y": 4, "kind": "gold"},
		],
	},
	{
		"id": &"bomb_timer",
		"title": "БОМБА С ТАЙМЕРОМ",
		"description": "Взрывай бомбы 3x3 и успей добрать цель за 4 хода.",
		"target_score": 520,
		"turn_limit": 4,
		"deck": [&"bomb_shell", &"orange_ram", &"rainbow_cell"],
		"special_cells": [
			{"x": 2, "y": 2, "kind": "bomb"},
			{"x": 3, "y": 4, "kind": "bomb"},
			{"x": 1, "y": 4, "kind": "gold"},
		],
	},
	{
		"id": &"glass_edge",
		"title": "СТЕКЛЯННЫЙ ПРЕДЕЛ",
		"description": "Стеклянные клетки удваивают очки, но ломаются после матча. Цель за 5 ходов.",
		"target_score": 720,
		"turn_limit": 5,
		"deck": [&"glass_edge", &"rainbow_weave", &"blue_storm"],
		"special_cells": [
			{"x": 0, "y": 0, "kind": "glass"},
			{"x": 3, "y": 1, "kind": "glass"},
			{"x": 4, "y": 4, "kind": "rainbow"},
		],
	},
	{
		"id": &"gambler_trial",
		"title": "ИСПЫТАНИЕ ШУЛЕРА",
		"description": "Рискованный джекпот против четырёх ходов: набери 900 очков.",
		"target_score": 900,
		"turn_limit": 4,
		"deck": [&"cursed_jackpot", &"red_orb", &"glass_cannon"],
		"special_cells": [
			{"x": 2, "y": 1, "kind": "glass"},
			{"x": 4, "y": 2, "kind": "rainbow"},
			{"x": 3, "y": 3, "kind": "bomb"},
			{"x": 1, "y": 4, "kind": "gold"},
		],
	},
]


static func all_puzzles() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for puzzle in PUZZLES:
		result.append(puzzle.duplicate(true))
	return result


static func puzzle_by_id(puzzle_id: StringName) -> Dictionary:
	for puzzle in PUZZLES:
		if puzzle.get("id", &"") == puzzle_id:
			return puzzle.duplicate(true)
	return {}


static func _build_layout(seed_value: int) -> Array[PackedInt32Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "puzzle_layout"])
	for attempt in 1024:
		var rows: Array[PackedInt32Array] = []
		for y in PUZZLE_SIZE.y:
			var row := PackedInt32Array()
			for x in PUZZLE_SIZE.x:
				row.append(GridManager.PIECE_TYPES[
					rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)
				])
			rows.append(row)
		var probe := GridManager.new(PUZZLE_SIZE)
		probe.from_rows(rows)
		if MatchThreeLogic.find_matches(probe).is_empty() \
				and PuzzleStateValidator.has_valid_move(probe) \
				and not PuzzleStateValidator.is_soft_locked(probe):
			return rows
	return []


static func build_floor(puzzle: Dictionary) -> FloorData:
	var floor_data := FloorData.new()
	var puzzle_id: StringName = puzzle.get("id", &"")
	floor_data.seed_value = absi(hash([String(puzzle_id), "puzzle"]))
	floor_data.floor_number = 1
	floor_data.floor_type = FloorData.FloorType.NORMAL
	floor_data.board_size = PUZZLE_SIZE
	floor_data.target_score = int(puzzle.get("target_score", 200))
	floor_data.turn_limit = int(puzzle.get("turn_limit", 4))
	floor_data.boss_name = str(puzzle.get("title", "ГОЛОВОЛОМКА"))
	floor_data.layout = _build_layout(floor_data.seed_value)
	var specials_value: Variant = puzzle.get("special_cells", [])
	if specials_value is Array:
		var raw_specials: Array = specials_value
		for entry_value in raw_specials:
			if entry_value is Dictionary:
				var entry: Dictionary = entry_value
				floor_data.special_cells.append(entry.duplicate(true))
	return floor_data
