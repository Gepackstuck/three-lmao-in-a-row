extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://terminal_capture.save"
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
	main._grid.set_piece(Vector2i(3, 4), GridManager.PieceType.RED)
	main._grid.set_special_cell(Vector2i(3, 4), &"bomb")
	main._board_visual.rebuild()
	main._on_hover_changed(Vector2i(3, 4))
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/cabinet-terminal.png")
	main._open_modifier_guide()
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/modifier-guide.png")
	main._modifier_guide.close()
	meta.set_setting("terminal_console", 0)
	main._apply_settings()
	await create_timer(.3).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/cabinet-classic.png")
	meta.set_setting("terminal_console", 100)
	main._apply_settings()
	for size in [Vector2i(960, 540), Vector2i(3440, 1440)]:
		view.size = size
		main._on_hover_changed(Vector2i(3, 4))
		await create_timer(.5).timeout
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("/tmp/cabinet-terminal-%d.png" % size.x)
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
