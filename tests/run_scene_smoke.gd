extends SceneTree

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const SHOP_SCENE: PackedScene = preload("res://scenes/ui/shop_screen.tscn")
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
	var tutorial_screen: TutorialScreen = main.get_node("TutorialScreen")
	var shop_screen: ShopScreen = main.get_node("ShopScreen")
	var main_menu: MainMenuScreen = main.get_node("MainMenuScreen")
	var leaderboard_screen: LeaderboardScreen = main.get_node("LeaderboardScreen")
	var progress_screen: ProgressScreen = main.get_node("ProgressScreen")
	_check(main_menu.visible, "main menu opens on launch")
	_check(not hud.visible, "HUD is hidden behind the main menu")
	_check(not tutorial_screen.is_open(), "tutorial waits until a run starts from the menu")
	_check(not main_menu._continue_button.visible, "preview run offers no continue button")
	_check(main.get_grid() != null, "menu renders a live board behind the panel")
	main_menu.new_run_requested.emit()
	await process_frame
	await process_frame
	_check(not main_menu.visible, "starting a run hides the main menu")
	_check(hud.visible, "HUD appears after starting a run from the menu")
	var grid: GridManager = main.get_grid()
	var gravity: GravityController = main.get_gravity()
	var rotate_button: Button = hud.find_child("RotateButton", true, false)
	var direction_label: Label = hud.find_child("DirectionLabel", true, false)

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
	_check(MatchThreeLogic.find_matches(grid).is_empty(), "initial grid has no matches")
	_check(not PuzzleStateValidator.is_soft_locked(grid), "initial grid is playable")
	_check(gravity.current_dir == GravityController.Direction.DOWN, "gravity starts DOWN")
	_check(gravity.charges == 3, "gravity starts with 3 charges")
	_check(rotate_button != null and not rotate_button.disabled, "rotate button is enabled")
	_check(direction_label.text == "ВНИЗ", "HUD shows screen-down gravity")
	_check(board_visual.find_child("GravityArrow", true, false) == null, "3D gravity arrow is removed from rotating table")
	_check(hud._card_rows.size() == 3, "HUD deck panel shows starter cards")
	_check(not hud._rules_label.text.is_empty(), "HUD shows floor rules")
	_check(hud._formula_label.text.length() > 0, "HUD shows score formula line")
	_check(run_manager.get_run_state() != null, "run state is initialized")
	_check(run_manager.get_run_state().floor_number == 1, "run starts on floor 1")
	_check(run_manager.get_target_score() > 0, "floor has a score target")
	_check(run_manager.get_turn_limit() > 0, "floor has a turn limit")

	var all_cells_roundtrip := true
	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			var world := BoardVisual.cell_to_world(cell, Vector2i(grid.width, grid.height))
			var screen := camera_rig.camera.unproject_position(world)
			if board_input.screen_to_cell(screen) != cell:
				all_cells_roundtrip = false
	_check(all_cells_roundtrip, "camera reprojection maps all 64 cells to themselves")

	var hover_cell := Vector2i(-1, -1)
	for y in grid.height:
		for x in grid.width:
			var candidate := Vector2i(x, y)
			if not grid.is_empty(candidate) and not grid.is_immovable(candidate):
				hover_cell = candidate
				break
		if hover_cell != Vector2i(-1, -1):
			break
	board_input.hover_changed.emit(hover_cell)
	await process_frame
	_check(board_visual.get_hover_cell() == hover_cell, "hovering a piece marks it as hovered")
	var hovered_piece: PieceVisual = board_visual._piece_nodes[hover_cell]
	_check(hovered_piece.is_hovered(), "hovered piece reacts with hover state")
	_check(board_visual._hover_marker.visible, "hover ring marker shows under hovered piece")
	board_input.hover_changed.emit(Vector2i(-1, -1))
	await process_frame
	_check(board_visual.get_hover_cell() == Vector2i(-1, -1), "leaving the board clears hover")
	_check(not hovered_piece.is_hovered(), "piece leaves hover state")
	_check(not board_visual._hover_marker.visible, "hover ring marker hides")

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
		main._on_drag_started(swap[0])
		var preview_target := BoardVisual.cell_to_world(swap[1], Vector2i(grid.width, grid.height), BoardVisual.BOARD_PICK_Y)
		main._on_drag_moved(preview_target)
		await process_frame
		_check(hud._formula_label.text.begins_with("ПРЕДПРОСМОТР"), "drag preview shows projected score in formula line")
		main._on_drag_cancelled()
		await create_timer(0.35).timeout
		_check(not hud._formula_label.text.begins_with("ПРЕДПРОСМОТР"), "drag preview hides after cancel")
		board_input.swap_requested.emit(swap[0], swap[1])
		await _wait_until_idle(main)
		await process_frame
		_check(grid.to_rows() != initial_rows, "successful swap changes the board")
		_check(run_manager.get_turns_used() == 1, "successful swap consumes one turn")
		_check(run_manager.get_floor_score() > 0, "successful swap adds score")
		_check(hud._formula_label.text.contains("="), "score formula is shown after match")
		_check(grid.to_rows().size() == 8 and main._run_state.deck.size() == 3, "deck does not grow automatically")
		_check_board_stable(grid, board_visual, "after swap cascade")
		main._request_undo()
		await process_frame
		await process_frame
		_check(grid.to_rows() == initial_rows, "undo restores the board")
		_check(run_manager.get_turns_used() == 0, "undo restores turn counter")
		_check(run_manager.get_floor_score() == 0, "undo restores score")
		_check(board_visual.get_piece_count() == 64, "undo restores visuals")
		_check(not main.is_resolving_animation(), "undo leaves board interactive")

	var before_rotation := grid.to_rows()
	rotate_button.pressed.emit()
	await _wait_until_idle(main)
	_check(grid.to_rows() != before_rotation, "lever sweep changes the board")
	_check(gravity.current_dir == GravityController.Direction.RIGHT, "first rotation points RIGHT")
	_check(gravity.charges == 2, "first rotation spends one charge")
	_check(direction_label.text == "ВНИЗ", "HUD gravity stays screen-down")
	_check(hud._gravity_indicator.get_turn_steps() == 1, "HUD gravity dial shows one table turn")
	_check(absf(board_visual.get_table_yaw() + PI * 0.5) < 0.01, "table rotates 90 degrees clockwise on lever pull")
	_check(main._lever_uses_left == 0, "floor lever pull cap is enforced")
	_check(rotate_button.disabled, "rotate button is disabled after the floor lever pull")
	var direction_before_second_press := gravity.current_dir
	var turns_before_second_press: int = run_manager.get_turns_used()
	rotate_button.pressed.emit()
	await process_frame
	_check(gravity.current_dir == direction_before_second_press, "second lever press on the same floor is ignored")
	_check(run_manager.get_turns_used() == turns_before_second_press, "blocked lever press does not spend a turn")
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

	run_manager.add_score(run_manager.get_target_score())
	run_manager.finish_turn()
	await process_frame
	await process_frame
	await process_frame
	_check(run_manager.get_phase() == run_manager.RunPhase.REWARD_PICK, "reaching the score target clears the floor")
	_check(reward_screen.visible, "reward screen opens after floor clear")
	if reward_screen.visible:
		_check(reward_screen._options_row.get_child_count() == 3, "reward screen renders three cards")
		var safe_count := 0
		for offer in run_manager.get_current_floor().reward_options:
			if offer.is_safe():
				safe_count += 1
		_check(safe_count == 0, "rewards are build choices without filler safe options")
		var reward_card: Control = reward_screen._options_row.get_child(0)
		_check(reward_card.has_node("Sheen"), "reward cards have mouse-reactive sheen overlay")
		_check(reward_card.get_child_count() >= 2, "reward cards mount hover fx node")
	if run_manager.get_run_state() != null:
		run_manager.get_run_state().add_gold(100)
	reward_screen.reward_chosen.emit(0)
	await process_frame
	await process_frame
	_check(not reward_screen.visible, "reward screen closes after choice")
	_check(shop_screen.visible, "shop opens after choosing reward")
	_check(shop_screen._offers_row.get_child_count() == 3, "shop renders three offers")
	var shop_card: Control = shop_screen._offers_row.get_child(0)
	_check(shop_card.has_node("Sheen"), "shop cards have mouse-reactive sheen overlay")
	var gold_before_buy: int = run_manager.get_run_state().gold
	shop_screen.buy_requested.emit(0)
	await process_frame
	_check(run_manager.get_run_state().gold < gold_before_buy, "buying a shop offer spends gold")
	_check(shop_screen._offers_row.get_child_count() == 2, "bought offer disappears from shop")
	shop_screen.continue_requested.emit()
	await process_frame
	await process_frame
	await process_frame
	_check(run_manager.get_run_state() != null and run_manager.get_run_state().floor_number == 2, "shop continue advances to floor 2")
	_check(not shop_screen.visible, "shop closes after continue")
	if run_manager.get_phase() == run_manager.RunPhase.FLOOR_ACTIVE:
		_check_board_stable(main.get_grid(), board_visual, "floor 2 board")
		_check(main._lever_uses_left == main._lever_uses_max and main._lever_uses_left > 0, "new floor resets lever pulls")
		var floor_two_gravity: GravityController = main.get_gravity()
		var floor_two_direction := floor_two_gravity.current_dir
		var expected_yaw := BoardVisual.table_yaw_for_gravity(floor_two_direction)
		_check(absf(board_visual.get_table_yaw() - expected_yaw) < 0.01, "new floor aligns table with initial gravity")
		rotate_button.pressed.emit()
		await _wait_until_idle(main)
		_check(floor_two_gravity.current_dir != floor_two_direction, "lever works again on the next floor")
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
	_check(death_screen._body_label.text.contains("МЕСТО В РЕЙТИНГЕ"), "death screen shows leaderboard rank")
	_check(meta.leaderboard.size() == 1, "meta stores finished run in leaderboard")
	death_screen.menu_requested.emit()
	await process_frame
	await process_frame
	_check(main_menu.visible, "death screen returns to the main menu")
	_check(not death_screen.visible, "death screen closes when returning to menu")
	_check(not main_menu._continue_button.visible, "finished run offers no continue button")
	main_menu.leaderboard_requested.emit()
	await process_frame
	_check(leaderboard_screen.visible, "leaderboard opens from main menu")
	_check(leaderboard_screen._list_box.get_child_count() == 1, "leaderboard renders finished run row")
	leaderboard_screen.closed.emit()
	await process_frame
	_check(not leaderboard_screen.visible and main_menu.visible, "leaderboard closes back to main menu")
	main_menu.progress_requested.emit()
	await process_frame
	_check(progress_screen.visible, "progress screen opens from main menu")
	_check(
		progress_screen._achievements_grid.get_child_count() == meta.get_achievements().size(),
		"progress screen renders all achievements"
	)
	progress_screen.closed.emit()
	await process_frame
	_check(not progress_screen.visible and main_menu.visible, "progress screen closes back to main menu")
	main_menu.new_run_requested.emit()
	await process_frame
	await process_frame
	_check(not main_menu.visible, "new run from menu hides the main menu")
	_check(hud.visible, "HUD returns after new run from menu")
	_check(not tutorial_screen.is_open(), "tutorial does not reopen on later runs")
	_check(run_manager.get_phase() == run_manager.RunPhase.FLOOR_ACTIVE, "new run starts on floor 1")
	_check(run_manager.get_run_state() != null and run_manager.get_run_state().floor_number == 1, "new run has clean floor number")
	_check(run_manager.get_turns_used() == 0 and run_manager.get_floor_score() == 0, "new run resets floor progress")
	_check(main.get_grid().get_empty_cells().is_empty(), "new run builds a full board")
	_check(meta.runs_played == 1, "meta progression persists across runs")
	hud.menu_requested.emit()
	await process_frame
	_check(main_menu.visible, "HUD menu button opens pause main menu")
	_check(main_menu._continue_button.visible, "active run offers continue button")
	_check(not hud.visible, "HUD hides while paused in menu")
	main_menu.continue_requested.emit()
	await process_frame
	_check(not main_menu.visible, "continue hides main menu")
	_check(hud.visible, "continue returns HUD and run")
	main._open_workshop()
	await process_frame
	var workshop: WorkshopScreen = main.get_node("WorkshopScreen")
	_check(workshop.visible, "workshop opens from run")
	_check(workshop._upgrades_box.get_child_count() == 3, "workshop shows three upgrades")
	main._on_workshop_closed()
	await process_frame
	_check(not workshop.visible, "workshop closes")

	main.queue_free()
	await process_frame
	var shop: ShopScreen = SHOP_SCENE.instantiate()
	root.add_child(shop)
	await process_frame
	shop.show_shop([{
		"kind": "КАРТА",
		"name": "Красный шар",
		"description": "Тройка красных: +2 к множителю.",
		"badges": "+2 МНОЖ",
		"synergy": "СИНЕРГИЯ: В КОЛОДЕ УЖЕ 1 КРАСНЫЕ",
		"accent": Color(1.0, 0.5, 0.6, 1.0),
		"price": 12,
		"foil": true,
		"can_buy": true,
	}], 20, true, "ТВОЯ КОЛОДА: КРАСНЫЕ 1", 5)
	_check(shop.visible, "shop screen shows")
	_check(shop._offers_row.get_child_count() == 1, "shop screen renders offers")
	_check(not shop._reroll_button.disabled, "shop reroll can be enabled")
	shop.queue_free()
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
