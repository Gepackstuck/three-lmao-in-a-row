extends SceneTree

var checks := 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://terminal_guide_test.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	var view := SubViewport.new()
	view.size = Vector2i(1440, 900)
	root.add_child(view)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	await process_frame
	main.get_node("MainMenuScreen").new_run_requested.emit()
	main.get_node("NewRunScreen")._on_play_pressed()
	await create_timer(.8).timeout
	var hud: Hud = main._hud
	var cabinet = main._machine_cabinet
	check(cabinet.terminal_enabled and hud.terminal_enabled, "3D terminal enabled by default")
	check(cabinet._terminal.find_child("PhosphorScreen", true, false) is MeshInstance3D, "terminal is a physical mesh on the cabinet")
	check(cabinet._terminal.find_child("ScreenGlass", true, false) is MeshInstance3D, "screen has its own glass surface")
	check(cabinet._classic_controls.size() >= 9, "original hardware preserved, including unnamed GLB key copies")
	for control in cabinet._classic_controls:
		check(not control.visible, "old hardware is hidden behind the terminal console")
	var score_text := hud._formula_label.text
	hud.show_status_info("БОМБА: ВЗРЫВ 3×3 / +40 ОЧКОВ")
	check(hud.terminal_text.contains("БОМБА"), "cell analysis goes to the cabinet")
	check(cabinet._terminal.message.text == hud.terminal_text, "3D display receives the real HUD text")
	check(hud._formula_label.text == score_text, "hover no longer replaces the score formula")
	hud.show_score_preview(123)
	hud.show_status_info("ИНЕЙ")
	check(hud.terminal_text.contains("123") and not hud.terminal_text.contains("ИНЕЙ"), "swap forecast takes priority over hover")
	hud.hide_score_preview()
	hud.show_turn_summary(456, 3, 5)
	check(hud.terminal_text.contains("456") and hud.terminal_text.contains("ВОЛН: 3"), "idle terminal shows last turn totals")
	hud.show_status_info("ЗОЛОТО")
	hud.hide_status_info()
	check(hud.terminal_text.contains("456"), "leaving a cell restores last turn summary")
	hud.update_score(120, 420)
	hud.update_turns(2, 6)
	check(hud.terminal_detail.contains("300") and hud.terminal_detail.contains("ХОДОВ: 4"), "telemetry uses live target and turns")
	hud.update_gravity(GravityController.Direction.DOWN, 0, 3, false, 1, 1, 1)
	check(hud.terminal_detail.contains("БЕСПЛАТНО"), "free rotation is reported as available")
	hud.update_gravity(GravityController.Direction.DOWN, 3, 3, false, 0, 0, 1)
	check(hud.terminal_detail.contains("ИСПОЛЬЗОВАН"), "floor lever limit takes priority over charge count")
	var snapshot := main._grid.capture_state()
	var inspect_cell := Vector2i(0, 0)
	main._grid.set_special_cell(inspect_cell, &"gold")
	main._grid.freeze_cell(inspect_cell, 2)
	main._grid.block_cell(inspect_cell, 2)
	var previous_banned := main._floor_banned_color
	main._floor_banned_color = main._grid.get_piece(inspect_cell)
	main._on_hover_changed(inspect_cell)
	await process_frame
	await process_frame
	check(hud.terminal_text.contains("ЗАМОК") and hud.terminal_text.contains("ЗОЛОТ") and hud.terminal_text.contains("ИНЕЙ") and hud.terminal_text.contains("ШТРАФ"), "all combined cell effects are explained: " + hud.terminal_text)
	check(cabinet._terminal.telemetry.get_global_rect().end.y <= cabinet._terminal.viewport.size.y, "combined explanations fit without clipping telemetry")
	main._floor_banned_color = previous_banned
	main._grid.restore_state(snapshot)
	var f1 := InputEventKey.new()
	f1.physical_keycode = KEY_F1
	f1.pressed = true
	main._unhandled_input(f1)
	await process_frame
	check(main._modifier_guide.visible and not main._can_player_act(), "F1 opens the guide and blocks gameplay")
	check(main._modifier_guide.previews.size() == 8, "guide includes every modifier and a combined example")
	for preview in main._modifier_guide.previews:
		check(preview.find_child("Piece", true, false) is PieceVisual, "guide renders a genuine piece model")
	for size in [Vector2i(960, 540), Vector2i(1440, 900), Vector2i(3440, 1440)]:
		view.size = size
		await create_timer(.15).timeout
		await process_frame
		var rect: Rect2 = main._modifier_guide._panel.get_global_rect()
		check(rect.position.x >= 0 and rect.position.y >= 0 and rect.end.x <= size.x + 1 and rect.end.y <= size.y + 1, "guide fits %s: %s" % [size, rect])
	main._modifier_guide.close()
	# Check the actual projected mesh, including the back edge under the board lip.
	var screen: MeshInstance3D = cabinet._terminal.find_child("PhosphorScreen", true, false)
	for size in [Vector2i(960, 540), Vector2i(1440, 900), Vector2i(3440, 1440)]:
		view.size = size
		await create_timer(.2).timeout
		var camera: Camera3D = main._camera_rig.camera
		for orbit in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			main._camera_rig._pointer_offset = orbit
			main._camera_rig._process(0.0)
			var screen_top := INF
			for x in [-3.35, 3.35]:
				for z in [-.56, .56]:
					var point := camera.unproject_position(screen.to_global(Vector3(x, 0, z)))
					screen_top = minf(screen_top, point.y)
					check(Rect2(Vector2.ZERO, Vector2(size)).has_point(point), "entire screen fits %s with orbit %s" % [size, orbit])
			var board_bottom := -INF
			for x in [-4.6, 4.6]:
				board_bottom = maxf(board_bottom, camera.unproject_position(Vector3(x, .12, -4.7)).y)
			check(screen_top > board_bottom + 2.0, "screen clears board lip at %s with orbit %s: top=%f lip=%f" % [size, orbit, screen_top, board_bottom])
	main._open_modifier_guide()
	main._handle_escape()
	check(not main._modifier_guide.visible and main._can_player_act(), "Escape returns to the same active floor")
	hud.reset_score_numbers()
	check(not hud.terminal_text.contains("456"), "new floor clears the previous turn summary")
	meta.set_setting("terminal_console", 0)
	main._apply_settings()
	check(not cabinet._terminal_console.visible and not hud.terminal_enabled, "Classic restores the old console")
	for control in cabinet._classic_controls:
		check(control.visible, "Classic restores every original control")
	hud.show_status_info("ИНЕЙ: +20 ОЧКОВ")
	check(hud._formula_label.text.contains("ИНЕЙ"), "Classic retains left-hand hover hints")
	meta.set_setting("terminal_console", 100)
	main._apply_settings()
	check(not hud._formula_label.text.contains("ИНЕЙ"), "switching back removes hover from the left rail")
	print("TERMINAL / GUIDE: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures: print("FAIL: ", failure)
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit(0 if failures.is_empty() else 1)
