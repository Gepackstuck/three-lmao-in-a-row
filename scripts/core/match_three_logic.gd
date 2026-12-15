class_name MatchThreeLogic
extends RefCounted

enum Tier { BASE, ENHANCED, RARE }
enum Pattern { LINE, L_SHAPE, T_SHAPE, CROSS }

const MIN_MATCH_LENGTH := 3
const ENHANCED_MATCH_LENGTH := 4
const RARE_MATCH_LENGTH := 5
const DEFAULT_MAX_CASCADE_STEPS := 128
const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]

class Run extends RefCounted:
	var cells: Array[Vector2i] = []
	var piece_type: int
	var horizontal: bool

	func _init(p_cells: Array[Vector2i], p_piece_type: int, p_horizontal: bool) -> void:
		cells = p_cells
		piece_type = p_piece_type
		horizontal = p_horizontal

class MatchGroup extends RefCounted:
	var piece_type: int
	var cells: Array[Vector2i] = []
	var tier: Tier = Tier.BASE
	var pattern: Pattern = Pattern.LINE
	var longest_run: int = 0

class CascadeStep extends RefCounted:
	var matches: Array[MatchGroup] = []
	var cleared_cells: Array[Vector2i] = []
	var gravity_moves: Array[GravityController.Move] = []
	var spawned_cells: Array[Vector2i] = []

var rng: RandomNumberGenerator


func _init(p_rng: RandomNumberGenerator = null) -> void:
	if p_rng != null:
		rng = p_rng
	else:
		rng = RandomNumberGenerator.new()
		rng.randomize()


static func find_matches(grid: GridManager) -> Array[MatchGroup]:
	var matches: Array[MatchGroup] = []
	var visited: Dictionary = {}
	for y in grid.height:
		for x in grid.width:
			var start := Vector2i(x, y)
			if visited.has(start):
				continue
			var piece_type := grid.get_piece(start)
			if piece_type == GridManager.EMPTY:
				continue
			var cluster := _collect_cluster(grid, start, piece_type, visited)
			if cluster.size() >= MIN_MATCH_LENGTH:
				matches.append(_build_match_group(grid, cluster, piece_type))
	matches.sort_custom(func(first: MatchGroup, second: MatchGroup) -> bool:
		return _cell_order(first.cells[0], second.cells[0], grid.width)
	)
	return matches


static func has_match_at(grid: GridManager, start: Vector2i) -> bool:
	if not grid.is_valid_position(start):
		return false
	var piece_type := grid.get_piece(start)
	if piece_type == GridManager.EMPTY:
		return false
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var count := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		count += 1
		if count >= MIN_MATCH_LENGTH:
			return true
		for offset in NEIGHBOR_OFFSETS:
			var neighbor := cell + offset
			if not grid.is_valid_position(neighbor) or visited.has(neighbor):
				continue
			if grid.get_piece(neighbor) != piece_type:
				continue
			visited[neighbor] = true
			queue.append(neighbor)
	return false


static func clear_matches(grid: GridManager, matches: Array[MatchGroup]) -> Array[Vector2i]:
	var cleared: Array[Vector2i] = []
	var seen: Dictionary = {}
	for match_group in matches:
		if match_group.piece_type == GridManager.EMPTY:
			continue
		for cell in match_group.cells:
			if seen.has(cell) or not grid.is_valid_position(cell):
				continue
			if grid.get_piece(cell) != match_group.piece_type:
				continue
			seen[cell] = true
			cleared.append(cell)
	for cell in cleared:
		grid.set_piece(cell, GridManager.EMPTY)
	return cleared


static func apply_gravity(grid: GridManager, gravity: Vector2i) -> Array[GravityController.Move]:
	return GravityController.compact_grid(grid, gravity)


func refill(grid: GridManager) -> Array[Vector2i]:
	var spawned: Array[Vector2i] = []
	for y in grid.height:
		for x in grid.width:
			var position := Vector2i(x, y)
			if grid.get_piece(position) != GridManager.EMPTY:
				continue
			var allowed: Array[int] = []
			for piece_type in GridManager.PIECE_TYPES:
				if _cluster_size_with(grid, position, piece_type) < MIN_MATCH_LENGTH:
					allowed.append(piece_type)
			var chosen_type: int
			if allowed.is_empty():
				chosen_type = GridManager.PIECE_TYPES[rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)]
			else:
				chosen_type = allowed[rng.randi_range(0, allowed.size() - 1)]
			grid.set_piece(position, chosen_type)
			spawned.append(position)
	return spawned


static func _cluster_size_with(grid: GridManager, start: Vector2i, piece_type: int) -> int:
	var stack: Array[Vector2i] = [start]
	var visited: Dictionary = {start: true}
	var count := 0
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		count += 1
		if count >= MIN_MATCH_LENGTH:
			return count
		for offset in NEIGHBOR_OFFSETS:
			var neighbor := cell + offset
			if visited.has(neighbor) or not grid.is_valid_position(neighbor):
				continue
			if grid.get_piece(neighbor) != piece_type:
				continue
			visited[neighbor] = true
			stack.append(neighbor)
	return count


