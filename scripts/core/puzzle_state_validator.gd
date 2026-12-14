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


static func get_state(score: int, target_score: int, moves_left: int, grid: GridManager) -> State:
	if is_goal_reached(score, target_score):
		return State.WON
	if is_out_of_moves(moves_left):
		return State.LOST
	if is_soft_locked(grid):
		return State.SOFT_LOCKED
	return State.IN_PROGRESS
