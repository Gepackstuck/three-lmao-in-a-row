extends TestCase

var active_layout := PackedStringArray([
	"RBRG",
	"BRYB",
	"GYBY",
	"YBGR",
])

var dead_layout := PackedStringArray([
	"GGBR",
	"GGBY",
	"YRRG",
	"YBGY",
])


func test_goal_and_move_checks() -> void:
	assert_true(PuzzleStateValidator.is_goal_reached(100, 100))
	assert_true(PuzzleStateValidator.is_goal_reached(150, 100))
	assert_false(PuzzleStateValidator.is_goal_reached(99, 100))
	assert_true(PuzzleStateValidator.is_out_of_moves(0))
	assert_true(PuzzleStateValidator.is_out_of_moves(-1))
	assert_false(PuzzleStateValidator.is_out_of_moves(1))


func test_has_available_move_detects_swap_creating_match() -> void:
	var grid := BoardFixture.from_layout(active_layout)
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)
	assert_true(PuzzleStateValidator.has_available_move(grid))
	assert_false(PuzzleStateValidator.is_soft_locked(grid))
	assert_equal(BoardFixture.layout_of(grid), active_layout)


func test_has_available_move_detects_swap_creating_vertical_match() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RGBY",
		"BRYB",
		"RGBY",
		"YBGR",
	]))
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)
	assert_true(PuzzleStateValidator.has_available_move(grid))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"RGBY",
		"BRYB",
		"RGBY",
		"YBGR",
	]))


func test_board_without_available_moves_is_soft_locked() -> void:
	var grid := BoardFixture.from_layout(dead_layout)
	assert_equal(MatchThreeLogic.find_matches(grid).size(), 0)
	assert_false(PuzzleStateValidator.has_available_move(grid))
	assert_true(PuzzleStateValidator.is_soft_locked(grid))


func test_has_available_move_ignores_empty_cells() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RB",
		".R",
	]))
	assert_false(PuzzleStateValidator.has_available_move(grid))


func test_get_state_prioritizes_win_then_moves_then_soft_lock() -> void:
	var active_grid := BoardFixture.from_layout(active_layout)
	var dead_grid := BoardFixture.from_layout(dead_layout)
	assert_equal(
		PuzzleStateValidator.get_state(100, 100, 0, dead_grid),
		PuzzleStateValidator.State.WON
	)
	assert_equal(
		PuzzleStateValidator.get_state(99, 100, 0, active_grid),
		PuzzleStateValidator.State.LOST
	)
	assert_equal(
		PuzzleStateValidator.get_state(99, 100, 3, dead_grid),
		PuzzleStateValidator.State.SOFT_LOCKED
	)
	assert_equal(
		PuzzleStateValidator.get_state(99, 100, 3, active_grid),
		PuzzleStateValidator.State.IN_PROGRESS
	)
