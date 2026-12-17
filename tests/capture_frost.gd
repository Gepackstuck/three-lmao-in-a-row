extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://frost_capture.save"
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
	for y in [2, 3, 5]:
		for x in 6:
			var cell := Vector2i(x + 1, y)
			main._grid.set_piece(cell, x)
			main._grid.clear_special_cell(cell)
			if y < 5:
				main._grid.freeze_cell(cell, 2)
	main._board_visual.rebuild()
	await create_timer(.5).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/frost-0362.png")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
