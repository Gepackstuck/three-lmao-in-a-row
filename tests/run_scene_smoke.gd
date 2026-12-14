extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const MAX_IDLE_WAIT_SECONDS := 6.0

var _failures: Array[String] = []
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Main = MAIN_SCENE.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var board_visual: BoardVisual = main.get_node("Board3D")
	var board_input: BoardInput = main.get_node("BoardInput")
	var camera_rig: CameraRig = main.get_node("CameraRig")
	var hud: Hud = main.get_node("HUD")
	var grid: GridManager = main.get_grid()
	var gravity: GravityController = main.get_gravity()
	var rotate_button: Button = hud.find_child("RotateButton", true, false)
	var direction_label: Label = hud.find_child("DirectionLabel", true, false)
	var gravity_arrow: Node3D = board_visual.find_child("GravityArrow", true, false)

	_check(grid.get_empty_cells().is_empty(), "initial grid is full")
	_check(grid.width == 8 and grid.height == 8, "grid is 8x8")
	_check(board_visual.get_piece_count() == 64, "board visual spawns 64 pieces")
	_check(MatchThreeLogic.find_matches(grid).is_empty(), "initial grid has no matches")
	_check(not PuzzleStateValidator.is_soft_locked(grid), "initial grid is playable")
	_check(gravity.current_dir == GravityController.Direction.DOWN, "gravity starts DOWN")
	_check(gravity.charges == 3, "gravity starts with 3 charges")
	_check(rotate_button != null and not rotate_button.disabled, "rotate button is enabled")
	_check(direction_label.text == "ВНИЗ", "HUD shows DOWN direction")
	_check(gravity_arrow != null and gravity_arrow.position.z < -4.0, "3D arrow marks DOWN edge")

	var all_cells_roundtrip := true
	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			var world := BoardVisual.cell_to_world(cell, Vector2i(grid.width, grid.height))
			var screen := camera_rig.camera.unproject_position(world)
			if board_input.screen_to_cell(screen) != cell:
				all_cells_roundtrip = false
	_check(all_cells_roundtrip, "camera reprojection maps all 64 cells to themselves")

	var before_rotation := grid.to_rows()
	rotate_button.pressed.emit()
	await _wait_until_idle(main)
	await create_timer(BoardVisual.ARROW_TWEEN_DURATION + 0.05).timeout
	_check(grid.to_rows() != before_rotation, "lever sweep changes the board")
	_check(gravity.current_dir == GravityController.Direction.RIGHT, "first rotation points RIGHT")
	_check(gravity.charges == 2, "first rotation spends one charge")
	_check(direction_label.text == "ВПРАВО", "HUD shows RIGHT direction")
	_check(gravity_arrow.position.x < -4.0, "3D arrow moves to RIGHT edge")
	_check_board_stable(grid, board_visual, "after first rotation")
	_check(not rotate_button.disabled, "rotate button re-enabled after cascade")

	rotate_button.pressed.emit()
	await _wait_until_idle(main)
	await create_timer(BoardVisual.ARROW_TWEEN_DURATION + 0.05).timeout
	_check(gravity.current_dir == GravityController.Direction.UP, "second rotation points UP")
	_check(gravity.charges == 1, "second rotation spends one charge")
	_check(direction_label.text == "ВВЕРХ", "HUD shows UP direction")
	_check(gravity_arrow.position.z > 4.0, "3D arrow moves to UP edge")
	_check_board_stable(grid, board_visual, "after second rotation")

	rotate_button.pressed.emit()
	await _wait_until_idle(main)
	await create_timer(BoardVisual.ARROW_TWEEN_DURATION + 0.05).timeout
	_check(gravity.current_dir == GravityController.Direction.LEFT, "third rotation points LEFT")
	_check(gravity.charges == 0, "third rotation spends the last charge")
	_check(direction_label.text == "ВЛЕВО", "HUD shows LEFT direction")
	_check(gravity_arrow.position.x > 4.0, "3D arrow moves to LEFT edge")
	_check(rotate_button.disabled, "rotate button is disabled without charges")
	_check_board_stable(grid, board_visual, "after third rotation")

	rotate_button.pressed.emit()
	await process_frame
	_check(gravity.charges == 0, "rotation with zero charges does nothing")
	_check(not main.is_resolving_animation(), "zero-charge rotation does not lock board")

	var swap := _find_available_swap(grid)
	_check(swap.size() == 2, "stable board has an available swap")
	if swap.size() == 2:
		var before_rows := grid.to_rows()
		board_input.swap_requested.emit(swap[0], swap[1])
		await _wait_until_idle(main)
		_check(grid.to_rows() != before_rows, "successful swap changes the board")
		_check_board_stable(grid, board_visual, "after swap cascade")

	main.queue_free()
	await process_frame
	_print_result()
	quit(1 if not _failures.is_empty() else 0)


func _check_board_stable(grid: GridManager, board_visual: BoardVisual, context: String) -> void:
	_check(grid.get_empty_cells().is_empty(), context + ": grid is full")
	_check(board_visual.get_piece_count() == 64, context + ": visual has 64 pieces")
	_check(MatchThreeLogic.find_matches(grid).is_empty(), context + ": no matches remain")
	_check(not PuzzleStateValidator.is_soft_locked(grid), context + ": board has a move")


func _wait_until_idle(main: Main) -> void:
	await process_frame
	var elapsed := 0.0
	while main.is_resolving_animation() and elapsed < MAX_IDLE_WAIT_SECONDS:
		await create_timer(0.05).timeout
		elapsed += 0.05
	_check(not main.is_resolving_animation(), "main finished resolving within time limit")
	await process_frame


func _find_available_swap(grid: GridManager) -> Array[Vector2i]:
	var probe := grid.copy()
	for y in grid.height:
		for x in grid.width:
			for offset in PuzzleStateValidator.SWAP_OFFSETS:
				var first := Vector2i(x, y)
				var second := first + offset
				if not grid.is_valid_position(second):
					continue
				probe.swap(first, second)
				var creates_match := not MatchThreeLogic.find_matches(probe).is_empty()
				probe.swap(first, second)
				if creates_match:
					return [first, second]
	return []


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		return
	_failures.append(message)


func _print_result() -> void:
	if _failures.is_empty():
		print("PASS scene smoke (%d checks)" % _checks)
		return
	print("FAIL scene smoke (%d checks, %d failures)" % [_checks, _failures.size()])
	for failure in _failures:
		print("  - %s" % failure)
