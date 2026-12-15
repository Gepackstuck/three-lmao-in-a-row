class_name PuzzleStateValidator
extends RefCounted

enum State { IN_PROGRESS, WON, LOST, SOFT_LOCKED }

const SWAP_OFFSETS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]


static func is_goal_reached(score: int, target_score: int) -> bool:
	return score >= target_score


static func is_out_of_moves(moves_left: int) -> bool:
	return moves_left <= 0


static func has_valid_move(grid: GridManager) -> bool:
	var probe := grid.copy()
	for y in grid.height:
		for x in grid.width:
			var position := Vector2i(x, y)
			var piece_type := grid.get_piece(position)
			if piece_type == GridManager.EMPTY or grid.is_immovable(position):
				continue
			for offset in SWAP_OFFSETS:
				var neighbor := position + offset
				if not grid.is_valid_position(neighbor):
					continue
				if grid.get_piece(neighbor) == GridManager.EMPTY:
					continue
				if grid.get_piece(neighbor) == piece_type or grid.is_immovable(neighbor):
					continue
				probe.swap(position, neighbor)
				var creates_match := not MatchThreeLogic.find_matches(probe).is_empty()
				probe.swap(position, neighbor)
				if creates_match:
					return true
	return false


static func is_soft_locked(grid: GridManager) -> bool:
	return not has_valid_move(grid)


static func find_repair_change(grid: GridManager) -> Dictionary:
	if grid == null or not is_soft_locked(grid):
		return {}
	var probe := grid.copy()
	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			if grid.is_empty(cell) or grid.is_immovable(cell) or grid.is_frozen(cell):
				continue
			var original := grid.get_piece(cell)
			for piece_type in GridManager.PIECE_TYPES:
				if piece_type == original:
					continue
				probe.set_piece(cell, piece_type)
				var repaired := MatchThreeLogic.find_matches(probe).is_empty() \
					and has_valid_move(probe)
				probe.set_piece(cell, original)
				if repaired:
					return {"cell": cell, "piece_type": piece_type}
	return {}


static func get_state(score: int, target_score: int, moves_left: int, grid: GridManager) -> State:
	if is_goal_reached(score, target_score):
		return State.WON
	if is_out_of_moves(moves_left):
		return State.LOST
	if is_soft_locked(grid):
		return State.SOFT_LOCKED
	return State.IN_PROGRESS
