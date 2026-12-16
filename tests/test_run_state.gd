extends TestCase

const RED := GridManager.PieceType.RED


func test_default_state_values() -> void:
	var state := RunState.new()
	assert_equal(state.run_seed, 0)
	assert_equal(state.floor_number, 1)
	assert_equal(state.floors_cleared, 0)
	assert_equal(state.max_hp, RunState.DEFAULT_MAX_HP)
	assert_equal(state.hp, state.max_hp)
	assert_equal(state.gold, 0)
	assert_equal(state.gravity_charges, RunState.DEFAULT_GRAVITY_CHARGES)
	assert_equal(state.max_gravity_charges, RunState.DEFAULT_GRAVITY_CHARGES)
	assert_equal(state.deck.size(), 0)
	assert_equal(state.relic_ids.size(), 0)
	assert_false(state.is_dead())


func test_gold_add_and_spend_with_bounds() -> void:
	var state := RunState.new()
	state.add_gold(25)
	assert_equal(state.gold, 25)
	state.add_gold(-10)
	assert_equal(state.gold, 25)
	assert_true(state.spend_gold(10))
	assert_equal(state.gold, 15)
	assert_false(state.spend_gold(20))
	assert_false(state.spend_gold(-1))
	assert_equal(state.gold, 15)


func test_heal_and_damage_are_clamped() -> void:
	var state := RunState.new()
	state.hp = 20
	assert_equal(state.heal(5), 5)
	assert_equal(state.hp, 25)
	assert_equal(state.heal(100), 5)
	assert_equal(state.hp, state.max_hp)
	assert_equal(state.take_damage(10), 10)
	assert_equal(state.hp, 20)
	assert_equal(state.take_damage(0), 0)
	assert_equal(state.take_damage(-5), 0)
	assert_equal(state.take_damage(100), 20)
	assert_equal(state.hp, 0)
	assert_true(state.is_dead())


func test_max_hp_increase_heals_by_same_amount() -> void:
	var state := RunState.new()
	state.hp = 10
	assert_equal(state.increase_max_hp(5), 5)
	assert_equal(state.max_hp, 35)
	assert_equal(state.hp, 15)
	assert_equal(state.increase_max_hp(0), 0)
	assert_equal(state.increase_max_hp(-3), 0)


func test_gravity_charge_upgrades_clamp_to_maximum() -> void:
	var state := RunState.new()
	state.gravity_charges = 1
	assert_equal(state.add_gravity_charges(1), 1)
	assert_equal(state.gravity_charges, 2)
	assert_equal(state.add_gravity_charges(10), 1)
	assert_equal(state.gravity_charges, 3)
	assert_equal(state.increase_max_gravity_charges(2), 2)
	assert_equal(state.max_gravity_charges, 5)
	assert_equal(state.gravity_charges, 5)
	assert_equal(state.increase_max_gravity_charges(-1), 0)
	assert_equal(state.drain_gravity_charges(2), 2)
	assert_equal(state.gravity_charges, 3)
	assert_equal(state.drain_gravity_charges(10), 3)
	assert_equal(state.gravity_charges, 0)
	assert_equal(state.drain_gravity_charges(1), 0)
	assert_equal(state.drain_gravity_charges(0), 0)


func test_deck_and_relic_mutations() -> void:
	var state := RunState.new()
	assert_false(state.add_card(&""))
	assert_true(state.add_card(&"red_orb"))
	assert_true(state.add_card(&"red_orb"))
	assert_equal(state.deck, [&"red_orb", &"red_orb"])
	assert_true(state.replace_card(&"red_orb", &"red_laser"))
	assert_equal(state.deck, [&"red_laser", &"red_orb"])
	assert_false(state.replace_card(&"blue_ice", &"blue_glacier"))
	assert_false(state.replace_card(&"red_orb", &""))
	assert_true(state.add_relic(&"free_lever"))
	assert_false(state.add_relic(&"free_lever"))
	assert_false(state.add_relic(&""))
	assert_equal(state.relic_ids, [&"free_lever"])