func resolve_step(
	grid: GridManager,
	gravity: Vector2i,
	on_matches_cleared: Callable = Callable()
) -> CascadeStep:
	var matches := find_matches(grid)
	if matches.is_empty():
		return null
	var step := CascadeStep.new()
	step.matches = matches
	step.cleared_cells = clear_matches(grid, matches)
	if on_matches_cleared.is_valid():
		on_matches_cleared.call(matches)
	step.gravity_moves = apply_gravity(grid, gravity)
	step.spawned_cells = refill(grid)
	return step


func resolve_cascades(
	grid: GridManager,
	gravity: Vector2i,
	on_matches_cleared: Callable = Callable(),
	max_steps: int = DEFAULT_MAX_CASCADE_STEPS
) -> Array[CascadeStep]:
	var steps: Array[CascadeStep] = []
	for step_index in max_steps:
		var step := resolve_step(grid, gravity, on_matches_cleared)
		if step == null:
			return steps
		steps.append(step)
	push_error("Cascade resolution did not stabilize within %d steps." % max_steps)
	return steps


static func _collect_cluster(
	grid: GridManager,
	start: Vector2i,
	piece_type: int,
	visited: Dictionary
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var queue: Array[Vector2i] = [start]
	visited[start] = true
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		cells.append(cell)
		for offset in NEIGHBOR_OFFSETS:
			var neighbor := cell + offset
			if not grid.is_valid_position(neighbor) or visited.has(neighbor):
				continue
			if grid.get_piece(neighbor) != piece_type:
				continue
			visited[neighbor] = true
			queue.append(neighbor)
	return cells


static func _build_match_group(
	grid: GridManager,
	cluster: Array[Vector2i],
	piece_type: int
) -> MatchGroup:
	var group := MatchGroup.new()
	group.piece_type = piece_type
	cluster.sort_custom(func(first: Vector2i, second: Vector2i) -> bool:
		return _cell_order(first, second, grid.width)
	)
	group.cells = cluster
	var members: Dictionary = {}
	for cell in cluster:
		members[cell] = true
	var horizontal_runs: Array[Run] = []
	var vertical_runs: Array[Run] = []
	for cell in cluster:
		if not members.has(cell + Vector2i(-1, 0)):
			var row_cells: Array[Vector2i] = []
			var cursor := cell
			while members.has(cursor):
				row_cells.append(cursor)
				cursor += Vector2i(1, 0)
			if row_cells.size() >= 2:
				horizontal_runs.append(Run.new(row_cells, piece_type, true))
		if not members.has(cell + Vector2i(0, -1)):
			var column_cells: Array[Vector2i] = []
			var cursor := cell
			while members.has(cursor):
				column_cells.append(cursor)
				cursor += Vector2i(0, 1)
			if column_cells.size() >= 2:
				vertical_runs.append(Run.new(column_cells, piece_type, false))
	group.longest_run = 0
	for run in horizontal_runs:
		group.longest_run = maxi(group.longest_run, run.cells.size())
	for run in vertical_runs:
		group.longest_run = maxi(group.longest_run, run.cells.size())
	if horizontal_runs.is_empty() or vertical_runs.is_empty():
		group.pattern = Pattern.LINE
	else:
		group.pattern = _intersection_pattern(horizontal_runs, vertical_runs)
	if cluster.size() >= RARE_MATCH_LENGTH:
		group.tier = Tier.RARE
	elif cluster.size() == ENHANCED_MATCH_LENGTH:
		group.tier = Tier.ENHANCED
	else:
		group.tier = Tier.BASE
	return group


static func _intersection_pattern(
	horizontal_runs: Array[Run],
	vertical_runs: Array[Run]
) -> Pattern:
	var has_cross := false
	var has_t_shape := false
	for horizontal in horizontal_runs:
		for vertical in vertical_runs:
			for cell in horizontal.cells:
				if not vertical.cells.has(cell):
					continue
				var horizontal_inner := (
					cell != horizontal.cells[0]
					and cell != horizontal.cells[horizontal.cells.size() - 1]
				)
				var vertical_inner := (
					cell != vertical.cells[0]
					and cell != vertical.cells[vertical.cells.size() - 1]
				)
				if horizontal_inner and vertical_inner:
					has_cross = true
				elif horizontal_inner or vertical_inner:
					has_t_shape = true
	if has_cross:
		return Pattern.CROSS
	if has_t_shape:
		return Pattern.T_SHAPE
	return Pattern.L_SHAPE


static func _cell_order(first: Vector2i, second: Vector2i, width: int) -> bool:
	return first.y * width + first.x < second.y * width + second.x
