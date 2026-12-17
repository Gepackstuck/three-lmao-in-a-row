extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://modifiers_capture.save"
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
	var initial_rows := main._grid.to_rows()
	main._grid.from_rows(initial_rows)
	for y in 8:
		for x in 6:
			var cell := Vector2i(x + 1, y)
			main._grid.set_piece(cell, x)
			if y >= 1 and y <= 4:
				main._grid.set_special_cell(cell, GridManager.SPECIAL_KINDS[y - 1])
			elif y == 5:
				main._grid.block_cell(cell, 3)
			elif y == 6:
				main._grid.freeze_cell(cell, 3)
				if x < 4:
					main._grid.set_special_cell(cell, GridManager.SPECIAL_KINDS[x])
				if x == 4 or x == 0:
					main._grid.block_cell(cell, 3)
	main._board_visual.rebuild()
	main._board_visual.set_floor_visual_state(GridManager.PieceType.PURPLE)
	await create_timer(.5).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/cell-modifiers.png")
	# A normal-density board checks whether the modifiers compete with matching.
	main._grid.from_rows(initial_rows)
	for i in 4:
		var cell := Vector2i(1 + i * 2, 2 + i % 2 * 2)
		main._grid.set_piece(cell, i)
		main._grid.set_special_cell(cell, GridManager.SPECIAL_KINDS[i])
	main._grid.block_cell(Vector2i(2, 5), 3)
	main._grid.freeze_cell(Vector2i(4, 5), 3)
	main._grid.set_piece(Vector2i(4, 5), GridManager.PieceType.RED)
	main._grid.set_special_cell(Vector2i(4, 5), &"gold")
	main._board_visual.rebuild()
	main._board_visual.set_floor_visual_state()
	await create_timer(.3).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/cell-modifiers-mixed.png")
	main._board_visual.set_table_yaw(PI * .5)
	await create_timer(.3).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/cell-modifiers-rotated.png")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
