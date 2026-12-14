extends TestCase

const GRID_SIZE := Vector2i(8, 8)


func test_cell_to_world_maps_grid_to_screen_oriented_coordinates() -> void:
	var top_left := BoardVisual.cell_to_world(Vector2i(0, 0), GRID_SIZE)
	assert_equal(top_left, Vector3(3.5, BoardVisual.PIECE_REST_Y, 3.5))
	var bottom_right := BoardVisual.cell_to_world(Vector2i(7, 7), GRID_SIZE)
	assert_equal(bottom_right, Vector3(-3.5, BoardVisual.PIECE_REST_Y, -3.5))
	var custom_height := BoardVisual.cell_to_world(Vector2i(2, 5), GRID_SIZE, 1.25)
	assert_equal(custom_height.y, 1.25)
	assert_equal(custom_height.x, 1.5)
	assert_equal(custom_height.z, -1.5)


func test_world_to_cell_round_trips_every_cell() -> void:
	for y in GRID_SIZE.y:
		for x in GRID_SIZE.x:
			var cell := Vector2i(x, y)
			var world := BoardVisual.cell_to_world(cell, GRID_SIZE)
			assert_equal(BoardVisual.world_to_cell(world, GRID_SIZE), cell)


func test_world_to_cell_rejects_outside_points() -> void:
	assert_equal(BoardVisual.world_to_cell(Vector3(4.2, 0.0, 0.0), GRID_SIZE), BoardVisual.INVALID_CELL)
	assert_equal(BoardVisual.world_to_cell(Vector3(0.0, 0.0, -4.2), GRID_SIZE), BoardVisual.INVALID_CELL)
	assert_equal(BoardVisual.world_to_cell(Vector3(100.0, 0.0, 100.0), GRID_SIZE), BoardVisual.INVALID_CELL)


func test_gravity_direction_to_world_matches_screen_axes() -> void:
	assert_equal(
		BoardVisual.gravity_direction_to_world(GravityController.Direction.DOWN),
		Vector3(0.0, 0.0, -1.0)
	)
	assert_equal(
		BoardVisual.gravity_direction_to_world(GravityController.Direction.RIGHT),
		Vector3(-1.0, 0.0, 0.0)
	)
	assert_equal(
		BoardVisual.gravity_direction_to_world(GravityController.Direction.UP),
		Vector3(0.0, 0.0, 1.0)
	)
	assert_equal(
		BoardVisual.gravity_direction_to_world(GravityController.Direction.LEFT),
		Vector3(1.0, 0.0, 0.0)
	)


func test_drag_direction_maps_world_delta_to_adjacent_cell() -> void:
	var grid_size := Vector2i(8, 8)
	var origin := Vector2i(4, 4)
	assert_equal(
		BoardInput.adjacent_cell_for_world_delta(origin, Vector3(0.6, 0.0, 0.0), grid_size),
		Vector2i(3, 4)
	)
	assert_equal(
		BoardInput.adjacent_cell_for_world_delta(origin, Vector3(-0.6, 0.0, 0.0), grid_size),
		Vector2i(5, 4)
	)
	assert_equal(
		BoardInput.adjacent_cell_for_world_delta(origin, Vector3(0.0, 0.0, 0.7), grid_size),
		Vector2i(4, 3)
	)
	assert_equal(
		BoardInput.adjacent_cell_for_world_delta(origin, Vector3(0.0, 0.0, -0.7), grid_size),
		Vector2i(4, 5)
	)
	assert_equal(
		BoardInput.adjacent_cell_for_world_delta(Vector2i(0, 0), Vector3(0.5, 0.0, 0.0), grid_size),
		BoardInput.INVALID_CELL
	)
	assert_equal(
		BoardInput.adjacent_cell_for_world_delta(origin, Vector3.ZERO, grid_size),
		BoardInput.INVALID_CELL
	)