func test_deck_soft_limit_blocks_new_cards_but_keeps_upgrades() -> void:
	var state := RunState.new()
	for index in RunState.MAX_DECK_SIZE:
		assert_true(state.add_card(&"red_orb"))
	assert_true(state.is_deck_full())
	assert_false(state.add_card(&"blue_ice"))
	assert_equal(state.deck.size(), RunState.MAX_DECK_SIZE)
	assert_true(state.replace_card(&"red_orb", &"red_laser"))
	assert_equal(state.deck.size(), RunState.MAX_DECK_SIZE)
	assert_true(state.remove_card(&"red_orb"))
	assert_false(state.is_deck_full())
	assert_true(state.add_card(&"blue_ice"))


func test_relic_slots_are_capped() -> void:
	var state := RunState.new()
	var relics := RelicEffects.all_relics()
	assert_true(relics.size() >= RunState.MAX_RELIC_COUNT + 1)
	for index in RunState.MAX_RELIC_COUNT:
		assert_true(state.add_relic(relics[index].id))
	assert_true(state.is_relic_full())
	assert_false(state.add_relic(relics[RunState.MAX_RELIC_COUNT].id))
	assert_equal(state.relic_ids.size(), RunState.MAX_RELIC_COUNT)
	assert_false(state.add_relic(relics[0].id))
	var manager = load("res://scripts/run/run_manager.gd").new()
	manager.start_run(4242)
	var run_state: RunState = manager.get_run_state()
	run_state.relic_ids = state.relic_ids.duplicate()
	var reward := RewardOffer.new()
	reward.type = RewardOffer.Type.RELIC
	reward.id = relics[RunState.MAX_RELIC_COUNT].id
	assert_false(manager.apply_reward(reward))
	var table := RewardTable.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for offer in table.generate_shop_options(rng, 5, run_state):
		assert_false(offer.type == RewardOffer.Type.RELIC)
	manager.free()


func test_dict_roundtrip_preserves_state_and_is_independent() -> void:
	var state := RunState.new()
	state.run_seed = 987654
	state.floor_number = 4
	state.floors_cleared = 3
	state.max_hp = 40
	state.hp = 27
	state.gold = 66
	state.max_gravity_charges = 5
	state.gravity_charges = 4
	state.deck = [&"red_orb", &"blue_ice"]
	state.relic_ids = [&"charge_core"]
	state.free_rotations_remaining = 2
	var data := state.to_dict()
	assert_equal(data["seed"], 987654)
	assert_equal(data["floor_number"], 4)
	assert_equal(data["hp"], 27)
	assert_equal(data["max_hp"], 40)
	assert_equal(data["gold"], 66)
	assert_equal(data["gravity_charges"], 4)
	assert_equal(data["max_gravity_charges"], 5)
	assert_equal(data["deck"], ["red_orb", "blue_ice"])
	assert_equal(data["relic_ids"], ["charge_core"])
	var restored := RunState.from_dict(data)
	assert_equal(restored.run_seed, state.run_seed)
	assert_equal(restored.floor_number, state.floor_number)
	assert_equal(restored.floors_cleared, state.floors_cleared)
	assert_equal(restored.max_hp, state.max_hp)
	assert_equal(restored.hp, state.hp)
	assert_equal(restored.gold, state.gold)
	assert_equal(restored.max_gravity_charges, state.max_gravity_charges)
	assert_equal(restored.gravity_charges, state.gravity_charges)
	assert_equal(restored.deck, state.deck)
	assert_equal(restored.relic_ids, state.relic_ids)
	assert_equal(restored.free_rotations_remaining, 2)
	restored.deck.append(&"green_growth")
	restored.relic_ids.append(&"stone_heart")
	assert_equal(state.deck, [&"red_orb", &"blue_ice"])
	assert_equal(state.relic_ids, [&"charge_core"])


func test_from_dict_clamps_invalid_values_and_handles_missing_keys() -> void:
	var restored := RunState.from_dict({
		"hp": 999,
		"max_hp": 20,
		"gold": -5,
		"floor_number": 0,
		"floors_cleared": -2,
		"gravity_charges": 99,
		"max_gravity_charges": 4,
		"deck": ["red_orb", "", 5],
		"relic_ids": "not-an-array",
	})
	assert_equal(restored.hp, 20)
	assert_equal(restored.max_hp, 20)
	assert_equal(restored.gold, 0)
	assert_equal(restored.floor_number, 1)
	assert_equal(restored.floors_cleared, 0)
	assert_equal(restored.gravity_charges, 4)
	assert_equal(restored.max_gravity_charges, 4)
	assert_equal(restored.deck, [&"red_orb", &"5"])
	assert_equal(restored.relic_ids.size(), 0)
	var empty := RunState.from_dict({})
	assert_equal(empty.max_hp, RunState.DEFAULT_MAX_HP)
	assert_equal(empty.floor_number, 1)


