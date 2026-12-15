extends SceneTree

const RunManagerScript := preload("res://scripts/run/run_manager.gd")

var checks := 0
var failures: Array[String] = []

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var meta = root.get_node("MetaProgression")
	meta.save_path = "user://pre_boss_shop_test.save"
	meta.reset_meta()
	meta.tutorial_seen = true
	var main: Main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.get_node("MainMenuScreen").new_run_requested.emit()
	main.get_node("NewRunScreen")._on_play_pressed()
	await process_frame
	var manager = root.get_node("RunManager")
	var state: RunState = manager.get_run_state()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	state.add_gold(50)
	manager._phase = RunManagerScript.RunPhase.IDLE
	state.floor_number = 11
	manager._advance_floor_internal(1, int(FloorData.FloorType.NORMAL))
	await process_frame
	await process_frame
	check(state.floor_number == 11, "test reaches floor 11")
	manager.add_score(manager.get_target_score())
	manager.finish_turn()
	await process_frame
	await process_frame
	await process_frame
	await process_frame
	var shop: ShopScreen = main.get_node("ShopScreen")
	var route: RouteScreen = main.get_node("RouteScreen")
	check(shop.visible, "clearing floor 11 opens the pre-boss shop")
	check(not route.visible, "pre-boss shop replaces the empty single-door route")
	check(shop._title_label.text.contains("ПЕРЕД БОССОМ"), "pre-boss shop title explains the stop")
	check(shop._continue_button.text == "К БОССУ", "pre-boss shop leads to the boss")
	check(manager.get_phase() == RunManagerScript.RunPhase.REWARD_PICK, "pre-boss shop keeps reward phase for purchases")
	var saved: Dictionary = manager.capture_snapshot()
	check(int(saved.get("floor", {}).get("floor_number", 0)) == 11, "autosave stays on floor 11 during pre-boss shop")
	check(main._is_pre_boss_shop_floor(), "pre-boss floor helper recognizes the stop")
	check(not main._shop_offers.is_empty(), "pre-boss shop has offers")
	check(main._shop_reroll_cost() == 0, "base deck first reroll is free")
	main._on_shop_reroll_requested()
	check(main._shop_reroll_cost() == 7, "paid rerolls rise in price")
	var gold_before_reroll: int = state.gold
	main._on_shop_reroll_requested()
	check(state.gold == gold_before_reroll - 7, "second paid reroll charges the raised price")
	check(main._shop_reroll_cost() == 9, "reroll price keeps growing within the shop")
	main._on_shop_continue_requested()
	await process_frame
	await process_frame
	check(state.floor_number == 12, "leaving pre-boss shop starts floor 12")
	check(manager.get_current_floor().floor_type == FloorData.FloorType.BOSS, "floor 12 is the final boss")
	check(not shop.visible, "pre-boss shop closes after continuing")
	main._floor_boss_mechanic = BossCatalog.MECHANIC_GRAVITY_SHIFT
	main._floor_boss_param = 2
	manager.turns_used = 2
	var dir_before: int = main._gravity.current_dir
	var expected_dir := (dir_before + 1) % 4
	var expected_yaw := BoardVisual.table_yaw_for_gravity(expected_dir)
	var started := Time.get_ticks_msec()
	await main._apply_boss_turn_effect()
	var elapsed := Time.get_ticks_msec() - started
	check(main._gravity.current_dir != dir_before, "Carnival King changes gravity direction")
	check(is_equal_approx(main._board_visual.rotation.y, expected_yaw), "Carnival King finishes rotating the table to the new gravity")
	check(elapsed >= 900, "Carnival King gravity shift is animated for at least a second")
	main.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	print("PRE-BOSS SHOP: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("FAIL ", failure)
	quit(0 if failures.is_empty() else 1)
