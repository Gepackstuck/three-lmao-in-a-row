extends SceneTree

var checks := 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://engines_integration.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.get_node("MainMenuScreen").new_run_requested.emit()
	main.get_node("NewRunScreen")._on_play_pressed()
	await process_frame
	var manager = root.get_node("RunManager")
	var state: RunState = manager.get_run_state()
	manager.target_score = 1000000000
	state.deck = [&"thermal_reactor", &"ice_bank", &"condenser", &"blue_ice", &"red_orb", &"purple_vortex"]
	state.sync_card_progress()
	state.card_progress[1]["ice_chips"] = 24
	state.card_progress[2]["reserve"] = 8
	var grid := main.get_grid()
	for y in grid.height:
		for x in grid.width:
			grid.set_piece(Vector2i(x, y), (x + 2 * y) % 6)
	grid.set_piece(Vector2i(0, 0), GridManager.PieceType.BLUE)
	grid.set_piece(Vector2i(1, 0), GridManager.PieceType.BLUE)
	grid.set_piece(Vector2i(2, 0), GridManager.PieceType.RED)
	grid.set_piece(Vector2i(3, 0), GridManager.PieceType.BLUE)
	grid.freeze_cell(Vector2i(0, 0), 2)
	grid.freeze_cell(Vector2i(1, 0), 2)
	main._board_visual.rebuild()
	main._refresh_all_hud()
	var before := state.to_dict()
	var rng_before := main._event_rng.get_rng().state
	var grid_before := grid.capture_state()
	var preview := main._preview_swap_score(Vector2i(2, 0), Vector2i(3, 0))
	check(int(preview.get("score", 0)) > 30, "forecast includes actual card engine contributions")
	check(state.to_dict() == before, "forecast cannot deposit ice or spend real charge")
	check(rng_before == main._event_rng.get_rng().state, "forecast cannot advance gameplay RNG")
	check(grid.capture_state() == grid_before, "forecast cannot mutate the board")
	await main._attempt_swap(Vector2i(2, 0), Vector2i(3, 0))
	check(int(state.card_progress[1]["ice_chips"]) >= 28, "real swap deposits broken ice")
	check(int(state.card_progress[2].get("discharges", 0)) == 0, "regular swap never spends condenser")
	main._request_undo()
	check(state.to_dict() == before, "real undo restores bank, charge and engine history")
	check(grid.capture_state() == grid_before, "real undo restores frozen cells")
	main._lever_uses_left = 0
	await main._on_rotate_gravity_requested()
	check(int(state.card_progress[2]["reserve"]) == 8, "blocked lever does not spend reserve")
	main._lever_uses_left = 1
	await main._on_rotate_gravity_requested()
	check(int(state.card_progress[2].get("spent_total", 0)) == 8, "allowed lever spends exactly original reserve")
	check(int(state.card_progress[2].get("discharges", 0)) == 1, "one permitted lever is one discharge")
	check(main._lever_uses_left == 0, "discharge grants no extra lever")
	check(state.discharge_multiplier == 1.0, "turn completion clears active discharge before saving")
	main._request_undo()
	check(state.to_dict() == before, "undo of lever restores the entire engine state")
	main._hud.set_score_numbers(340, 24.15)
	check(main._hud._mult_label.text == "24.15", "HUD preserves fractional multiplier")
	main.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	print("ENGINE INTEGRATION: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures: print("FAIL ", failure)
	quit(0 if failures.is_empty() else 1)