func test_remove_merge_cards_and_shards_and_unlocked_cards_roundtrip() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb", &"red_orb", &"blue_ice"]
	assert_true(state.merge_cards(&"red_orb", &"red_laser"))
	assert_equal(state.deck, [&"red_laser", &"blue_ice"])
	assert_false(state.merge_cards(&"red_orb", &"red_laser"))
	assert_false(state.merge_cards(&"blue_ice", &""))
	assert_true(state.remove_card(&"blue_ice"))
	assert_false(state.remove_card(&"blue_ice"))
	assert_equal(state.deck, [&"red_laser"])
	assert_true(state.add_shard(&"shard_score_lens"))
	assert_true(state.add_shard(&"shard_score_lens"))
	assert_true(state.remove_shard(&"shard_score_lens"))
	assert_equal(state.shard_ids, [&"shard_score_lens"])
	assert_false(state.remove_shard(&"missing"))
	assert_false(state.add_shard(&""))
	state.unlocked_cards = [&"red_orb", &"blue_ice"]
	state.cheat_death_used = true
	var restored := RunState.from_dict(state.to_dict())
	assert_equal(restored.shard_ids, [&"shard_score_lens"])
	assert_equal(restored.unlocked_cards, [&"red_orb", &"blue_ice"])
	assert_true(restored.cheat_death_used)


func test_duplicate_cards_without_upgrade_merge_by_level() -> void:
	var state := RunState.new()
	state.deck = [&"green_forest", &"green_forest", &"green_forest", &"green_forest", &"blue_ice"]
	state.sync_card_progress()
	assert_true(state.has_merge_pair(&"green_forest"))
	assert_true(state.merge_cards(&"green_forest", &""))
	assert_equal(state.deck.size(), 4)
	assert_equal(int(state.card_progress[0].get("merge_level", 0)), 1)
	assert_true(state.merge_cards(&"green_forest", &""))
	assert_equal(state.deck.size(), 3)
	assert_equal(int(state.card_progress[1].get("merge_level", 0)), 1)
	assert_true(state.has_merge_pair(&"green_forest"))
	assert_true(state.merge_cards(&"green_forest", &""))
	assert_equal(state.deck.size(), 2)
	assert_equal(int(state.card_progress[0].get("merge_level", 0)), 2)
	assert_false(state.has_merge_pair(&"green_forest"))
	var roundtrip := RunState.from_dict(state.to_dict())
	assert_equal(int(roundtrip.card_progress[0].get("merge_level", 0)), 2)


func test_daily_and_ascension_roundtrip() -> void:
	var state := RunState.new()
	state.is_daily = true
	state.daily_date = "2026-12-14"
	state.ascension_level = 4
	var data := state.to_dict()
	assert_true(bool(data["is_daily"]))
	assert_equal(data["daily_date"], "2026-12-14")
	assert_equal(data["ascension_level"], 4)
	var restored := RunState.from_dict(data)
	assert_true(restored.is_daily)
	assert_equal(restored.daily_date, "2026-12-14")
	assert_equal(restored.ascension_level, 4)


func test_pending_route_effects_roundtrip() -> void:
	var state := RunState.new()
	state.pending_route_turns = 2
	state.pending_route_free_levers = 3
	state.pending_route_upgrades = 1
	state.combo_bonus_multiplier = 2
	state.turn_limit_modifier = -1
	state.free_lever_interval = 2
	state.target_bonus_percent = 15
	var restored := RunState.from_dict(state.to_dict())
	assert_equal(restored.pending_route_turns, 2)
	assert_equal(restored.pending_route_free_levers, 3)
	assert_equal(restored.pending_route_upgrades, 1)
	assert_equal(restored.combo_bonus_multiplier, 2)
	assert_equal(restored.turn_limit_modifier, -1)
	assert_equal(restored.free_lever_interval, 2)
	assert_equal(restored.target_bonus_percent, 15)
	restored.pending_route_upgrades = 0
	state.restore_from_dict(restored.to_dict())
	assert_equal(state.pending_route_upgrades, 0)
