extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const SHOP_SCENE: PackedScene = preload("res://scenes/ui/shop_screen.tscn")
const EVENT_SCENE: PackedScene = preload("res://scenes/ui/event_screen.tscn")
const MAX_IDLE_WAIT_SECONDS := 10.0
const TEST_META_PATH := "user://meta_smoke_test.save"

var _failures: Array[String] = []
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var meta: Node = root.get_node("MetaProgression")
	var run_manager: Node = root.get_node("RunManager")
	meta.save_path = TEST_META_PATH
	meta.reset_meta()
	_remove_test_meta()
	var main: Main = MAIN_SCENE.instantiate()
	main.start_seed = 12345
	root.add_child(main)
	await process_frame
	await process_frame

	var board_visual: BoardVisual = main.get_node("Board3D")
	var board_input: BoardInput = main.get_node("BoardInput")
	var camera_rig: CameraRig = main.get_node("CameraRig")
	var hud: Hud = main.get_node("HUD")
	var reward_screen: RewardScreen = main.get_node("RewardScreen")
	var death_screen: DeathScreen = main.get_node("DeathScreen")
	var journal_screen: RuleJournal = main.get_node("RuleJournal")
	var tutorial_screen: TutorialScreen = main.get_node("TutorialScreen")
	var grid: GridManager = main.get_grid()
	var gravity: GravityController = main.get_gravity()
	var rotate_button: Button = hud.find_child("RotateButton", true, false)
	var direction_label: Label = hud.find_child("DirectionLabel", true, false)
	var gravity_arrow: Node3D = board_visual.find_child("GravityArrow", true, false)

	_check(tutorial_screen.is_open(), "tutorial opens automatically on first run")
	_check(tutorial_screen.get_page_count() >= 4, "tutorial has pages")
	tutorial_screen.next_page()
	_check(tutorial_screen.get_page_index() == 1, "tutorial advances to next page")
	tutorial_screen.previous_page()
	_check(tutorial_screen.get_page_index() == 0, "tutorial goes back to previous page")
	tutorial_screen.close()
	await process_frame
	await process_frame
	_check(not tutorial_screen.is_open(), "tutorial closes")
	_check(bool(meta.tutorial_seen), "tutorial seen flag is saved")
	_check(grid.get_empty_cells().is_empty(), "initial floor grid is full")
	_check(grid.width == 8 and grid.height == 8, "initial floor grid is 8x8")
	_check(board_visual.get_piece_count() == grid.width * grid.height, "board visual matches grid pieces")
	_check(hud._card_rows.size() == 3, "HUD deck panel shows starter cards")
	_check(not hud._rules_label.text.is_empty(), "HUD shows floor rules")
	_check(MatchThreeLogic.find_matches(grid).is_empty(), "initial grid has no matches")
	_check(not PuzzleStateValidator.is_soft_locked(grid), "initial grid is playable")
	_check(gravity.current_dir == GravityController.Direction.DOWN, "gravity starts DOWN")
	_check(gravity.charges == 3, "gravity starts with 3 charges")
	_check(rotate_button != null and not rotate_button.disabled, "rotate button is enabled")
	_check(direction_label.text == "ВНИЗ", "HUD shows DOWN direction")
	_check(gravity_arrow != null and gravity_arrow.position.z < -4.0, "3D arrow marks DOWN edge")
	_check(run_manager.get_run_state() != null, "run state is initialized")
	_check(run_manager.get_run_state().floor_number == 1, "run starts on floor 1")
	_check(run_manager.get_target_score() > 0, "floor has a score target")
	_check(run_manager.get_turn_limit() > 0, "floor has a turn limit")
	_check(main._shards != null and main._shards.available_shards.size() >= 1, "floor grants an available shard")
	_check(main._mutations != null, "mutation manager is initialized")

	var all_cells_roundtrip := true
	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			var world := BoardVisual.cell_to_world(cell, Vector2i(grid.width, grid.height))
			var screen := camera_rig.camera.unproject_position(world)
			if board_input.screen_to_cell(screen) != cell:
				all_cells_roundtrip = false
	_check(all_cells_roundtrip, "camera reprojection maps all 64 cells to themselves")

	var frozen_cell := Vector2i(0, 0)
	var frozen_from := Vector2i(1, 0)
	grid.freeze_cell(frozen_cell, 2)
	var frozen_from_world := BoardVisual.cell_to_world(frozen_from, Vector2i(grid.width, grid.height))
	var frozen_to_world := BoardVisual.cell_to_world(frozen_cell, Vector2i(grid.width, grid.height), BoardVisual.BOARD_PICK_Y)
	main._on_drag_started(frozen_from)
	main._on_drag_moved(frozen_to_world)
	await process_frame
	var frozen_dragged_piece: PieceVisual = board_visual._piece_nodes[frozen_from]
	_check(not board_visual._drag_target_marker.visible, "drag onto frozen cell has no swap preview")
	var frozen_planar := Vector2(
		frozen_dragged_piece.position.x - frozen_from_world.x,
		frozen_dragged_piece.position.z - frozen_from_world.z
	).length()
	_check(frozen_planar <= BoardVisual.DRAG_BLOCKED_DISTANCE + 0.05, "drag onto frozen cell is clamped")
	main._on_swap_requested(frozen_from, frozen_cell)
	_check(not board_visual.is_dragging(), "drag onto frozen cell cancels")
	await create_timer(0.35).timeout
	_check(frozen_dragged_piece.position.distance_to(frozen_from_world) <= 0.06, "piece snaps back from frozen cell")
	grid.from_rows(grid.to_rows())
	await process_frame

	var initial_rows := grid.to_rows()
	var swap := _find_available_swap(grid)
	_check(swap.size() == 2, "initial board has an available swap")
	if swap.size() == 2:
		board_input.swap_requested.emit(swap[0], swap[1])
		await _wait_until_idle(main)
		await process_frame
		_check(grid.to_rows() != initial_rows, "successful swap changes the board")
		_check(run_manager.get_turns_used() == 1, "successful swap consumes one turn")
		_check(run_manager.get_floor_score() > 0, "successful swap adds score")
		_check_board_stable(grid, board_visual, "after swap cascade")
		main._request_undo()
		await process_frame
		await process_frame
		_check(grid.to_rows() == initial_rows, "undo restores the board")
		_check(run_manager.get_turns_used() == 0, "undo restores turn counter")
		_check(run_manager.get_floor_score() == 0, "undo restores score")
		_check(board_visual.get_piece_count() == 64, "undo restores visuals")
		_check(not main.is_resolving_animation(), "undo leaves board interactive")

	var hp_before_timeout: int = run_manager.get_run_state().hp
	main._timer_remaining = 0.05
	await create_timer(0.35).timeout
	_check(run_manager.get_run_state().hp < hp_before_timeout, "turn timer timeout damages the player")
	_check(main._timer_remaining > 1.0, "turn timer resets after timeout")

	var before_rotation := grid.to_rows()
	rotate_button.pressed.emit()
	await _wait_until_idle(main)
	await create_timer(BoardVisual.ARROW_TWEEN_DURATION + 0.05).timeout
	_check(grid.to_rows() != before_rotation, "lever sweep changes the board")
	_check(gravity.current_dir == GravityController.Direction.RIGHT, "first rotation points RIGHT")
	_check(gravity.charges == 2, "first rotation spends one charge")
	_check(direction_label.text == "ВПРАВО", "HUD shows RIGHT direction")
	_check(gravity_arrow.position.x < -4.0, "3D arrow moves to RIGHT edge")
	_check(absf(board_visual.get_table_yaw() + PI * 0.5) < 0.01, "table rotates 90 degrees clockwise on lever pull")
	var rotated_roundtrip := true
	for y in grid.height:
		for x in grid.width:
			var rotated_cell := Vector2i(x, y)
			var rotated_world := board_visual.cell_to_world_global(rotated_cell, BoardVisual.BOARD_PICK_Y)
			var rotated_screen := camera_rig.camera.unproject_position(rotated_world)
			if board_input.screen_to_cell(rotated_screen) != rotated_cell:
				rotated_roundtrip = false
	_check(rotated_roundtrip, "camera reprojection maps all cells after table rotation")
	_check_board_stable(grid, board_visual, "after first rotation")

	if main._shards != null and not main._shards.available_shards.is_empty():
		var shard_id: StringName = main._shards.available_shards[0].id
		var available_before := main._shards.available_shards.size()
		main._on_shard_activate_requested(shard_id)
		await _wait_until_idle(main)
		_check(main._shards.active_shards.size() == 1, "shard activation adds an active shard")
		_check(main._shards.available_shards.size() == available_before - 1, "shard activation consumes available shard")
		_check_board_stable(grid, board_visual, "after shard activation")

	hud.journal_requested.emit()
	await process_frame
	_check(journal_screen.visible, "journal opens from HUD")
	journal_screen.closed.emit()
	await process_frame
	_check(not journal_screen.visible, "journal closes")

	hud.tutorial_requested.emit()
	await process_frame
	_check(tutorial_screen.is_open(), "tutorial reopens from HUD")
	tutorial_screen.close()
	await process_frame
	_check(not tutorial_screen.is_open(), "tutorial closes after reopening")

	var direction_before_second_press := gravity.current_dir
	var turns_before_second_press: int = run_manager.get_turns_used()
	rotate_button.pressed.emit()
	await process_frame
	_check(rotate_button.disabled, "rotate button is disabled after the floor lever pull")
	_check(gravity.current_dir == direction_before_second_press, "second lever press on the same floor is ignored")
	_check(run_manager.get_turns_used() == turns_before_second_press, "blocked lever press does not spend a turn")
	_check(main._lever_uses_left == 0, "floor lever pull cap is enforced")

	run_manager.add_score(run_manager.get_target_score())
	run_manager.finish_turn()
	await process_frame
	await process_frame
	await process_frame
	_check(run_manager.get_phase() == run_manager.RunPhase.REWARD_PICK, "reaching the score target clears the floor")
	_check(reward_screen.visible, "reward screen opens after floor clear")

	reward_screen.reward_chosen.emit(0)
	await process_frame
	await process_frame
	await process_frame
	_check(run_manager.get_run_state() != null and run_manager.get_run_state().floor_number == 2, "choosing a reward advances to floor 2")
	_check(not reward_screen.visible, "reward screen closes after choice")
	if run_manager.get_phase() == run_manager.RunPhase.FLOOR_ACTIVE:
		_check_board_stable(main.get_grid(), board_visual, "floor 2 board")
		_check(main._lever_uses_left == main._lever_uses_max and main._lever_uses_left > 0, "new floor resets lever pulls")
		var floor_two_gravity: GravityController = main.get_gravity()
		var floor_two_direction := floor_two_gravity.current_dir
		var floor_two_charges: int = floor_two_gravity.charges
		rotate_button.pressed.emit()
		await _wait_until_idle(main)
		await create_timer(BoardVisual.ARROW_TWEEN_DURATION + 0.05).timeout
		_check(floor_two_gravity.current_dir != floor_two_direction, "lever works again on the next floor")
		_check(floor_two_gravity.charges == floor_two_charges - 1, "floor 2 lever spends one charge")
		_check(rotate_button.disabled, "floor 2 lever disables after its single pull")
		_check_board_stable(main.get_grid(), board_visual, "after floor 2 rotation")

	run_manager.apply_damage(9999)
	await process_frame
	await process_frame
	_check(run_manager.get_phase() == run_manager.RunPhase.RUN_OVER, "lethal damage ends the run")
	_check(death_screen.visible, "death screen opens")
	_check(meta.runs_played == 1, "meta progression applied the run result")
	_check(meta.meta_currency > 0, "meta currency was converted")
	_check(FileAccess.file_exists(TEST_META_PATH), "meta save file was written")
	_check(run_manager.get_run_state() == null, "run state is cleared after death")

	death_screen.restart_requested.emit()
	await process_frame
	await process_frame
	_check(not death_screen.visible, "death screen closes on restart")
	_check(not tutorial_screen.is_open(), "tutorial does not reopen on later runs")
	_check(run_manager.get_phase() == run_manager.RunPhase.FLOOR_ACTIVE, "new run starts on floor 1")
	_check(run_manager.get_run_state() != null and run_manager.get_run_state().floor_number == 1, "new run has clean floor number")
	_check(run_manager.get_run_state().hp == run_manager.get_run_state().max_hp, "new run restores HP")
	_check(run_manager.get_turns_used() == 0 and run_manager.get_floor_score() == 0, "new run resets floor progress")
	_check(main.get_grid().get_empty_cells().is_empty(), "new run builds a full board")
	_check(meta.runs_played == 1, "meta progression persists across runs")

	main.queue_free()
	await process_frame
	var shop: ShopScreen = SHOP_SCENE.instantiate()
	root.add_child(shop)
	await process_frame
	shop.show_shop([{
		"id": &"red_orb",
		"name": "Красный шар",
		"description": "Тройка красных: +15 очков.",
		"count": 2,
		"can_burn": true,
		"can_merge": true,
	}], 20)
	_check(shop.visible, "shop screen shows")
	_check(shop._cards_box.get_child_count() == 1, "shop screen renders card rows")
	shop.queue_free()
	await process_frame
	var event_screen: EventScreen = EVENT_SCENE.instantiate()
	root.add_child(event_screen)
	await process_frame
	event_screen.show_event("СЛУЧАЙ", "ТЕКСТ", ["РАЗ", "ДВА"])
	_check(event_screen.visible, "event screen shows")
	_check(event_screen._choices_box.get_child_count() == 2, "event screen renders choices")
	event_screen.queue_free()
	await process_frame
	_remove_test_meta()
	_print_result()
	quit(1 if not _failures.is_empty() else 0)


func _check_board_stable(grid: GridManager, board_visual: BoardVisual, context: String) -> void:
	_check(grid.get_empty_cells().is_empty(), context + ": grid is full")
	_check(board_visual.get_piece_count() == grid.width * grid.height, context + ": visual matches grid")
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
				if grid.is_immovable(first) or grid.is_immovable(second):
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


func _remove_test_meta() -> void:
	if FileAccess.file_exists(TEST_META_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_META_PATH))


func _print_result() -> void:
	if _failures.is_empty():
		print("PASS scene smoke (%d checks)" % _checks)
		return
	print("FAIL scene smoke (%d checks, %d failures)" % [_checks, _failures.size()])
	for failure in _failures:
		print("  - %s" % failure)
