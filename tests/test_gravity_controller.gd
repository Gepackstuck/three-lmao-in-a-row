extends TestCase

const RED := GridManager.PieceType.RED
const BLUE := GridManager.PieceType.BLUE
const GREEN := GridManager.PieceType.GREEN

var sample_layout := PackedStringArray([
	"R.G",
	"B..",
	"Y.P",
])


func test_starts_down_with_full_charges() -> void:
	var gravity := GravityController.new(3)
	assert_equal(gravity.current_dir, GravityController.Direction.DOWN)
	assert_equal(gravity.get_gravity_vector(), Vector2i(0, 1))
	assert_equal(gravity.charges, 3)


func test_rotate_gravity_cycles_clockwise_and_spends_charges() -> void:
	var gravity := GravityController.new(4)
	var expected_directions: Array[GravityController.Direction] = [
		GravityController.Direction.RIGHT,
		GravityController.Direction.UP,
		GravityController.Direction.LEFT,
		GravityController.Direction.DOWN,
	]
	var expected_vectors: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(0, -1),
		Vector2i(-1, 0),
		Vector2i(0, 1),
	]
	for index in expected_directions.size():
		assert_true(gravity.rotate_gravity())
		assert_equal(gravity.current_dir, expected_directions[index])
		assert_equal(gravity.get_gravity_vector(), expected_vectors[index])
		assert_equal(gravity.charges, 3 - index)
	assert_false(gravity.rotate_gravity())
	assert_equal(gravity.current_dir, GravityController.Direction.DOWN)
	assert_equal(gravity.charges, 0)


func test_rotate_gravity_is_blocked_while_resolving() -> void:
	var gravity := GravityController.new(2)
	var resolving_events: Array[bool] = []
	gravity.resolving_changed.connect(func(value: bool) -> void: resolving_events.append(value))
	gravity.set_resolving(true)
	assert_false(gravity.rotate_gravity())
	assert_equal(gravity.charges, 2)
	assert_equal(gravity.current_dir, GravityController.Direction.DOWN)
	gravity.set_resolving(false)
	assert_true(gravity.rotate_gravity())
	assert_equal(gravity.current_dir, GravityController.Direction.RIGHT)
	assert_equal(gravity.charges, 1)
	assert_equal(resolving_events, [true, false])


func test_rotate_gravity_emits_direction_and_charge_changes() -> void:
	var gravity := GravityController.new(1)
	var events: Array[String] = []
	gravity.direction_changed.connect(
		func(_direction: GravityController.Direction) -> void: events.append("direction")
	)
	gravity.charges_changed.connect(func(_charges: int) -> void: events.append("charges"))
	assert_true(gravity.rotate_gravity())
	assert_equal(events, ["charges", "direction"])


func test_restore_state_clamps_charges_and_clears_resolving() -> void:
	var gravity := GravityController.new(3)
	gravity.set_resolving(true)
	gravity.restore_state(GravityController.Direction.LEFT, 7)
	assert_equal(gravity.current_dir, GravityController.Direction.LEFT)
	assert_equal(gravity.charges, 3)
	assert_false(gravity.is_resolving)
	gravity.restore_state(GravityController.Direction.UP, -2)
	assert_equal(gravity.current_dir, GravityController.Direction.UP)
	assert_equal(gravity.charges, 0)


func test_force_direction_add_and_drain_charges() -> void:
	var gravity := GravityController.new(2)
	var direction_events: Array[GravityController.Direction] = []
	var charge_events: Array[int] = []
	gravity.direction_changed.connect(
		func(direction: GravityController.Direction) -> void: direction_events.append(direction)
	)
	gravity.charges_changed.connect(func(charges: int) -> void: charge_events.append(charges))
	gravity.force_direction(GravityController.Direction.LEFT)
	assert_equal(gravity.current_dir, GravityController.Direction.LEFT)
	gravity.force_direction(GravityController.Direction.LEFT)
	assert_equal(direction_events, [GravityController.Direction.LEFT])
	assert_equal(gravity.add_charges(0), 0)
	gravity.charges = 1
	assert_equal(gravity.add_charges(5), 1)
	assert_equal(gravity.charges, 2)
	assert_equal(gravity.drain_charges(1), 1)
	assert_equal(gravity.charges, 1)
	assert_equal(gravity.drain_charges(5), 1)
	assert_equal(gravity.charges, 0)
	assert_equal(gravity.drain_charges(1), 0)
	assert_equal(charge_events, [2, 1, 0])


