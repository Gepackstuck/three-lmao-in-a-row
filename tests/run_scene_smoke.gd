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
	var event_screen: EventScreen = main.get_node("EventScreen")
	var main_menu: MainMenuScreen = main.get_node("MainMenuScreen")
	var leaderboard_screen: LeaderboardScreen = main.get_node("LeaderboardScreen")
	var progress_screen: ProgressScreen = main.get_node("ProgressScreen")
	var collection_screen: CollectionScreen = main.get_node("CollectionScreen")
	var settings_screen: SettingsScreen = main.get_node("SettingsScreen")
	_check(main_menu.visible, "main menu opens on launch")
	_check(not hud.visible, "HUD is hidden behind the main menu")
	_check(not tutorial_screen.is_open(), "tutorial waits until a run starts from the menu")
	_check(not main_menu._continue_button.visible, "preview run offers no continue button")
	_check(main.get_grid() != null, "menu renders a live board behind the panel")
	var new_run_screen: NewRunScreen = main.get_node("NewRunScreen")
	main_menu.new_run_requested.emit()
	await process_frame
	await process_frame
	_check(new_run_screen.visible, "play button opens new run setup")
	_check(not main_menu.visible, "new run setup hides the main menu")
	_check(new_run_screen._decks.size() >= 3, "new run setup offers starter decks")
	_check(new_run_screen._stakes.size() >= 3, "new run setup offers stakes")
	_check(
		new_run_screen._mode_info_label.text.contains("ИСПЫТАНИЕ ДНЯ")
			and new_run_screen._mode_info_label.text.contains("НЕДЕЛЯ"),
		"new run setup shows daily and weekly modifiers"
	)
	var random_button_found := false
	for child in new_run_screen._panel.find_children("*", "Button", true, false):
		var candidate_button: Button = child
		if candidate_button.text == "СЛУЧАЙНО":
			random_button_found = true
	_check(random_button_found, "new run setup offers random draft button")
	var first_deck_title: String = new_run_screen._deck_title_label.text
	new_run_screen._cycle_deck(1)
	_check(new_run_screen._deck_title_label.text != first_deck_title, "new run setup cycles starter decks")
	_check(new_run_screen._play_button.disabled, "locked deck blocks starting a run")
	new_run_screen._cycle_deck(-1)
	_check(not new_run_screen._play_button.disabled, "base deck is unlocked from the start")
	var first_stake_title: String = new_run_screen._stake_title_label.text
	new_run_screen._cycle_stake(1)
	_check(new_run_screen._stake_title_label.text != first_stake_title, "new run setup cycles stakes")
	_check(new_run_screen._play_button.disabled, "locked stake blocks starting a run")
	new_run_screen._cycle_stake(-1)
	new_run_screen._play_button.pressed.emit()
	await process_frame
	await process_frame
	_check(not new_run_screen.visible, "starting a run hides new run setup")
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
	_check(grid.width == GridManager.DEFAULT_SIZE.x and grid.height == GridManager.DEFAULT_SIZE.y, "initial floor grid matches default size")
	_check(board_visual.get_piece_count() == grid.width * grid.height, "board visual matches grid pieces")
	_check(MatchThreeLogic.find_matches(grid).is_empty(), "initial grid has no matches")
	_check(not PuzzleStateValidator.is_soft_locked(grid), "initial grid is playable")
	_check(gravity.current_dir == GravityController.Direction.DOWN, "gravity starts DOWN")
	_check(gravity.charges == 3, "gravity starts with 3 charges")
	_check(rotate_button != null and not rotate_button.disabled, "rotate button is enabled")
	_check(direction_label.text == "ВНИЗ", "HUD shows screen-down gravity")
	_check(board_visual.find_child("GravityArrow", true, false) == null, "3D gravity arrow is removed from rotating table")
	_check(hud._card_rows.size() == 3, "HUD deck panel shows starter cards")
	_check(hud._deck_popup_visible(), "deck panel starts expanded")
	_check(hud._rules_chips.get_child_count() >= 1, "HUD shows compact rule chips")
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

	var drag_neighbor := Vector2i(-1, -1)
	var drag_offsets: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
	]
	for offset in drag_offsets:
		var candidate_cell := hover_cell + offset
		if grid.is_valid_position(candidate_cell) and not grid.is_empty(candidate_cell) \
				and not grid.is_immovable(candidate_cell):
			drag_neighbor = candidate_cell
			break
	if drag_neighbor != Vector2i(-1, -1):
		main._on_drag_started(hover_cell)
		main._on_drag_moved(BoardVisual.cell_to_world(
			drag_neighbor,
			Vector2i(grid.width, grid.height),
			BoardVisual.BOARD_PICK_Y
		))
		await process_frame
		main._handle_escape()
		await process_frame
		_check(not board_visual.is_dragging(), "escape cancels active drag")
		var dragged_piece: PieceVisual = board_visual._piece_nodes[hover_cell]
		var neighbor_piece: PieceVisual = board_visual._piece_nodes[drag_neighbor]
		var hover_world := BoardVisual.cell_to_world(hover_cell, Vector2i(grid.width, grid.height))
		var neighbor_world := BoardVisual.cell_to_world(drag_neighbor, Vector2i(grid.width, grid.height))
		_check(dragged_piece.position.distance_to(hover_world) <= 0.03, "escape snaps dragged piece back")
		_check(neighbor_piece.position.distance_to(neighbor_world) <= 0.03, "escape snaps neighbor piece back")

	var frozen_cell := Vector2i(0, 0)
	for y in grid.height:
		for x in grid.width:
			var candidate_cell := Vector2i(x, y)
			if not grid.is_empty(candidate_cell) and not grid.has_special_cell(candidate_cell):
				frozen_cell = candidate_cell
				break
		if not grid.is_empty(frozen_cell) and not grid.has_special_cell(frozen_cell):
			break
	grid.freeze_cell(frozen_cell, 2)
	board_visual.refresh_status_markers()
	_check(not grid.is_immovable(frozen_cell), "frost does not block movement")
	var frozen_piece: PieceVisual = board_visual._piece_nodes[frozen_cell]
	_check(frozen_piece.is_frozen(), "frosted piece gets an icy frozen look")
	var frost_mesh: MeshInstance3D = frozen_piece.get_node("MeshInstance3D")
	var frost_seed: float = frost_mesh.get_instance_shader_parameter(&"frost_seed")
	var seeds: Dictionary = {}
	for visual: PieceVisual in board_visual._piece_nodes.values():
		var mesh: MeshInstance3D = visual.get_node("MeshInstance3D")
		seeds[mesh.get_instance_shader_parameter(&"frost_seed")] = true
	_check(seeds.size() == board_visual._piece_nodes.size(), "each piece has its own frost pattern, including same colors")
	frozen_piece.set_frozen(false)
	frozen_piece.set_frozen(true)
	_check(frost_mesh.get_instance_shader_parameter(&"frost_seed") == frost_seed, "frost pattern survives thaw and refreeze")
	var old_position := frozen_piece.position
	frozen_piece.position.x += 1.0
	_check(frost_mesh.get_instance_shader_parameter(&"frost_seed") == frost_seed, "frost pattern travels with moving piece")
	frozen_piece.position = old_position

	_check(board_visual._status_markers.has(frozen_cell), "frosted cell keeps ice under the piece")
	var frost_tile: MeshInstance3D = board_visual._status_markers[frozen_cell]
	_check(frost_tile.mesh is PlaneMesh and frost_tile.mesh.size == Vector2(.94, .94), "frost covers the entire tile beneath the piece")
	_check(frost_tile.get_instance_shader_parameter(&"frost_seed") == frost_seed, "tile frost shares the piece's initial visual seed")
	_check(board_visual.find_child("FrozenShell", true, false) == null, "frost has no noisy frame shell")
	_check(board_visual.find_child("FrozenTurnsLabel", true, false) == null, "frost has no per-cell text labels")
	board_input.hover_changed.emit(frozen_cell)
	await process_frame
	_check(hud.terminal_text.contains("ИНЕЙ"), "hovering frosted cell explains frost on the cabinet terminal")
	board_input.hover_changed.emit(Vector2i(-1, -1))
	await process_frame
	_check(not hud.terminal_text.contains("ДЕЙСТВУЕТ ХОДОВ"), "frost hint clears after leaving cell")
	grid.from_rows(grid.to_rows())
	await process_frame
	_check(board_visual.find_child("FrozenShell", true, false) == null, "frost has no frame shells after reset")
	_check(board_visual.find_child("FrozenTurnsLabel", true, false) == null, "frost has no labels after reset")
	_check(not board_visual._piece_nodes[frozen_cell].is_frozen(), "frozen look clears when the grid resets")

	# Modifier graphics must preserve the palette, travel with the piece, and reset.
	var modifier_piece: PieceVisual = board_visual._piece_nodes[frozen_cell]
	var modifier_mesh: MeshInstance3D = modifier_piece.get_node("MeshInstance3D")
	var original_material: Material = modifier_mesh.material_override
	for kind in GridManager.SPECIAL_KINDS:
		grid.set_special_cell(frozen_cell, kind)
		board_visual.refresh_status_markers()
		_check(modifier_piece._special_badge.visible, "%s has an attached pictogram" % kind)
		_check(modifier_piece._special_badge.get_parent() == modifier_piece, "%s badge follows the piece" % kind)
		_check(modifier_mesh.material_override == original_material, "%s preserves the base color material" % kind)
		_check(board_visual.find_child("SpecialCellLabel", true, false) == null, "modifier pictograms replace floating words")
	var badge_offset := modifier_piece._special_badge.position
	var piece_rest := modifier_piece.position
	modifier_piece.position += Vector3(.5, .2, .5)
	_check(modifier_piece._special_badge.global_position.distance_to(modifier_piece.to_global(badge_offset)) < .001, "modifier sign travels with the moving piece")
	modifier_piece.position = piece_rest
	var badge_count := modifier_piece.get_child_count()
	board_visual.refresh_status_markers()
	board_visual.refresh_status_markers()
	_check(modifier_piece.get_child_count() == badge_count, "refresh reuses the modifier sign without duplicates")
	grid.freeze_cell(frozen_cell, 2)
	grid.block_cell(frozen_cell, 2)
	board_visual.set_floor_visual_state(grid.get_piece(frozen_cell))
	board_visual.refresh_status_markers()
	_check(modifier_piece.is_frozen() and modifier_piece._special_badge.visible and modifier_piece._blocked_badge.visible and not board_visual._rule_markers.is_empty(), "frost, glass, lock and color penalty coexist")
	var combined_markers := 0
	for entry in board_visual._special_markers:
		if entry["cell"] == frozen_cell:
			var tile: MeshInstance3D = entry["mesh"]
			_check(tile.mesh.size == Vector2(.94, .94), "special finish fills the whole cell")
			_check(tile.get_instance_shader_parameter(&"frosted") == 1.0 and tile.get_instance_shader_parameter(&"locked") == 1.0, "special tile retains frost and lock graphics")
			combined_markers += 1
	_check(combined_markers == 1, "combined modifiers create one special tile")
	grid.clear_special_cell(frozen_cell)
	board_visual.refresh_status_markers()
	_check(not modifier_piece._special_badge.visible and modifier_piece._blocked_badge.visible, "removing the special kind preserves the lock")
	board_visual.set_floor_visual_state()
	_check(board_visual._rule_markers.is_empty(), "removing color penalty clears its corner marks")
	grid.from_rows(grid.to_rows())
	board_visual.refresh_status_markers()
	var reset_piece: PieceVisual = board_visual._piece_nodes[frozen_cell]
	_check(not reset_piece.is_frozen() and reset_piece._blocked_badge == null and reset_piece._special_badge == null, "reset removes all modifier graphics")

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
		await process_frame
		_check(main._pending_swap_active, "valid swap enters aim preview before resolving")
		_check(hud._aim_panel.visible, "aim preview panel shows forecast")
		_check(grid.to_rows() == initial_rows, "aim mode does not change the grid before confirm")
		hud.confirm_move_requested.emit()
		await _wait_until_idle(main)
		await process_frame
		_check(not main._pending_swap_active, "confirming aim leaves pending state")
		_check(not hud._aim_panel.visible, "aim preview hides after confirm")
		_check(grid.to_rows() != initial_rows, "successful swap changes the board")
		_check(run_manager.get_turns_used() == 1, "successful swap consumes one turn")
		_check(run_manager.get_floor_score() > 0, "successful swap adds score")
		_check(hud._formula_label.text.begins_with("ЗА ХОД: +"), "full turn total is shown after match")
		_check(grid.to_rows().size() == GridManager.DEFAULT_SIZE.y and main._run_state.deck.size() == 3, "deck does not grow automatically")
		_check_board_stable(grid, board_visual, "after swap cascade")
		main._request_undo()
		await process_frame
		await process_frame
		_check(grid.to_rows() == initial_rows, "undo restores the board")
		_check(run_manager.get_turns_used() == 0, "undo restores turn counter")
		_check(run_manager.get_floor_score() == 0, "undo restores score")
		_check(board_visual.get_piece_count() == GridManager.DEFAULT_SIZE.x * GridManager.DEFAULT_SIZE.y, "undo restores visuals")
		_check(not main.is_resolving_animation(), "undo leaves board interactive")
		meta.set_setting("move_confirm", 0)
		board_input.swap_requested.emit(swap[0], swap[1])
		await process_frame
		_check(not main._pending_swap_active, "disabled move confirmation skips aim mode")
		_check(not hud._aim_panel.visible, "disabled move confirmation hides aim panel")
		await _wait_until_idle(main)
		await process_frame
		_check(grid.to_rows() != initial_rows, "swap resolves without confirmation when disabled")
		_check(run_manager.get_turns_used() == 1, "unconfirmed swap consumes one turn")
		meta.set_setting("move_confirm", 100)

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
	_check(not reward_screen.visible, "normal floor does not open reward screen")
	_check(not event_screen.visible, "floor 1 clears without a dilemma popup")
	var route_screen: RouteScreen = main.get_node("RouteScreen")
	_check(route_screen.visible, "route screen opens after normal floor")
	_check(
		_contains_label_text(route_screen._options_row, "-1 ХОД")
			or _contains_label_text(route_screen._options_row, "+1 ХОД"),
		"skip door explains its turn tradeoff"
	)
	var viewport_size := main.get_viewport().get_visible_rect().size
	_check(
		route_screen._panel.get_global_rect().end.y <= viewport_size.y + 1.0,
		"route panel fits inside the viewport"
	)
	_check(route_screen._options_row.get_child_count() == 2, "floor 2 route screen offers normal and skip doors")
	_check(
		_contains_label_text(route_screen._options_row, "ТЕРЯЕШЬ"),
		"skip door explains losses transparently"
	)
	_check(
		_contains_label_text(route_screen._options_row, "БОНУС"),
		"skip door shows exact tag reward"
	)
	var route_options: Array[RouteOption] = run_manager.get_route_options()
	_check(route_options.size() == 2, "run manager exposes route options")
	_check(route_options.size() == 2 and route_options[0].preview_target > 0, "route doors preview target score")
	if not route_options.is_empty():
		route_screen.route_chosen.emit(route_options[0])
	await process_frame
	await process_frame
	await process_frame
	_check(run_manager.get_run_state() != null and run_manager.get_run_state().floor_number == 2, "route choice advances to floor 2")
	_check(not route_screen.visible, "route screen closes after choosing a door")
	if run_manager.get_phase() == run_manager.RunPhase.FLOOR_ACTIVE:
		_check_board_stable(main.get_grid(), board_visual, "floor 2 board")
		_check(main._lever_uses_left == main._lever_uses_max and main._lever_uses_left > 0, "new floor resets lever pulls")
		_check(main._undo_uses_left == 1, "undo uses persist across floors")
		var floor_two_gravity: GravityController = main.get_gravity()
		var floor_two_direction := floor_two_gravity.current_dir
		var expected_yaw := BoardVisual.table_yaw_for_gravity(floor_two_direction)
		_check(absf(board_visual.get_table_yaw() - expected_yaw) < 0.01, "new floor aligns table with initial gravity")
		rotate_button.pressed.emit()
		await _wait_until_idle(main)
		_check(floor_two_gravity.current_dir != floor_two_direction, "lever works again on the next floor")
		_check(rotate_button.disabled, "floor 2 lever disables after its single pull")
		_check_board_stable(main.get_grid(), board_visual, "after floor 2 rotation")

	reward_screen.show_offers(
		run_manager.get_current_floor().reward_options,
		"ТЕСТ НАГРАДЫ",
		run_manager.get_run_state().deck
	)
	await process_frame
	_check(reward_screen.visible, "reward screen can be shown")
	_check(_contains_label_text(reward_screen._panel, "ОСНОВНОЙ ЦВЕТ"), "reward screen shows main deck color")
	_check(
		reward_screen._panel.get_global_rect().end.y <= viewport_size.y + 1.0,
		"reward panel fits inside the viewport"
	)
	_check(reward_screen._options_row.get_child_count() == 3, "reward screen renders three cards")
	var reward_card: Control = reward_screen._options_row.get_child(0)
	_check(reward_card.has_node("Sheen"), "reward cards have mouse-reactive sheen overlay")
	reward_screen.hide_screen()
	run_manager.get_run_state().add_gold(100)
	main._open_shop()
	await process_frame
	await process_frame
	_check(shop_screen.visible, "shop screen can open")
	_check(_contains_label_text(shop_screen._panel, "ОСНОВНОЙ ЦВЕТ"), "shop screen shows main deck color")
	_check(
		shop_screen._panel.get_global_rect().end.y <= viewport_size.y + 1.0,
		"shop panel fits inside the viewport"
	)
	_check(shop_screen._offers_row.get_child_count() == 3, "shop renders three offers")
	var shop_card: Control = shop_screen._offers_row.get_child(0)
	_check(shop_card.has_node("Sheen"), "shop cards have mouse-reactive sheen overlay")
	var pin_button := _find_button_with_text(shop_screen._offers_row, "ЗАКРЕПИТЬ")
	_check(pin_button != null, "shop offer shows pin button")
	if pin_button != null:
		pin_button.pressed.emit()
		await process_frame
		_check(main._pinned_shop_offers.size() == 1, "pin button stores the pinned offer")
		var unpin_button := _find_button_with_text(shop_screen._offers_row, "ОТКРЕПИТЬ")
		_check(unpin_button != null, "pinned offer switches to unpin label")
		if unpin_button != null:
			unpin_button.pressed.emit()
			await process_frame
			_check(main._pinned_shop_offers.is_empty(), "unpin button removes pinned offer")
			_check(_find_button_with_text(shop_screen._offers_row, "ЗАКРЕПИТЬ") != null, "offer can be pinned again after unpin")
			_find_button_with_text(shop_screen._offers_row, "ЗАКРЕПИТЬ").pressed.emit()
			await process_frame
	var smoke_state: RunState = run_manager.get_run_state()
	smoke_state.add_card(&"green_forest")
	smoke_state.add_card(&"green_forest")
	main._refresh_shop_screen()
	await process_frame
	var merge_label := "СЛИТЬ %d" % main._cleanup_price(main.CLEANUP_MERGE_BASE_PRICE)
	var merge_button := _find_button_with_text(shop_screen._deck_row, merge_label)
	_check(merge_button != null, "duplicate cards without unique upgrade expose merge action")
	if merge_button != null:
		merge_button.pressed.emit()
		await process_frame
		var merged_index := smoke_state.deck.find(&"green_forest")
		_check(smoke_state.deck.count(&"green_forest") == 1, "merge combines duplicate cards")
		_check(merged_index >= 0 and int(smoke_state.card_progress[merged_index].get("merge_level", 0)) == 1, "merge marks merged card bonus level")
	var gold_before_buy: int = run_manager.get_run_state().gold
	shop_screen.buy_requested.emit(0)
	await process_frame
	_check(run_manager.get_run_state().gold < gold_before_buy, "buying a shop offer spends gold")
	_check(shop_screen._offers_row.get_child_count() == 2, "bought offer disappears from shop")
	var deck_before_cleanup: int = run_manager.get_run_state().deck.size()
	shop_screen.card_remove_requested.emit(run_manager.get_run_state().deck[0])
	await process_frame
	_check(run_manager.get_run_state().deck.size() == deck_before_cleanup - 1, "shop cleanup removes a card from deck")
	shop_screen.hide_screen()
	main._modal_open = false
	main._update_input_state()
	await process_frame

	var upgrade_screen: UpgradePickScreen = main.get_node("UpgradePickScreen")
	run_manager.get_run_state().pending_route_upgrades = 1
	main._save_active_run()
	var persisted_snapshot: Dictionary = meta.get_saved_run()
	var persisted_state: Dictionary = persisted_snapshot.get("run_state", {})
	_check(
		int(persisted_state.get("pending_route_upgrades", 0)) == 1,
		"autosave stores pending route upgrades"
	)
	main._open_upgrade_picker()
	await process_frame
	_check(upgrade_screen.visible, "upgrade picker opens for pending route upgrade")
	_check(main._modal_open, "upgrade picker blocks board input")
	var upgrade_entries: Array[Dictionary] = main._upgrade_entries()
	_check(upgrade_entries.size() > 0, "upgrade picker lists upgradeable deck cards")
	if not upgrade_entries.is_empty():
		var chosen_id := StringName(str(upgrade_entries[0].get("card_id", "")))
		var upgraded_id := RewardTable.upgraded_card_id(chosen_id)
		upgrade_screen.card_chosen.emit(chosen_id)
		await process_frame
		_check(
			not run_manager.get_run_state().deck.has(chosen_id)
				or run_manager.get_run_state().deck.has(upgraded_id),
			"upgrade picker upgrades the chosen card"
		)
		_check(
			run_manager.get_run_state().deck.has(upgraded_id),
			"upgrade picker adds the upgraded card id"
		)
		_check(run_manager.get_run_state().pending_route_upgrades == 0, "upgrade picker consumes pending upgrade")
		_check(not upgrade_screen.visible, "upgrade picker closes after choice")
		_check(not main._modal_open, "board unlocks after upgrade choice")
	var tracked_card: StringName = run_manager.get_run_state().deck[0]
	run_manager.apply_damage(9999)
	await process_frame
	await process_frame
	_check(run_manager.get_phase() == run_manager.RunPhase.RUN_OVER, "lethal damage ends the run")
	_check(death_screen.visible, "death screen opens")
	_check(meta.runs_played == 1, "meta progression applied the run result")
	_check(meta.meta_currency > 0, "meta currency was converted")
	_check(FileAccess.file_exists(TEST_META_PATH), "meta save file was written")
	_check(run_manager.get_run_state() == null, "run state is cleared after death")
	_check(death_screen._honor_label.text.contains("В РЕЙТИНГЕ"), "death screen shows leaderboard rank")
	_check(death_screen._seed_label.text == "СИД ЗАБЕГА: %d" % death_screen._run_seed, "death screen shows run seed")
	_check(death_screen._copy_seed_button != null and death_screen._seed_label.text.contains(str(death_screen._run_seed)), "death screen shows copyable seed")
	death_screen.copy_seed()
	if DisplayServer.get_name() != "headless":
		_check(DisplayServer.clipboard_get() == str(death_screen._run_seed), "death screen copies seed to clipboard")
	_check(death_screen._seed_copied_label.text == "СКОПИРОВАНО", "death screen confirms copied seed")
	_check(death_screen._deck_flow.get_child_count() > 0, "death screen renders colored deck chips")
	_check(death_screen._relic_flow.get_child_count() > 0, "death screen renders relic chips")
	_check(meta.leaderboard.size() == 1, "meta stores finished run in leaderboard")
	_check(meta.is_card_seen(tracked_card), "collection tracks seen cards after a run")
	_check(meta.card_usage_count(tracked_card) >= 1, "collection tracks card usage counts")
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
	var details_button := _find_button_with_text(leaderboard_screen._list_box, "ОТКРЫТЬ")
	_check(details_button != null, "leaderboard row exposes details action")
	if details_button != null:
		details_button.pressed.emit()
		await process_frame
		_check(leaderboard_screen._detail_panel.visible, "leaderboard opens run details panel")
		_check(leaderboard_screen._detail_body.text.contains("КАРТЫ:"), "run details list cards")
		_check(leaderboard_screen._detail_body.text.contains("РЕЛИКВИИ:"), "run details list relics")
		_check(leaderboard_screen._detail_seed_label.text.contains(str(int(meta.leaderboard[0].get("seed", 0)))), "run details show seed")
		leaderboard_screen.copy_seed()
		if DisplayServer.get_name() != "headless":
			_check(DisplayServer.clipboard_get() == str(int(meta.leaderboard[0].get("seed", 0))), "run details copy seed to clipboard")
		_check(leaderboard_screen._detail_status_label.text == "СКОПИРОВАНО", "run details confirm copied seed")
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
	main_menu.progress_requested.emit()
	await process_frame
	progress_screen.collection_requested.emit()
	await process_frame
	_check(collection_screen.visible, "collection opens from progress screen")
	_check(collection_screen._content.get_child_count() > 0, "collection renders cards and relics")
	_check(_contains_label_text(collection_screen._content, "ВЫБОР:"), "collection shows stats")
	main._on_collection_closed()
	await process_frame
	_check(not collection_screen.visible, "collection closes")
	progress_screen.closed.emit()
	await process_frame
	main._open_settings()
	await process_frame
	_check(settings_screen.visible, "settings screen opens from main menu")
	main._on_setting_changed("screen_shake", 50)
	_check(meta.get_setting("screen_shake") == 50, "settings change is stored in meta")
	_check(absf(main._camera_rig._shake_scale - 0.5) < 0.01, "camera shake setting applies immediately")
	main._on_setting_changed("screen_shake", 100)
	main._on_settings_closed()
	await process_frame
	_check(not settings_screen.visible, "settings screen closes")
	main_menu.new_run_requested.emit()
	await process_frame
	await process_frame
	_check(new_run_screen.visible, "new run from menu opens setup")
	new_run_screen._play_button.pressed.emit()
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
	main._open_main_menu()
	await process_frame
	_check(main_menu.visible, "pause menu reopens")
	main._handle_escape()
	await process_frame
	_check(not main_menu.visible, "escape returns from pause menu to run")
	_check(hud.visible, "escape from pause menu restores HUD")
	_check(not main._modal_open, "escape from pause menu unlocks board actions")
	main._open_workshop()
	await process_frame
	var workshop: WorkshopScreen = main.get_node("WorkshopScreen")
	_check(workshop.visible, "workshop opens from run")
	_check(workshop._upgrades_box.get_child_count() == 3, "workshop shows three upgrades")
	_check(workshop._cosmetics_box.get_child_count() > 0, "workshop renders cosmetics categories")
	main._on_workshop_closed()
	await process_frame
	_check(not workshop.visible, "workshop closes")
	_check(meta.has_saved_run(), "active run is autosaved")
	var reload_rows := main.get_grid().to_rows()
	var reload_floor: int = run_manager.get_run_state().floor_number
	var reload_turns: int = run_manager.get_turns_used()
	_check(main._load_saved_run(), "saved run reloads into the scene")
	await process_frame
	_check(main.get_grid().to_rows() == reload_rows, "reloaded run restores the board")
	_check(run_manager.get_run_state().floor_number == reload_floor, "reloaded run restores floor number")
	_check(run_manager.get_turns_used() == reload_turns, "reloaded run restores turn counter")
	_check(not main.is_resolving_animation(), "reloaded run is interactive")
	main._open_main_menu()
	await process_frame
	await process_frame
	_check(main_menu.visible, "active run can open menu for puzzle entry")
	main_menu.puzzle_requested.emit()
	await process_frame
	var puzzle_screen: PuzzleScreen = main.get_node("PuzzleScreen")
	_check(puzzle_screen.visible, "puzzle screen opens from main menu")
	_check(puzzle_screen._list_box.get_child_count() == PuzzleCatalog.all_puzzles().size(), "puzzle screen lists puzzles")
	puzzle_screen.closed.emit()
	await process_frame
	_check(not puzzle_screen.visible and main_menu.visible, "puzzle screen closes back to menu")
	main_menu.puzzle_requested.emit()
	await process_frame
	puzzle_screen.puzzle_chosen.emit(&"first_steps")
	await process_frame
	await process_frame
	_check(run_manager.get_run_state() != null and run_manager.get_run_state().is_puzzle, "puzzle starts a puzzle run")
	_check(main.get_grid().width == PuzzleCatalog.PUZZLE_SIZE.x, "puzzle loads fixed board size")
	run_manager.add_score(run_manager.get_target_score())
	run_manager.finish_turn()
	await process_frame
	await process_frame
	await process_frame
	_check(death_screen.visible, "puzzle win opens result screen")
	_check(death_screen._title_label.text.contains("ГОЛОВОЛОМКА"), "puzzle result shows puzzle title")
	_check(not death_screen._continue_endless_button.visible, "puzzle result hides endless continue")
	death_screen.menu_requested.emit()
	await process_frame
	await process_frame
	_check(main_menu.visible, "puzzle result returns to main menu")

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
	_check(_contains_label_text(shop._offers_row, "КАРТА"), "shop offer clearly marks cards")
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


func _find_button_with_text(node: Node, text: String) -> Button:
	if node is Button:
		var button: Button = node
		if button.text == text:
			return button
	for child in node.get_children():
		var found := _find_button_with_text(child, text)
		if found != null:
			return found
	return null

func _contains_label_text(node: Node, needle: String) -> bool:
	if node is Label:
		var label: Label = node
		if label.text.contains(needle):
			return true
	if node is RichTextLabel:
		var rich_label: RichTextLabel = node
		if rich_label.text.contains(needle):
			return true
	for child in node.get_children():
		if _contains_label_text(child, needle):
			return true
	return false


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
