extends SceneTree

var failures: Array[String] = []
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://cascade_presentation_test.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(not main.get_node("ArcadeCabinet").visible, "cabinet hidden in title menu")
	check(not main._board_visual.visible, "board hidden in title menu")
	main.get_node("MainMenuScreen").new_run_requested.emit()
	main.get_node("NewRunScreen")._on_play_pressed()
	await process_frame
	check(main._board_visual.visible, "board restored when playing")
	check(main._hud._heat_materials.size() == 2, "resonance is limited to score counters")
	check(main._hud._deck_dock.get_child_count() == 1, "move hint button removed")
	var grid := main.get_grid()
	for y in grid.height:
		for x in grid.width:
			grid.set_piece(Vector2i(x, y), GridManager.EMPTY)
			grid.set_piece(Vector2i(x, y), (x + 2 * y) % 6)
	for x in 3:
		grid.set_piece(Vector2i(x, 0), GridManager.PieceType.RED)
		grid.set_piece(Vector2i(x + 2, 2), GridManager.PieceType.BLUE)
		grid.set_piece(Vector2i(x + 4, 4), GridManager.PieceType.GREEN)
	main._run_state.deck.clear()
	main._deck.banned_color = -1
	main._deck.min_group_size = 3
	main._color_goal_target = 0
	main._board_visual.rebuild()
	var matches := MatchThreeLogic.find_matches(grid)
	var colors: Array[int] = []
	var expected_sizes: Array[int] = []
	var remaining := grid.width * grid.height
	for group in matches:
		if colors.has(group.piece_type): continue
		colors.append(group.piece_type)
		var cells: Dictionary = {}
		for candidate in matches:
			if candidate.piece_type == group.piece_type:
				for cell in candidate.cells: cells[cell] = true
		remaining -= cells.size()
		expected_sizes.append(remaining)
	check(colors.size() >= 3, "fixture contains at least three simultaneous colours")
	var observed: Array[int] = []
	var scored_during_animation := false
	var manager = root.get_node("RunManager")
	manager.score_changed.connect(func(_score: int, _target: int) -> void:
		if main._board_visual.is_piece_animation_pending():
			scored_during_animation = true
		var live := main._board_visual._piece_nodes.size()
		if live < grid.width * grid.height and (observed.is_empty() or observed.back() != live):
			observed.append(live)
	)
	main._reset_turn_combo()
	main._set_resolving(true)
	await main._resolve_board_cascades()
	check(observed.slice(0, expected_sizes.size()) == expected_sizes, "each colour clears and scores before the next colour: %s vs %s" % [observed, expected_sizes])
	check(not scored_during_animation, "next cascade wave scores only after falling pieces have settled")
	check(not main._board_visual.is_piece_animation_pending(), "piece animations are idle after cascade resolves")
	check(MatchThreeLogic.find_matches(grid).is_empty(), "cascade settles")
	check(main._board_visual._piece_nodes.size() == grid.width * grid.height, "visuals refill after all colour waves")
	main._record_turn_score()
	check(main._hud._formula_label.text.begins_with("ЗА ХОД: +"), "HUD displays whole turn total")
	main._set_resolving(false)
	main._open_main_menu()
	check(not main.get_node("ArcadeCabinet").visible, "cabinet hidden again on pause")
	main._on_menu_continue()
	check(main._board_visual.visible, "board restored after pause")
	# Long chains stay bounded and reuse one banner instead of covering the field.
	for index in 80:
		main._fx.spawn_impact(Vector3.ZERO, Color.WHITE)
		main._fx.show_banner("ЦЕПОЧКА %d" % index)
	check(main._fx._impact_count <= 18, "impact budget caps a burst of simultaneous effects")
	check(main._fx._banner.text == "ЦЕПОЧКА 79", "latest combo replaces earlier banners")
	await create_timer(.5).timeout
	check(main._fx._impact_count == 0, "short impacts release their budget")
	main._fx.set_intensity(0)
	main._fx.spawn_impact(Vector3.ZERO, Color.WHITE)
	check(main._fx._impact_count == 0, "disabled effects produce no impacts")
	main.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	print("CASCADE PRESENTATION: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures: print("  - ", failure)
	quit(0 if failures.is_empty() else 1)
