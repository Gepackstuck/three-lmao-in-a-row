extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func shot(view: SubViewport, name: String) -> void:
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/cascade-" + name + ".png")

func _run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1440, 900)
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://overhaul_capture.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	meta.settings["master_volume"] = 0
	var view := SubViewport.new()
	view.size = Vector2i(1440, 900)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	var music: MusicDirector = main._music
	music.set_window_inactive(false)
	var playing := music._players[music._active_player]
	if not playing.playing: playing.play()
	var user_volume := playing.volume_db
	music.set_window_inactive(true)
	if not playing.stream_paused:
		push_error("Music failed to pause on focus loss")
		quit(1)
		return
	music.set_window_inactive(false)
	if playing.stream_paused or playing.volume_db != user_volume:
		push_error("Music failed to resume without changing volume")
		quit(1)
		return
	music.set_window_inactive(true)
	music._start_state("boss", false)
	if not music._players[music._active_player].stream_paused:
		push_error("New music state plays while in background")
		quit(1)
		return
	print("PASS real audio focus: pause / resume / background state change")
	await shot(view, "menu")
	main.get_node("MainMenuScreen").new_run_requested.emit()
	var setup: NewRunScreen = main.get_node("NewRunScreen")
	setup._seed_enabled = true
	setup._seed_edit.text = "1320702461"
	setup._on_play_pressed()
	await create_timer(0.7).timeout
	var state: RunState = root.get_node("RunManager").get_run_state()
	state.deck = [&"red_orb", &"blue_ice", &"green_forest", &"glass_edge", &"green_growth", &"red_mirror"]
	main._refresh_all_hud()
	var hud: Hud = main.get_node("HUD")
	hud.set_score_numbers(340, 21)
	hud.set_combo_heat(8, 12)
	hud.show_turn_summary(7140, 8, 12)
	await shot(view, "hud")
	var card: CardView = hud._card_copies[&"green_forest"][0]
	card.flip()
	await shot(view, "card")
	main._open_shop()
	await shot(view, "shop")
	main._shop_screen.hide_screen()
	main._modal_open = false
	main._open_main_menu()
	await shot(view, "pause")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
