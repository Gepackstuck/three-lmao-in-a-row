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


func test_freeze_block_tick_and_copy_statuses() -> void:
	var grid := GridManager.new(Vector2i(3, 3))
	grid.set_piece(Vector2i(0, 0), RED)
	grid.set_piece(Vector2i(1, 0), BLUE)
	assert_false(grid.freeze_cell(Vector2i(2, 2), 2))
	assert_true(grid.freeze_cell(Vector2i(0, 0), 2))
	assert_true(grid.freeze_cell(Vector2i(0, 0), 1))
	assert_equal(grid.get_frozen_turns(Vector2i(0, 0)), 2)
	assert_true(grid.is_frozen(Vector2i(0, 0)))
	assert_false(grid.is_immovable(Vector2i(0, 0)))
	assert_true(grid.block_cell(Vector2i(1, 0), 1))
	assert_true(grid.is_blocked(Vector2i(1, 0)))
	assert_false(grid.block_cell(Vector2i(1, 0), 0))
	assert_equal(grid.get_immovable_cells().size(), 1)
	assert_equal(grid.get_frosted_cells().size(), 1)
	var clone := grid.copy()
	assert_true(clone.is_frozen(Vector2i(0, 0)))
	assert_true(clone.is_blocked(Vector2i(1, 0)))
	var changed := grid.tick_cell_statuses()
	assert_equal(changed.size(), 2)
	assert_equal(grid.get_frozen_turns(Vector2i(0, 0)), 1)
	assert_false(grid.is_blocked(Vector2i(1, 0)))
	grid.tick_cell_statuses()
	assert_false(grid.is_frozen(Vector2i(0, 0)))
	assert_equal(grid.get_immovable_cells().size(), 0)


func test_clearing_piece_removes_status_and_state_capture_roundtrip() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBG",
		"GYB",
		"BRG",
	]))
	grid.freeze_cell(Vector2i(0, 0), 2)
	grid.block_cell(Vector2i(2, 2), 1)
	var snapshot := grid.capture_state()
	grid.set_piece(Vector2i(0, 0), GridManager.EMPTY)
	assert_false(grid.is_frozen(Vector2i(0, 0)))
	grid.set_piece(Vector2i(1, 1), GridManager.PieceType.PURPLE)
	assert_true(grid.restore_state(snapshot))
	assert_equal(grid.get_piece(Vector2i(0, 0)), RED)
	assert_true(grid.is_frozen(Vector2i(0, 0)))
	assert_true(grid.is_blocked(Vector2i(2, 2)))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"RBG",
		"GYB",
		"BRG",
	]))
	assert_false(grid.restore_state({"rows": [PackedInt32Array([0])]}))


func test_special_cells_save_copy_and_clear() -> void:
	var grid := GridManager.new(Vector2i(4, 4))
	var rows: Array[PackedInt32Array] = []
	for y in 4:
		var row := PackedInt32Array()
		for x in 4:
			row.append((x + y) % 6)
		rows.append(row)
	assert_true(grid.from_rows(rows))
	assert_true(grid.set_special_cell(Vector2i(1, 1), &"gold"))
	assert_true(grid.set_special_cell(Vector2i(2, 1), &"bomb"))
	assert_true(grid.set_special_cell(Vector2i(1, 2), &"rainbow"))
	assert_true(grid.set_special_cell(Vector2i(2, 2), &"glass"))
	assert_false(grid.set_special_cell(Vector2i(0, 0), &"unknown"))
	assert_true(grid.is_gold_cell(Vector2i(1, 1)))
	assert_true(grid.is_bomb_cell(Vector2i(2, 1)))
	assert_true(grid.is_rainbow_cell(Vector2i(1, 2)))
	assert_true(grid.is_glass_cell(Vector2i(2, 2)))
	assert_equal(grid.get_cell_score_multiplier(Vector2i(1, 2)), 2)
	assert_equal(grid.get_cell_score_multiplier(Vector2i(0, 0)), 1)
	var clone := grid.copy()
	assert_true(clone.is_gold_cell(Vector2i(1, 1)))
	assert_true(clone.is_glass_cell(Vector2i(2, 2)))
	var state := grid.capture_state()
	var restored := GridManager.new(Vector2i(4, 4))
	assert_true(restored.restore_state(state))
	assert_true(restored.is_bomb_cell(Vector2i(2, 1)))
	assert_true(restored.is_rainbow_cell(Vector2i(1, 2)))
	restored.set_piece(Vector2i(1, 1), GridManager.EMPTY)
	assert_false(restored.has_special_cell(Vector2i(1, 1)))
	assert_true(restored.set_piece(Vector2i(1, 1), GridManager.PieceType.RED))
	assert_true(restored.set_special_cell(Vector2i(1, 1), &"gold"))
	assert_true(restored.is_gold_cell(Vector2i(1, 1)))
