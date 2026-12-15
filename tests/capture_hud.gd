extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func capture(view: SubViewport, name: String) -> void:
	await create_timer(.6).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/" + name + ".png")

func run() -> void:
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://hud_capture_test.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	var view := SubViewport.new()
	view.size = Vector2i(1280,720)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	await create_timer(.7).timeout
	main.get_node("MainMenuScreen").new_run_requested.emit()
	var setup: NewRunScreen = main.get_node("NewRunScreen")
	setup._seed_enabled = true
	setup._seed_edit.text = "12345"
	setup._on_play_pressed()
	await create_timer(.7).timeout
	var hud: Hud = main.get_node("HUD")
	await capture(view, "hud-starter-1280")
	var state: RunState = root.get_node("RunManager").get_run_state()
	state.deck = [&"red_orb", &"red_orb", &"green_growth", &"yellow_clockwork", &"blue_glacier", &"purple_maelstrom", &"orange_avalanche", &"cursed_jackpot"]
	for relic in RelicEffects.all_relics().slice(0,6): state.relic_ids.append(relic.id)
	state.gold = 44
	state.run_score = 12850
	state.ascension_level = 3
	hud.update_deck(state.deck, state.relic_ids)
	hud.update_run(state, 7, 12, "ЭЛИТА")
	hud.update_score(1350, 2400)
	hud.update_turns(2, 6)
	hud.show_formula(90, 15, 1350, 3)
	var modifiers: Array[FloorModifier] = [load("res://resources/floor_modifiers/goal_red_30.tres"),load("res://resources/floor_modifiers/curse_frozen_start.tres")]
	hud.update_floor_rules(modifiers, 12, 30)
	await capture(view, "hud-full-1280")
	view.size = Vector2i(1440,900)
	await capture(view, "hud-full-1440")
	main.get_node("CameraRig").set_aim_mode(true)
	hud.show_aim_preview({"score": 540,"total_after":1890,"target_score":2400,"groups":[{"color":0,"color_name":"КРАСНЫЕ","cells":4},{"color":2,"color_name":"ЗЕЛЁНЫЕ","cells":3}]})
	await capture(view, "hud-forecast-1440")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
