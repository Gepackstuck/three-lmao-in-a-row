extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func shot(view: SubViewport, name: String) -> void:
	await create_timer(0.7).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/cascade-engines-" + name + ".png")

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://engines_capture.save"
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
	await create_timer(0.5).timeout
	var state: RunState = root.get_node("RunManager").get_run_state()
	state.deck = [&"red_orb", &"blue_ice", &"green_forest", &"glass_edge", &"green_growth", &"red_mirror"]
	main._refresh_all_hud()
	await shot(view, "six-cards")
	state.deck = [&"thermal_reactor", &"ice_bank", &"condenser", &"blue_ice", &"purple_vortex", &"orange_barrel"]
	state.sync_card_progress()
	state.card_progress[1]["ice_chips"] = 96
	state.card_progress[2]["reserve"] = 9
	main._refresh_all_hud()
	main._hud.set_score_numbers(340, 24.15)
	await shot(view, "build")
	main._hud._card_copies[&"thermal_reactor"][0].flip()
	main._hud._card_copies[&"ice_bank"][0].flip()
	main._hud._card_copies[&"condenser"][0].flip()
	await shot(view, "descriptions")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
