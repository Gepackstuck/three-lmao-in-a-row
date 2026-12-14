extends TestCase

const RED := GridManager.PieceType.RED
const BLUE := GridManager.PieceType.BLUE
const GREEN := GridManager.PieceType.GREEN


func test_new_grid_is_empty_and_has_requested_size() -> void:
	var grid := GridManager.new(Vector2i(4, 3))
	assert_equal(grid.width, 4)
	assert_equal(grid.height, 3)
	assert_equal(grid.get_empty_cells().size(), 12)
	assert_equal(grid.get_piece(Vector2i(0, 0)), GridManager.EMPTY)
	assert_true(grid.is_empty(Vector2i(3, 2)))


func test_is_valid_position_checks_bounds() -> void:
	var grid := GridManager.new(Vector2i(4, 3))
	assert_true(grid.is_valid_position(Vector2i(0, 0)))
	assert_true(grid.is_valid_position(Vector2i(3, 2)))
	assert_false(grid.is_valid_position(Vector2i(-1, 0)))
	assert_false(grid.is_valid_position(Vector2i(0, -1)))
	assert_false(grid.is_valid_position(Vector2i(4, 0)))
	assert_false(grid.is_valid_position(Vector2i(0, 3)))


func test_get_piece_outside_bounds_returns_empty() -> void:
	var grid := GridManager.new(Vector2i(4, 3))
	assert_equal(grid.get_piece(Vector2i(-1, 0)), GridManager.EMPTY)
	assert_equal(grid.get_piece(Vector2i(4, 2)), GridManager.EMPTY)
	assert_false(grid.is_empty(Vector2i(-1, 0)))


func test_set_piece_updates_state_and_emits_signal() -> void:
	var grid := GridManager.new(Vector2i(4, 3))
	var changes: Array[Dictionary] = []
	grid.piece_changed.connect(
		func(position: Vector2i, previous_type: int, current_type: int) -> void:
			changes.append({
				"position": position,
				"previous": previous_type,
				"current": current_type,
			})
	)
	assert_true(grid.set_piece(Vector2i(1, 2), RED))
	assert_equal(grid.get_piece(Vector2i(1, 2)), RED)
	assert_equal(changes.size(), 1)
	assert_equal(changes[0]["position"], Vector2i(1, 2))
	assert_equal(changes[0]["previous"], GridManager.EMPTY)
	assert_equal(changes[0]["current"], RED)
	assert_true(grid.set_piece(Vector2i(1, 2), RED))
	assert_equal(changes.size(), 1)


func test_set_piece_rejects_invalid_position_and_type() -> void:
	var grid := GridManager.new(Vector2i(4, 3))
	assert_false(grid.set_piece(Vector2i(4, 0), RED))
	assert_false(grid.set_piece(Vector2i(0, 0), 999))
	assert_equal(grid.get_empty_cells().size(), 12)


func test_clear_piece_empties_cell() -> void:
	var grid := GridManager.new(Vector2i(4, 3))
	grid.set_piece(Vector2i(2, 1), BLUE)
	assert_true(grid.clear_piece(Vector2i(2, 1)))
	assert_true(grid.is_empty(Vector2i(2, 1)))


func test_swap_exchanges_pieces_and_supports_empty_cells() -> void:
	var grid := GridManager.new(Vector2i(4, 3))
	grid.set_piece(Vector2i(0, 0), RED)
	grid.set_piece(Vector2i(1, 0), BLUE)
	assert_true(grid.swap(Vector2i(0, 0), Vector2i(1, 0)))
	assert_equal(grid.get_piece(Vector2i(0, 0)), BLUE)
	assert_equal(grid.get_piece(Vector2i(1, 0)), RED)
	assert_true(grid.swap(Vector2i(1, 0), Vector2i(2, 0)))
	assert_equal(grid.get_piece(Vector2i(2, 0)), RED)
	assert_true(grid.is_empty(Vector2i(1, 0)))
	assert_true(grid.swap(Vector2i(0, 0), Vector2i(0, 0)))
	assert_false(grid.swap(Vector2i(0, 0), Vector2i(4, 0)))
	assert_equal(grid.get_piece(Vector2i(0, 0)), BLUE)


func test_from_rows_validates_shape_and_types() -> void:
	var grid := GridManager.new(Vector2i(3, 2))
	var rows: Array[PackedInt32Array] = [
		PackedInt32Array([RED, BLUE, GREEN]),
		PackedInt32Array([GREEN, RED, BLUE]),
	]
	assert_true(grid.from_rows(rows))
	assert_equal(grid.get_piece(Vector2i(2, 0)), GREEN)
	assert_equal(grid.get_piece(Vector2i(0, 1)), GREEN)
	var wrong_height: Array[PackedInt32Array] = [PackedInt32Array([RED, BLUE, GREEN])]
	assert_false(grid.from_rows(wrong_height))
	var wrong_width: Array[PackedInt32Array] = [
		PackedInt32Array([RED, BLUE]),
		PackedInt32Array([GREEN, RED, BLUE]),
	]
	assert_false(grid.from_rows(wrong_width))
	var wrong_type: Array[PackedInt32Array] = [
		PackedInt32Array([RED, 999, GREEN]),
		PackedInt32Array([GREEN, RED, BLUE]),
	]
	assert_false(grid.from_rows(wrong_type))
	assert_equal(grid.get_piece(Vector2i(2, 0)), GREEN)


func test_to_rows_and_copy_are_independent() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBG",
		"YPO",
	]))
	var rows := grid.to_rows()
	assert_equal(rows.size(), 2)
	assert_equal(rows[0], PackedInt32Array([RED, BLUE, GREEN]))
	var clone := grid.copy()
	var original_piece := clone.get_piece(Vector2i(0, 0))
	grid.set_piece(Vector2i(0, 0), GREEN)
	assert_equal(grid.get_piece(Vector2i(0, 0)), GREEN)
	assert_equal(clone.get_piece(Vector2i(0, 0)), original_piece)
	assert_equal(rows[1], clone.to_rows()[1])


func test_clear_resets_all_cells_and_emits_reset() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RB",
		"GY",
	]))
	var reset_count := [0]
	grid.grid_reset.connect(func() -> void: reset_count[0] += 1)
	grid.clear()
	assert_equal(grid.get_empty_cells().size(), 4)
	assert_equal(reset_count[0], 1)