func test_bottom_edge_cells_follow_gravity_direction() -> void:
	var grid := GridManager.new(Vector2i(3, 3))
	var gravity := GravityController.new(4)
	assert_equal(
		gravity.get_bottom_edge_cells(grid),
		[Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)]
	)
	gravity.rotate_gravity()
	assert_equal(
		gravity.get_bottom_edge_cells(grid),
		[Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2)]
	)
	gravity.rotate_gravity()
	assert_equal(
		gravity.get_bottom_edge_cells(grid),
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	)
	gravity.rotate_gravity()
	assert_equal(
		gravity.get_bottom_edge_cells(grid),
		[Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)]
	)


func test_clear_bottom_edge_removes_only_non_empty_edge_pieces() -> void:
	var grid := BoardFixture.from_layout(sample_layout)
	var gravity := GravityController.new(3)
	var cleared_down := gravity.clear_bottom_edge(grid)
	assert_equal(cleared_down, [Vector2i(0, 2), Vector2i(2, 2)])
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"R.G",
		"B..",
		"...",
	]))
	gravity.rotate_gravity()
	gravity.rotate_gravity()
	gravity.rotate_gravity()
	var restored := BoardFixture.from_layout(sample_layout)
	var cleared_left := gravity.clear_bottom_edge(restored)
	assert_equal(cleared_left, [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2)])
	assert_equal(BoardFixture.layout_of(restored), PackedStringArray([
		"..G",
		"...",
		"..P",
	]))


func test_lever_sweep_compacts_and_refills_full_board() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RBGY",
		"GYBR",
		"BRGY",
		"YGBR",
	]))
	var gravity := GravityController.new(3)
	assert_true(gravity.rotate_gravity())
	assert_equal(gravity.current_dir, GravityController.Direction.RIGHT)
	var cleared := gravity.clear_bottom_edge(grid)
	assert_equal(cleared.size(), 4)
	var moves := gravity.apply_gravity_to_grid(grid)
	assert_equal(moves.size(), 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var logic := MatchThreeLogic.new(rng)
	var spawned := logic.refill(grid)
	assert_equal(spawned.size(), 4)
	for cell in spawned:
		assert_equal(cell.x, 0)
	assert_equal(grid.get_empty_cells().size(), 0)
	for y in grid.height:
		for x in grid.width:
			assert_true(grid.is_piece_type(grid.get_piece(Vector2i(x, y))))


func test_gravity_down_moves_pieces_to_bottom_preserving_order() -> void:
	var grid := BoardFixture.from_layout(sample_layout)
	var moves := GravityController.compact_grid(grid, Vector2i(0, 1))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"R..",
		"B.G",
		"Y.P",
	]))
	assert_equal(moves.size(), 1)
	assert_equal(moves[0].from, Vector2i(2, 0))
	assert_equal(moves[0].to, Vector2i(2, 1))
	assert_equal(moves[0].piece_type, GREEN)


func test_gravity_right_moves_pieces_to_right_edge() -> void:
	var grid := BoardFixture.from_layout(sample_layout)
	var moves := GravityController.compact_grid(grid, Vector2i(1, 0))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		".RG",
		"..B",
		".YP",
	]))
	assert_equal(moves.size(), 3)
	assert_equal(moves[0].from, Vector2i(0, 0))
	assert_equal(moves[0].to, Vector2i(1, 0))
	assert_equal(moves[0].piece_type, RED)
	assert_equal(moves[1].from, Vector2i(0, 1))
	assert_equal(moves[1].to, Vector2i(2, 1))
	assert_equal(moves[1].piece_type, BLUE)
	assert_equal(moves[2].from, Vector2i(0, 2))
	assert_equal(moves[2].to, Vector2i(1, 2))
	assert_equal(moves[2].piece_type, GridManager.PieceType.YELLOW)


