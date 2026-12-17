extends SceneTree

## Run with a graphical renderer; saves early/late combo frames in /tmp.
func _initialize() -> void:
	_run.call_deferred()

func shot(view: SubViewport, title: String, wait: float) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/combo-" + title + ".png")

func _run() -> void:
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://combo_capture.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	meta.settings["master_volume"] = 0
	var view := SubViewport.new()
	view.size = root.size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	await process_frame
	main.get_node("MainMenuScreen").new_run_requested.emit()
	main.get_node("NewRunScreen")._on_play_pressed()
	await create_timer(.8).timeout
	var groups: Array[MatchThreeLogic.MatchGroup] = []
	for row in 3:
		var group := MatchThreeLogic.MatchGroup.new()
		group.piece_type = [GridManager.PieceType.RED, GridManager.PieceType.BLUE, GridManager.PieceType.GREEN][row]
		group.cells = [Vector2i(2, 2 + row * 2), Vector2i(3, 2 + row * 2), Vector2i(4, 2 + row * 2), Vector2i(5, 2 + row * 2)]
		for cell in group.cells: main._grid.set_piece(cell, group.piece_type)
		groups.append(group)
	main._board_visual.rebuild()
	await shot(view, "before", .2)
	main._play_match_clear_fx([groups[0]], 1)
	await shot(view, "match", .12)
	await create_timer(1).timeout
	main._turn_combo_hits = 6
	main._play_combo_fx(groups, 6, 3, true, 3, 3)
	main._play_match_clear_fx([groups[1]], 6)
	await shot(view, "peak", .14)
	await shot(view, "echo", .22)
	await create_timer(1).timeout
	view.size = Vector2i(3440, 1440)
	await create_timer(.4).timeout
	main._fx.show_banner("РАДУЖНОЕ КОМБО 88!", Color.GOLD, 80)
	await shot(view, "ultrawide", .2)
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
