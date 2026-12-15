extends SceneTree

const TEST_SUITES: Array[GDScript] = [
	preload("res://tests/test_build_engines.gd"),
	preload("res://tests/test_grid_manager.gd"),
	preload("res://tests/test_gravity_controller.gd"),
	preload("res://tests/test_match_three_logic.gd"),
	preload("res://tests/test_puzzle_state_validator.gd"),
	preload("res://tests/test_board_visual.gd"),
	preload("res://tests/test_run_state.gd"),
	preload("res://tests/test_run_result.gd"),
	preload("res://tests/test_reward_table.gd"),
	preload("res://tests/test_floor_generator.gd"),
	preload("res://tests/test_run_manager.gd"),
	preload("res://tests/test_event_rng.gd"),
	preload("res://tests/test_rule_shard_manager.gd"),
	preload("res://tests/test_relics.gd"),
	preload("res://tests/test_meta_progression.gd"),
	preload("res://tests/test_side_effect_manager.gd"),
	preload("res://tests/test_deck_mutation_manager.gd"),
	preload("res://tests/test_cards_deck.gd"),
	preload("res://tests/test_sfx_director.gd"),
	preload("res://tests/test_music_director.gd"),
	preload("res://tests/test_dilemmas.gd"),
]


func _initialize() -> void:
	var total_checks := 0
	var total_failures := 0
	for suite_script in TEST_SUITES:
		var suite: TestCase = suite_script.new()
		suite.run()
		total_checks += suite.check_count
		total_failures += suite.failures.size()
		var suite_name: String = suite_script.resource_path.get_file()
		if suite.failures.is_empty():
			print("PASS %s (%d checks)" % [suite_name, suite.check_count])
		else:
			print("FAIL %s (%d checks, %d failures)" % [
				suite_name,
				suite.check_count,
				suite.failures.size(),
			])
			for failure in suite.failures:
				print("  - %s" % failure)
	print("%d checks, %d failures" % [total_checks, total_failures])
	quit(1 if total_failures > 0 else 0)
