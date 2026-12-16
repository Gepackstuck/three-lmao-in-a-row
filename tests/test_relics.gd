extends TestCase

const RunManagerScript := preload("res://scripts/run/run_manager.gd")


func test_relic_catalog_is_complete() -> void:
	var relics := RelicEffects.all_relics()
	assert_equal(relics.size(), 24)
	var ids: Array[StringName] = []
	var types: Array[RelicResource.EffectType] = []
	for relic in relics:
		assert_false(relic.id == &"")
		assert_false(relic.display_name.is_empty())
		assert_true(relic.rarity >= 1 and relic.rarity <= 3)
		assert_false(ids.has(relic.id))
		ids.append(relic.id)
		if not types.has(relic.effect_type):
			types.append(relic.effect_type)
	assert_equal(types.size(), RelicResource.EffectType.size())
	assert_true(RelicEffects.get_relic(&"charge_core") != null)
	assert_equal(RelicEffects.get_relic(&"missing_relic"), null)
	assert_false(RelicEffects.apply_acquire(&"missing_relic", RunState.new()))


func test_acquire_effects_for_charge_core_and_stone_heart() -> void:
	var state := RunState.new()
	state.hp = 10
	assert_true(RelicEffects.apply_acquire(&"charge_core", state))
	assert_equal(state.max_gravity_charges, 4)
	assert_equal(state.gravity_charges, 4)
	assert_true(state.add_relic(&"stone_heart"))
	assert_true(RelicEffects.apply_acquire(&"stone_heart", state))
	assert_equal(state.max_hp, 30)
	assert_equal(state.hp, 10)
	assert_equal(RelicEffects.global_mult_bonus(state), 0)
	assert_equal(RelicEffects.global_mult_bonus(state, 2), 1)
	assert_true(state.add_relic(&"free_lever"))
	assert_true(RelicEffects.apply_acquire(&"free_lever", state))
	assert_true(RelicEffects.has_free_rotation(state))
	assert_equal(RelicEffects.free_rotations_per_floor(state), RelicEffects.FREE_ROTATIONS_PER_FLOOR)
	assert_false(RelicEffects.apply_acquire(&"charge_core", null))


func test_workshop_shop_discount_reduces_prices() -> void:
	var manager = RunManagerScript.new()
	manager.start_run(909, {"shop_discount_percent": 15})
	var state: RunState = manager.get_run_state()
	assert_equal(state.shop_discount_percent, 15)
	assert_true(is_equal_approx(RelicEffects.shop_discount_multiplier(state), 0.85))
	state.add_relic(&"haggler")
	assert_true(is_equal_approx(RelicEffects.shop_discount_multiplier(state), 0.65))
	var restored := RunState.from_dict(state.to_dict())
	assert_equal(restored.shop_discount_percent, 15)
	manager.free()


