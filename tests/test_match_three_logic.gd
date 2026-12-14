extends TestCase

const RED := GridManager.PieceType.RED
const BLUE := GridManager.PieceType.BLUE
const GREEN := GridManager.PieceType.GREEN
const PURPLE := GridManager.PieceType.PURPLE


class PlantOnFirstClear extends RefCounted:
	var grid: GridManager
	var positions: Array[Vector2i]
	var piece_type: int
	var calls: int = 0

	func _init(p_grid: GridManager, p_positions: Array[Vector2i], p_piece_type: int) -> void:
		grid = p_grid
		positions = p_positions
		piece_type = p_piece_type

	func on_matches_cleared(_matches: Array[MatchThreeLogic.MatchGroup]) -> void:
		calls += 1
		if calls > 1:
			return
		for position in positions:
			grid.set_piece(position, piece_type)


func _has_match_with_cells(
	matches: Array[MatchThreeLogic.MatchGroup],
	piece_type: int,
	required_cells: Array[Vector2i]
) -> bool:
	for match_group in matches:
		if match_group.piece_type != piece_type:
			continue
		var contains_all := true
		for cell in required_cells:
			if not match_group.cells.has(cell):
				contains_all = false
				break
		if contains_all:
			return true
	return false


func test_finds_horizontal_triple() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBGY",
		"BGRB",
		"GYBR",
		"RRRG",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].piece_type, RED)
	assert_equal(matches[0].cells, [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)])
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.BASE)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.LINE)
	assert_equal(matches[0].longest_run, 3)


func test_finds_vertical_triple() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBGY",
		"RGBY",
		"RYGB",
		"GBYR",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].piece_type, RED)
	assert_equal(matches[0].cells, [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)])
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.BASE)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.LINE)


func test_line_of_four_is_enhanced() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGYB",
		"GYBG",
		"YBGY",
		"RRRR",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.ENHANCED)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.LINE)
	assert_equal(matches[0].longest_run, 4)
	assert_equal(matches[0].cells.size(), 4)


func test_line_of_five_is_rare() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGYBG",
		"GYBGY",
		"YBGYB",
		"RRRRR",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.RARE)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.LINE)
	assert_equal(matches[0].longest_run, 5)
	assert_equal(matches[0].cells.size(), 5)


func test_l_shape_is_rare_and_merged() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGBGB",
		"GBGBG",
		"RRRGB",
		"GBRBG",
		"BGRGB",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].piece_type, RED)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.L_SHAPE)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.RARE)
	assert_equal(matches[0].longest_run, 3)
	assert_equal(matches[0].cells.size(), 5)
	assert_equal(matches[0].cells, [
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4),
	])


func test_t_shape_is_rare_and_merged() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGRGB",
		"GBRBG",
		"BRRRB",
		"GBGBG",
		"BGBGB",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].piece_type, RED)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.T_SHAPE)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.RARE)
	assert_equal(matches[0].cells.size(), 5)
	assert_equal(matches[0].cells, [
		Vector2i(2, 0), Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2),
	])


func test_cross_shape_is_rare_and_merged() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGBGB",
		"GBRBG",
		"BRRRB",
		"GBRBG",
		"BGBGB",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].piece_type, RED)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.CROSS)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.RARE)
	assert_equal(matches[0].cells.size(), 5)
	assert_equal(matches[0].cells, [
		Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3),
	])


func test_separate_runs_of_same_color_stay_separate() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"PPPGB",
		"GBGBG",
		"BGBGB",
		"GBGBG",
		"BGPPP",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 2)
	assert_equal(matches[0].piece_type, PURPLE)
	assert_equal(matches[0].cells, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)])
	assert_equal(matches[1].piece_type, PURPLE)
	assert_equal(matches[1].cells, [Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4)])


func test_checkerboard_has_no_matches() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGBGBG",
		"GBGBGB",
		"BGBGBG",
		"GBGBGB",
		"BGBGBG",
		"GBGBGB",
	]))
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)


func test_empty_cells_break_runs() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RR.RR",
		"BGBGB",
		"GBGBG",
	]))
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)


func test_clear_matches_removes_only_matched_cells() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBGY",
		"BGRB",
		"GYBR",
		"RRRG",
	]))
	var matches := MatchThreeLogic.find_matches(grid)
	var cleared := MatchThreeLogic.clear_matches(grid, matches)
	assert_equal(cleared, [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)])
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"RBGY",
		"BGRB",
		"GYBR",
		"...G",
	]))


func test_clear_matches_ignores_mismatched_and_duplicate_cells() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBG",
		"GYB",
	]))
	var first_group := MatchThreeLogic.MatchGroup.new()
	first_group.piece_type = RED
	first_group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 0)]
	var second_group := MatchThreeLogic.MatchGroup.new()
	second_group.piece_type = RED
	second_group.cells = [Vector2i(0, 0), Vector2i(100, 100)]
	var matches: Array[MatchThreeLogic.MatchGroup] = [first_group, second_group]
	var cleared := MatchThreeLogic.clear_matches(grid, matches)
	assert_equal(cleared, [Vector2i(0, 0)])
	assert_true(grid.is_empty(Vector2i(0, 0)))
	assert_equal(grid.get_piece(Vector2i(1, 0)), BLUE)


func test_refill_fills_only_empty_cells_with_valid_types() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"R..",
		".G.",
		"..B",
	]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var logic := MatchThreeLogic.new(rng)
	var spawned := logic.refill(grid)
	assert_equal(spawned.size(), 6)
	assert_equal(grid.get_piece(Vector2i(0, 0)), RED)
	assert_equal(grid.get_piece(Vector2i(1, 1)), GREEN)
	assert_equal(grid.get_piece(Vector2i(2, 2)), BLUE)
	for y in grid.height:
		for x in grid.width:
			assert_true(grid.is_piece_type(grid.get_piece(Vector2i(x, y))))
	assert_equal(grid.get_empty_cells().size(), 0)


