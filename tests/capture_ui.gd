extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://capture_ui_test.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	var view := SubViewport.new()
	view.size = Vector2i(1440, 900)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1440, 900)
	await create_timer(2.0).timeout
	main.get_node("MainMenuScreen").new_run_requested.emit()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/3row-setup.png")
	var setup: NewRunScreen = main.get_node("NewRunScreen")
	print("SETUP ", setup._panel.get_global_rect(), " min ", setup._panel.get_combined_minimum_size())
	setup._play_button.pressed.emit()
	await create_timer(1.0).timeout
	main.get_node("TutorialScreen").close()
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/3row-game.png")
	var hud: Hud = main.get_node("HUD")
	for card in hud._card_rows.values():
		card.flip()
		break
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/3row-flip.png")
	for card in hud._card_rows.values():
		if card._flipped: card.flip()
	var state = root.get_node("RunManager").get_run_state()
	state.add_gold(100)
	main._open_shop()
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/3row-shop.png")
	main.get_node("ShopScreen").hide_screen()
	main._open_route_screen()
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/3row-route.png")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
