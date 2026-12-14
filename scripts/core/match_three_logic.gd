class_name MatchThreeLogic
extends RefCounted

enum Tier { BASE, ENHANCED, RARE }
enum Pattern { LINE, L_SHAPE, T_SHAPE, CROSS }

const MIN_MATCH_LENGTH := 3
const ENHANCED_MATCH_LENGTH := 4
const RARE_MATCH_LENGTH := 5
const DEFAULT_MAX_CASCADE_STEPS := 128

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
	var runs: Array[Run] = []
	_collect_horizontal_runs(grid, runs)
	_collect_vertical_runs(grid, runs)
	if runs.is_empty():
		return []
	var parents: Array[int] = []
	for index in runs.size():
		parents.append(index)
	var first_run_by_cell: Dictionary = {}
	for index in runs.size():
		for cell in runs[index].cells:
			if first_run_by_cell.has(cell):
				_union_runs(parents, index, first_run_by_cell[cell])
			else:
				first_run_by_cell[cell] = index
	var run_indices_by_root: Dictionary = {}
	for index in runs.size():
		var root := _find_root(parents, index)
		if not run_indices_by_root.has(root):
			run_indices_by_root[root] = []
		var run_indices: Array = run_indices_by_root[root]
		run_indices.append(index)
	var matches: Array[MatchGroup] = []
	for root in run_indices_by_root.keys():
		var run_indices: Array = run_indices_by_root[root]
		var grouped_runs: Array[Run] = []
		for run_index in run_indices:
			grouped_runs.append(runs[run_index])
		matches.append(_build_match_group(grid, grouped_runs))
	matches.sort_custom(func(first: MatchGroup, second: MatchGroup) -> bool:
		return _cell_order(first.cells[0], second.cells[0], grid.width)
	)
	return matches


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
			var type_index := rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)
			grid.set_piece(position, GridManager.PIECE_TYPES[type_index])
			spawned.append(position)
	return spawned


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


static func _collect_horizontal_runs(grid: GridManager, runs: Array[Run]) -> void:
	for y in grid.height:
		var x := 0
		while x < grid.width:
			var piece_type := grid.get_piece(Vector2i(x, y))
			if piece_type == GridManager.EMPTY:
				x += 1
				continue
			var end := x + 1
			while end < grid.width and grid.get_piece(Vector2i(end, y)) == piece_type:
				end += 1
			if end - x >= MIN_MATCH_LENGTH:
				var cells: Array[Vector2i] = []
				for cell_x in range(x, end):
					cells.append(Vector2i(cell_x, y))
				runs.append(Run.new(cells, piece_type, true))
			x = end


static func _collect_vertical_runs(grid: GridManager, runs: Array[Run]) -> void:
	for x in grid.width:
		var y := 0
		while y < grid.height:
			var piece_type := grid.get_piece(Vector2i(x, y))
			if piece_type == GridManager.EMPTY:
				y += 1
				continue
			var end := y + 1
			while end < grid.height and grid.get_piece(Vector2i(x, end)) == piece_type:
				end += 1
			if end - y >= MIN_MATCH_LENGTH:
				var cells: Array[Vector2i] = []
				for cell_y in range(y, end):
					cells.append(Vector2i(x, cell_y))
				runs.append(Run.new(cells, piece_type, false))
			y = end


static func _build_match_group(grid: GridManager, runs: Array[Run]) -> MatchGroup:
	var group := MatchGroup.new()
	var seen_cells: Dictionary = {}
	var cells: Array[Vector2i] = []
	var horizontal_runs: Array[Run] = []
	var vertical_runs: Array[Run] = []
	for run in runs:
		group.piece_type = run.piece_type
		group.longest_run = maxi(group.longest_run, run.cells.size())
		if run.horizontal:
			horizontal_runs.append(run)
		else:
			vertical_runs.append(run)
		for cell in run.cells:
			if not seen_cells.has(cell):
				seen_cells[cell] = true
				cells.append(cell)
	cells.sort_custom(func(first: Vector2i, second: Vector2i) -> bool:
		return _cell_order(first, second, grid.width)
	)
	group.cells = cells
	if horizontal_runs.is_empty() or vertical_runs.is_empty():
		group.pattern = Pattern.LINE
	else:
		group.pattern = _intersection_pattern(horizontal_runs, vertical_runs)
	if group.pattern != Pattern.LINE or group.longest_run >= RARE_MATCH_LENGTH:
		group.tier = Tier.RARE
	elif group.longest_run == ENHANCED_MATCH_LENGTH:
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


static func _find_root(parents: Array[int], index: int) -> int:
	var root := index
	while parents[root] != root:
		root = parents[root]
	var current := index
	while parents[current] != current:
		var next := parents[current]
		parents[current] = root
		current = next
	return root


static func _union_runs(parents: Array[int], first: int, second: int) -> void:
	var first_root := _find_root(parents, first)
	var second_root := _find_root(parents, second)
	if first_root == second_root:
		return
	if first_root < second_root:
		parents[second_root] = first_root
	else:
		parents[first_root] = second_root


static func _cell_order(first: Vector2i, second: Vector2i, width: int) -> bool:
	return first.y * width + first.x < second.y * width + second.x