func test_passive_relic_queries() -> void:
	var state := RunState.new()
	assert_false(RelicEffects.has_free_rotation(state))
	assert_equal(RelicEffects.free_rotations_per_floor(state), 0)
	assert_equal(RelicEffects.gold_multiplier(state), 1.0)
	assert_equal(RelicEffects.boosted_gold(state, 100), 100)
	assert_false(RelicEffects.is_color_doubled(state, GridManager.PieceType.RED))
	assert_false(RelicEffects.is_rainbow_bridge_doubled(state))
	assert_equal(RelicEffects.cascade_charge_bonus(state), 0)
	assert_equal(RelicEffects.global_mult_bonus(state), 0)
	state.add_relic(&"stone_heart")
	state.add_relic(&"gold_magnet")
	state.add_relic(&"red_lens")
	state.add_relic(&"rainbow_prism")
	state.add_relic(&"echo_cascade")
	assert_equal(RelicEffects.gold_multiplier(state), 1.25)
	assert_equal(RelicEffects.boosted_gold(state, 100), 125)
	assert_equal(RelicEffects.boosted_gold(state, 0), 0)
	assert_true(RelicEffects.is_color_doubled(state, GridManager.PieceType.RED))
	assert_false(RelicEffects.is_color_doubled(state, GridManager.PieceType.BLUE))
	assert_true(RelicEffects.is_rainbow_bridge_doubled(state))
	assert_equal(RelicEffects.cascade_charge_bonus(state), 1)
	assert_equal(RelicEffects.global_mult_bonus(state), 0)
	assert_equal(RelicEffects.global_mult_bonus(state, 2), 1)
	state.add_relic(&"red_pulse")
	state.add_relic(&"yellow_glow")
	state.add_relic(&"iron_ingot")
	assert_equal(RelicEffects.color_mult_bonus(state, GridManager.PieceType.RED, 3), 0)
	assert_equal(RelicEffects.color_mult_bonus(state, GridManager.PieceType.RED, 4), 1)
	assert_equal(RelicEffects.color_chips_bonus(state, GridManager.PieceType.YELLOW, 3), 0)
	assert_equal(RelicEffects.color_chips_bonus(state, GridManager.PieceType.YELLOW, 4), 15)
	assert_equal(RelicEffects.flat_chips_bonus(state, 1), 0)
	assert_equal(RelicEffects.flat_chips_bonus(state, 2), 15)


func test_overtime_grants_extra_turn_on_odd_floors_only() -> void:
	var state := RunState.new()
	state.add_relic(&"overtime")
	state.floor_number = 1
	assert_equal(RelicEffects.extra_turns_per_floor(state), 1)
	state.floor_number = 2
	assert_equal(RelicEffects.extra_turns_per_floor(state), 0)
	state.floor_number = 7
	assert_equal(RelicEffects.extra_turns_per_floor(state), 1)
	var plain := RunState.new()
	plain.floor_number = 1
	assert_equal(RelicEffects.extra_turns_per_floor(plain), 0)


func test_cheat_death_relic_works_through_run_manager() -> void:
	var state := RunState.new()
	assert_false(RelicEffects.try_cheat_death(state))
	state.add_relic(&"second_wind")
	assert_true(RelicEffects.try_cheat_death(state))
	assert_true(state.cheat_death_used)
	assert_false(RelicEffects.try_cheat_death(state))
	var manager = RunManagerScript.new()
	manager.start_run(4242)
	var run_state: RunState = manager.get_run_state()
	run_state.add_relic(&"second_wind")
	manager.apply_damage(999)
	assert_equal(run_state.hp, 1)
	assert_equal(manager.get_phase(), RunManagerScript.RunPhase.FLOOR_ACTIVE)
	assert_true(run_state.cheat_death_used)
	manager.apply_damage(1)
	assert_equal(manager.get_phase(), RunManagerScript.RunPhase.RUN_OVER)
	manager.free()


func test_run_manager_applies_relic_rewards_and_gold_bonus() -> void:
	var manager = RunManagerScript.new()
	manager.start_run(55)
	var state: RunState = manager.get_run_state()
	var gold_reward := RewardOffer.new()
	gold_reward.type = RewardOffer.Type.GOLD
	gold_reward.id = RewardOffer.GOLD_ID
	gold_reward.value = 20
	var relic_reward := RewardOffer.new()
	relic_reward.type = RewardOffer.Type.RELIC
	relic_reward.id = &"gold_magnet"
	assert_true(manager.apply_reward(gold_reward))
	assert_equal(state.gold, 35)
	assert_true(manager.apply_reward(relic_reward))
	assert_true(state.relic_ids.has(&"gold_magnet"))
	assert_true(manager.apply_reward(gold_reward))
	assert_equal(state.gold, 60)
	var charge_reward := RewardOffer.new()
	charge_reward.type = RewardOffer.Type.RELIC
	charge_reward.id = &"charge_core"
	assert_true(manager.apply_reward(charge_reward))
	assert_equal(state.max_gravity_charges, 4)
	assert_equal(state.gravity_charges, 4)
	manager.free()
