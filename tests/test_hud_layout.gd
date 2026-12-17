extends SceneTree

var checks := 0
var failures: Array[String] = []
var view: SubViewport
var hud: Hud

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition: failures.append(message)

func settle() -> void:
	await create_timer(.45).timeout
	for frame in 4: await process_frame

func in_view(control: Control, context: String) -> void:
	var rect := control.get_global_rect()
	check(rect.position.x >= 0 and rect.position.y >= 0 and rect.end.x <= view.size.x + 1 and rect.end.y <= view.size.y + 1, context + str(rect))

func run() -> void:
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://hud_layout_test.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	view = SubViewport.new()
	view.size = Vector2i(1280, 720)
	root.add_child(view)
	var main: Main = load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	await process_frame
	main.get_node("MainMenuScreen").new_run_requested.emit()
	main.get_node("NewRunScreen")._on_play_pressed()
	await settle()
	hud = main.get_node("HUD")
	var state: RunState = root.get_node("RunManager").get_run_state()
	check(hud._shop_counter_label.text == "МАГАЗИН ЧЕРЕЗ 2 ЭТАЖА", "shop counter shows floors before first shop")
	hud.update_run(state, 3, 12, "ОБЫЧНЫЙ ЭТАЖ")
	check(hud._shop_counter_label.text == "МАГАЗИН: ПОСЛЕ ЭТАЖА", "shop counter shows shop after current floor")
	hud.update_run(state, 5, 12, "ОБЫЧНЫЙ ЭТАЖ")
	check(hud._shop_counter_label.text == "МАГАЗИН ЧЕРЕЗ 2 ЭТАЖА", "shop counter resets for next act")
	check(FloorGenerator.next_shop_floor(1) == 3, "shop floor after floor 1")
	check(FloorGenerator.next_shop_floor(2) == 3, "shop floor after floor 2")
	check(FloorGenerator.next_shop_floor(3) == 3, "shop floor after floor 3")
	check(FloorGenerator.next_shop_floor(4) == 4, "shop floor after floor 4")
	check(FloorGenerator.next_shop_floor(5) == 7, "shop floor after floor 5")
	check(FloorGenerator.next_shop_floor(6) == 7, "shop floor after floor 6")
	state.deck = [&"red_orb", &"red_orb", &"green_growth", &"yellow_clockwork", &"blue_glacier", &"purple_maelstrom", &"orange_avalanche", &"cursed_jackpot"]
	for relic in RelicEffects.all_relics().slice(0, 6): state.relic_ids.append(relic.id)
	main._refresh_all_hud()
	check(hud._deck_content.get_child(0).get_child_count() == 8, "all eight physical cards rendered")
	check(hud._card_copies[&"red_orb"].size() == 2, "duplicates keep independent cards")
	hud.pulse_cards([&"red_orb"])
	await settle()
	state.deck = [&"thermal_reactor", &"ice_bank", &"condenser", &"blue_ice", &"red_orb", &"purple_vortex"]
	state.sync_card_progress()
	state.card_progress[1]["ice_chips"] = 48
	state.card_progress[2]["reserve"] = 7
	main._refresh_all_hud()
	check(hud._engine_status.text.contains("+48") and hud._engine_status.text.contains("7/12"), "engine progress is visible")
	var modifiers: Array[FloorModifier] = []
	for path in ["res://resources/floor_modifiers/goal_red_30.tres", "res://resources/floor_modifiers/curse_frozen_start.tres"]:
		if ResourceLoader.exists(path): modifiers.append(load(path))
	hud.update_floor_rules(modifiers, 12, 30, 2, 3, "БОСС: КАЖДЫЙ ВТОРОЙ ХОД ПОВОРАЧИВАЕТ СТОЛ. КРАСНЫЕ ГРУППЫ НЕ ДАЮТ ОЧКОВ.")
	var camera: CameraRig = main.get_node("CameraRig")
	for size in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1440, 900), Vector2i(1920, 1080), Vector2i(3440, 1440), Vector2i(768, 1024)]:
		view.size = size
		await settle()
		in_view(hud._run_panel, "rail at %s " % size)
		in_view(hud._side_panel, "hand at %s " % size)
		in_view(hud._right_panel, "effects at %s " % size)
		var rail_rect := hud._run_panel.get_global_rect()
		var effect_rect := hud._right_panel.get_global_rect()
		check(is_equal_approx(hud._run_panel.position.y, hud._right_panel.position.y) and is_equal_approx(hud._run_panel.size.y, hud._right_panel.size.y), "right rail spans same full height as left")
		check(effect_rect.size.x > rail_rect.size.x, "right rail is wider than left")
		var last_card: Control = hud._deck_content.get_child(0).get_child(5)
		check(last_card.get_global_rect().end.x <= hud._deck_scroll.get_global_rect().end.x + 1, "all six cards fit without horizontal scrolling")
		check(not hud._right_panel.get_global_rect().intersects(hud._run_panel.get_global_rect()) and not hud._right_panel.get_global_rect().intersects(hud._side_panel.get_global_rect()), "effect rail does not intersect other panels")
		in_view(hud._rotate_button, "lever at %s " % size)
		in_view(hud._menu_button, "menu at %s " % size)
		in_view(hud._deck_dock, "controls at %s " % size)
		check(not hud._run_panel.get_global_rect().intersects(hud._side_panel.get_global_rect()), "rail and cards do not intersect")
		for aiming in [false, true]:
			camera.set_aim_mode(aiming)
			if aiming:
				hud.show_aim_preview({"score": 1200, "total_after": 2400, "target_score": 10000, "groups": [{"color_name": "КРАСНЫЕ", "cells": 5}, {"color_name": "ЗЕЛЁНЫЕ", "cells": 3}]})
			else: hud.hide_aim_preview()
			await settle()
			if aiming:
				in_view(hud._aim_panel, "forecast at %s " % size)
				check(not hud._right_panel.get_global_rect().intersects(hud._aim_panel.get_global_rect()), "effects and forecast stay separate")
			var lever = main.get_node("GravityLever")
			check(not hud._right_panel.get_global_rect().grow(12 * HudLayout.ui_scale(Vector2(size))).has_point(lever.get_knob_screen_position()), "lever remains clear of right rail")
			var area := HudLayout.board_rect(Vector2(size), aiming)
			for y in 8:
				for x in 8:
					var point := camera.camera.unproject_position(BoardVisual.cell_to_world(Vector2i(x, y), GridManager.DEFAULT_SIZE))
					check(area.has_point(point), "unobscured cell %s at %s / aiming %s: %s vs %s" % [Vector2i(x,y), size, aiming, point, area])
		camera.set_aim_mode(false)
		hud.hide_aim_preview()
	state.endless = true
	hud.update_run(state, 1234, 12, "БОСС: ОЧЕНЬ ДЛИННОЕ НАЗВАНИЕ БОССА", true)
	await settle()
	in_view(hud._run_panel, "endless rail remains bounded ")
	check(hud._act_label.text == "БЕСКОН.", "endless state stays visible in header")
	# Explicit resource states and large values: no information hidden in a tooltip alone.
	hud.update_score(1250000, 2000000)
	check(hud._remaining_label.text.contains("750 000"), "remaining target shown")
	hud.update_score(2000000, 2000000)
	check(hud._remaining_label.text == "ЦЕЛЬ ВЫПОЛНЕНА", "completed target shown")
	hud.update_turns(3,4)
	check(hud._turns_label.text == "1 / 4", "remaining turns shown")
	hud.update_gravity(GravityController.Direction.DOWN, 3, 5, false, 0, 0, 1)
	check(hud._charges_label.text.contains("3 / 5") and hud._rotate_button.disabled and hud._rotate_button.text == "РЫЧАГ ИСПОЛЬЗОВАН", "charges differ from floor uses")
	hud.update_gravity(GravityController.Direction.DOWN, 0, 5, false, 1, 1, 1)
	check(not hud._rotate_button.disabled and hud._lever_status_label.text.contains("БЕСПЛАТНО"), "free lever available with no charge")
	hud.update_gravity(GravityController.Direction.DOWN, 0, 5, false, 0, 1, 1)
	check(hud._rotate_button.disabled and hud._rotate_button.text == "НЕТ ЗАРЯДОВ", "no-charge state explained")
	hud.update_gravity(GravityController.Direction.DOWN, 3, 5, true)
	check(hud._rotate_button.disabled and hud._rotate_button.text == "ИДЁТ КАСКАД", "resolving state explained")
	# Stress the longest rail: six engines, all relics, small viewport.
	view.size = Vector2i(960, 540)
	state.deck = [&"thermal_reactor", &"thermal_reactor", &"ice_bank", &"ice_bank", &"condenser", &"condenser"]
	state.relic_ids.clear()
	for relic in RelicEffects.all_relics(): state.relic_ids.append(relic.id)
	main._refresh_all_hud()
	await settle()
	in_view(hud._right_panel, "six engines and all relics remain bounded ")
	check(hud._right_panel.size.y <= hud._surface.size.y - 32 + 1, "engine and relic lists never grow rail beyond viewport")
	# Repeated activations replace the existing badge; rebuilding the hand is safe.
	hud.show_card_bonus(&"ice_bank", "+20 СИЛЫ")
	hud.show_card_bonus(&"ice_bank", "+22 СИЛЫ")
	var bank: CardView = hud._card_copies[&"ice_bank"][0]
	check(bank.get_node("Activation/Value").text == "+22 СИЛЫ", "source feedback shows the latest real bonus")
	check(bank.get_node_or_null("ActivationGlow") != null, "activation highlights its source")
	hud.show_relic_bonus(&"gold_magnet", "+25% ЗОЛОТА")
	check(hud._relic_rows[&"gold_magnet"].get_node("Activation/Value").text == "+25% ЗОЛОТА", "relic reward is visible on the relic")
	state.deck = [&"red_orb"]
	main._refresh_all_hud()
	await settle()
	check(hud._feedback_tweens.is_empty(), "rebuilding cards clears active feedback tweens")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path): DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	print("HUD: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures: print("FAIL ", failure)
	quit(0 if failures.is_empty() else 1)
