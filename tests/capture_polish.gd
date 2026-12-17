extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func shot(view: SubViewport, title: String, wait: float = .65) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/polish-" + title + ".png")

func _run() -> void:
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://polish_capture.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	meta.settings["master_volume"] = 0
	var view := SubViewport.new()
	view.size = Vector2i(1440, 900)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	await process_frame
	main.get_node("MainMenuScreen").new_run_requested.emit()
	main.get_node("NewRunScreen")._on_play_pressed()
	await create_timer(.8).timeout
	var state := main._run_state
	state.deck = [&"red_orb", &"blue_ice", &"green_growth", &"yellow_spark", &"purple_surge", &"orange_slam"]
	state.relic_ids = [&"yellow_glow", &"orange_spark", &"gold_magnet", &"iron_ingot"]
	main._refresh_all_hud()
	for x in main._grid.width:
		main._grid.freeze_cell(Vector2i(x, 2), 100)
	main._board_visual.refresh_status_markers()
	await shot(view, "frost")
	main._hud.show_card_bonus(&"red_orb", "+2 МНОЖ.")
	main._hud.show_relic_bonus(&"yellow_glow", "+15 СИЛЫ")
	await shot(view, "feedback", .18)
	main._route_screen.show_options(RouteOption.generate_options(12, 10), 3, 9, 12)
	await shot(view, "route")
	main._route_screen.hide_screen()
	state.floors_cleared = 12
	state.run_score = 33072
	state.gold = 43
	var result := RunResult.new(state, true)
	result.is_new_best_score = true
	result.leaderboard_rank = 1
	main._death_screen.show_result(result)
	await shot(view, "victory")
	main._death_screen.hide_screen()
	var match_group := MatchThreeLogic.MatchGroup.new()
	match_group.piece_type = GridManager.PieceType.RED
	match_group.tier = MatchThreeLogic.Tier.ENHANCED
	match_group.cells = [Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4)]
	for cell in match_group.cells: main._grid.set_piece(cell, GridManager.PieceType.RED)
	main._board_visual.rebuild()
	main._play_match_clear_fx([match_group], 5)
	main._fx.spawn_cascade_wave(Vector3.ZERO, 5, Color(.6, .9, 1))
	main._fx.show_banner("ЦЕПОЧКА 5", UiStyle.COLOR_YELLOW, 44)
	await shot(view, "impact", .12)
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