func test_resolve_cascades_stabilizes_and_reports_steps() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGYBGY",
		"GYBGYB",
		"YBGYBG",
		"BGYBGY",
		"GYBGYB",
		"RRRYBG",
	]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var logic := MatchThreeLogic.new(rng)
	var steps := logic.resolve_cascades(grid, Vector2i(0, 1))
	assert_true(steps.size() >= 1)
	assert_true(_has_match_with_cells(
		steps[0].matches,
		RED,
		[Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)]
	))
	assert_equal(steps[0].cleared_cells, [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)])
	assert_equal(steps[0].gravity_moves.size(), 15)
	assert_equal(steps[0].spawned_cells.size(), 3)
	for step in steps:
		assert_true(step.matches.size() > 0)
		assert_true(step.cleared_cells.size() > 0)
	assert_equal(grid.get_empty_cells().size(), 0)
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)


func test_resolve_cascades_invokes_callback_between_clear_and_gravity() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"...BGY",
		"GYBGYB",
		"YBGYBG",
		"BGYBGY",
		"GYBGYB",
		"RRRYBG",
	]))
	var planted_positions: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	var planter := PlantOnFirstClear.new(grid, planted_positions, GREEN)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var logic := MatchThreeLogic.new(rng)
	var steps := logic.resolve_cascades(grid, Vector2i(0, 1), planter.on_matches_cleared)
	assert_true(steps.size() >= 2)
	assert_equal(planter.calls, steps.size())
	assert_true(steps[0].spawned_cells.size() == 3)
	var green_fell_from_top := false
	for move in steps[0].gravity_moves:
		if move.from == Vector2i(0, 0) and move.to == Vector2i(0, 1) and move.piece_type == GREEN:
			green_fell_from_top = true
	assert_true(green_fell_from_top, "Pieces planted by the callback must fall under gravity.")
	assert_true(_has_match_with_cells(
		steps[1].matches,
		GREEN,
		[Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]
	))
	assert_true(steps[1].cleared_cells.has(Vector2i(0, 1)))
	assert_true(steps[1].cleared_cells.has(Vector2i(1, 1)))
	assert_true(steps[1].cleared_cells.has(Vector2i(2, 1)))
	assert_equal(grid.get_empty_cells().size(), 0)
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)


func test_resolve_step_returns_one_step_or_null() -> void:
	var stable_grid := BoardFixture.from_layout(PackedStringArray([
		"BGYB",
		"GYBG",
		"YBGY",
		"GYBG",
	]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var logic := MatchThreeLogic.new(rng)
	assert_equal(logic.resolve_step(stable_grid, Vector2i(0, 1)), null)
	var grid := BoardFixture.from_layout(PackedStringArray([
		"BGYB",
		"GYBG",
		"YBGY",
		"RRRG",
	]))
	var step := logic.resolve_step(grid, Vector2i(0, 1))
	assert_true(step != null)
	assert_equal(step.cleared_cells, [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)])
	assert_equal(step.gravity_moves.size(), 9)
	assert_equal(step.spawned_cells.size(), 3)
	assert_equal(grid.get_empty_cells().size(), 0)


func test_apply_gravity_delegates_to_gravity_controller() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"R.G",
		"B..",
		"Y.P",
	]))
	var moves := MatchThreeLogic.apply_gravity(grid, Vector2i(1, 0))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		".RG",
		"..B",
		".YP",
	]))
	assert_equal(moves.size(), 3)


func test_connected_blob_of_same_color_matches_as_one_cluster() -> void:
	var grid := GridManager.new(Vector2i(5, 4))
	for y in 2:
		for x in 4:
			grid.set_piece(Vector2i(x, y), RED)
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].piece_type, RED)
	assert_equal(matches[0].cells.size(), 8)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.RARE)
	assert_equal(matches[0].longest_run, 4)
	assert_true(matches[0].pattern != MatchThreeLogic.Pattern.LINE)


func test_square_cluster_is_enhanced() -> void:
	var grid := GridManager.new(Vector2i(4, 4))
	for y in 2:
		for x in 2:
			grid.set_piece(Vector2i(x, y), BLUE)
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].cells.size(), 4)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.ENHANCED)
	assert_equal(matches[0].longest_run, 2)


func test_diagonal_pieces_do_not_form_cluster() -> void:
	var grid := GridManager.new(Vector2i(4, 4))
	for piece_type in [GridManager.PieceType.RED, GridManager.PieceType.BLUE, GridManager.PieceType.GREEN]:
		grid.set_piece(Vector2i(piece_type, piece_type), piece_type)
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)


func test_three_cell_corner_cluster_matches_as_base() -> void:
	var grid := GridManager.new(Vector2i(4, 4))
	grid.set_piece(Vector2i(0, 0), RED)
	grid.set_piece(Vector2i(1, 0), RED)
	grid.set_piece(Vector2i(1, 1), RED)
	var matches := MatchThreeLogic.find_matches(grid)
	assert_equal(matches.size(), 1)
	assert_equal(matches[0].cells.size(), 3)
	assert_equal(matches[0].tier, MatchThreeLogic.Tier.BASE)
	assert_equal(matches[0].pattern, MatchThreeLogic.Pattern.L_SHAPE)


func test_refill_avoids_creating_immediate_clusters() -> void:
	for seed_value in range(6):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + 100
		var logic := MatchThreeLogic.new(rng)
		var grid := GridManager.new(Vector2i(8, 8))
		var spawned := logic.refill(grid)
		assert_equal(spawned.size(), 64)
		assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)