func test_gravity_up_moves_pieces_to_top_edge() -> void:
	var grid := BoardFixture.from_layout(sample_layout)
	var moves := GravityController.compact_grid(grid, Vector2i(0, -1))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"R.G",
		"B.P",
		"Y..",
	]))
	assert_equal(moves.size(), 1)
	assert_equal(moves[0].from, Vector2i(2, 2))
	assert_equal(moves[0].to, Vector2i(2, 1))
	assert_equal(moves[0].piece_type, GridManager.PieceType.PURPLE)


func test_gravity_left_moves_pieces_to_left_edge() -> void:
	var grid := BoardFixture.from_layout(sample_layout)
	var moves := GravityController.compact_grid(grid, Vector2i(-1, 0))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		"RG.",
		"B..",
		"YP.",
	]))
	assert_equal(moves.size(), 2)
	assert_equal(moves[0].from, Vector2i(2, 0))
	assert_equal(moves[0].to, Vector2i(1, 0))
	assert_equal(moves[0].piece_type, GREEN)
	assert_equal(moves[1].from, Vector2i(2, 2))
	assert_equal(moves[1].to, Vector2i(1, 2))
	assert_equal(moves[1].piece_type, GridManager.PieceType.PURPLE)


func test_vertical_fall_preserves_relative_order() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"R",
		"B",
		".",
		".",
		".",
	]))
	var moves := GravityController.compact_grid(grid, Vector2i(0, 1))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		".",
		".",
		".",
		"R",
		"B",
	]))
	assert_equal(moves.size(), 2)
	assert_equal(moves[0].from, Vector2i(0, 1))
	assert_equal(moves[0].to, Vector2i(0, 4))
	assert_equal(moves[1].from, Vector2i(0, 0))
	assert_equal(moves[1].to, Vector2i(0, 3))


func test_compacted_and_empty_grids_return_no_moves() -> void:
	var empty_grid := GridManager.new(Vector2i(4, 4))
	var empty_moves := GravityController.compact_grid(empty_grid, Vector2i(0, 1))
	assert_equal(empty_moves.size(), 0)
	var packed_grid := BoardFixture.from_layout(PackedStringArray([
		"RG",
		"BY",
	]))
	var packed_moves := GravityController.compact_grid(packed_grid, Vector2i(0, 1))
	assert_equal(packed_moves.size(), 0)
	assert_equal(BoardFixture.layout_of(packed_grid), PackedStringArray([
		"RG",
		"BY",
	]))


func test_apply_gravity_to_grid_uses_current_direction() -> void:
	var gravity := GravityController.new(3)
	gravity.rotate_gravity()
	var grid := BoardFixture.from_layout(sample_layout)
	var moves := gravity.apply_gravity_to_grid(grid)
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		".RG",
		"..B",
		".YP",
	]))
	assert_equal(moves.size(), 3)
	assert_equal(gravity.charges, 2)


func test_frozen_piece_blocks_gravity_segment() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"R",
		".",
		"B",
		".",
		"Y",
	]))
	grid.freeze_cell(Vector2i(0, 2), 2)
	var moves := GravityController.compact_grid(grid, Vector2i(0, 1))
	assert_equal(BoardFixture.layout_of(grid), PackedStringArray([
		".",
		"R",
		"B",
		".",
		"Y",
	]))
	assert_equal(moves.size(), 1)
	assert_equal(moves[0].from, Vector2i(0, 0))
	assert_equal(moves[0].to, Vector2i(0, 1))
	assert_true(grid.is_frozen(Vector2i(0, 2)))


func test_rotate_gravity_supports_bias_and_free_rotation() -> void:
	var gravity := GravityController.new(1)
	assert_true(gravity.rotate_gravity(1, false))
	assert_equal(gravity.current_dir, GravityController.Direction.UP)
	assert_equal(gravity.charges, 0)
	assert_false(gravity.rotate_gravity(0, false))
	assert_equal(gravity.current_dir, GravityController.Direction.UP)
	assert_true(gravity.rotate_gravity(1, true))
	assert_equal(gravity.current_dir, GravityController.Direction.DOWN)
	assert_equal(gravity.charges, 0)
	assert_true(gravity.rotate_gravity(0, true))
	assert_equal(gravity.current_dir, GravityController.Direction.RIGHT)
	assert_equal(gravity.charges, 0)
