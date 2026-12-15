extends TestCase


func test_dilemmas_are_deterministic_and_explain_effects() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	for seed_value in range(0, 20):
		for floor_number in [1, 2, 3, 4, 5, 8, 11]:
			var first := DilemmaCatalog.generate(seed_value, floor_number, state)
			var second := DilemmaCatalog.generate(seed_value, floor_number, state)
			assert_equal(first, second)
			assert_false(str(first.get("title", "")).is_empty())
			assert_false(str(first.get("body", "")).is_empty())
			var choices_value: Variant = first.get("choices", [])
			assert_true(choices_value is Array)
			if choices_value is Array:
				var choices: Array = choices_value
				assert_true(choices.size() >= 2)
				for choice_value in choices:
					assert_true(choice_value is Dictionary)
					if choice_value is Dictionary:
						var choice: Dictionary = choice_value
						assert_false(str(choice.get("title", "")).is_empty())
						assert_false(str(choice.get("description", "")).is_empty())
						assert_true(choice.get("effects", []) is Array)


func test_dilemma_offers_only_between_floors_of_each_act() -> void:
	for floor_number in range(1, 13):
		assert_equal(
			DilemmaCatalog.should_offer(12345, floor_number),
			floor_number % 4 == 2
		)
	assert_false(DilemmaCatalog.should_offer(12345, 0))


func test_dilemma_choices_apply_positive_and_negative_effects() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	state.gold = 50
	var gold_choice := {
		"effects": [
			{"type": DilemmaCatalog.EFFECT_GOLD, "value": 20},
			{"type": DilemmaCatalog.EFFECT_CURSE, "id": "curse_turn"},
		],
	}
	DilemmaCatalog.apply_choice(gold_choice, state)
	assert_equal(state.gold, 70)
	assert_equal(state.pending_floor_curse_id, &"curse_turn")
	var upgrade_choice := {
		"effects": [
			{"type": DilemmaCatalog.EFFECT_PAY_GOLD, "value": 15},
			{"type": DilemmaCatalog.EFFECT_UPGRADE_NEXT, "value": 2},
			{"type": DilemmaCatalog.EFFECT_TURNS_NEXT, "value": 1},
		],
	}
	DilemmaCatalog.apply_choice(upgrade_choice, state)
	assert_equal(state.gold, 55)
	assert_equal(state.pending_route_upgrades, 2)
	assert_equal(state.pending_route_turns, 1)
	var lever_choice := {
		"effects": [{"type": DilemmaCatalog.EFFECT_FREE_LEVER_NEXT, "value": 2}],
	}
	DilemmaCatalog.apply_choice(lever_choice, state)
	assert_equal(state.pending_route_free_levers, 2)
	var relic_id := &"gold_magnet"
	var relic_choice := {
		"effects": [{"type": DilemmaCatalog.EFFECT_RELIC, "id": String(relic_id)}],
	}
	DilemmaCatalog.apply_choice(relic_choice, state)
	assert_true(state.relic_ids.has(relic_id))
	assert_equal(int(state.picked_relics.get("gold_magnet", 0)), 1)
	var deck_before := state.deck.size()
	var card_choice := {
		"effects": [{"type": DilemmaCatalog.EFFECT_CARD, "id": "yellow_spark"}],
	}
	DilemmaCatalog.apply_choice(card_choice, state)
	assert_equal(state.deck.size(), deck_before + 1)
	assert_true(state.deck.has(&"yellow_spark"))
	assert_equal(int(state.picked_cards.get("yellow_spark", 0)), 1)


func test_pending_floor_curse_applies_to_next_floor_and_clears() -> void:
	var manager = preload("res://scripts/run/run_manager.gd").new()
	manager.start_run(321)
	var state: RunState = manager.get_run_state()
	state.pending_floor_curse_id = &"curse_turn"
	manager.complete_floor()
	assert_true(manager.mark_reward_skipped())
	var next_floor: FloorData = manager.advance_floor()
	assert_true(next_floor != null)
	var has_curse := false
	for modifier in next_floor.modifiers:
		if modifier.id == &"curse_turn":
			has_curse = true
	assert_true(has_curse)
	assert_equal(state.pending_floor_curse_id, &"")
	assert_equal(next_floor.turn_limit, maxi(FloorGenerator.turn_limit_for_floor(2) - 1, 2))
	manager.free()


func test_compound_reward_and_cursed_relic_apply() -> void:
	var manager = preload("res://scripts/run/run_manager.gd").new()
	manager.start_run(654)
	var state: RunState = manager.get_run_state()
	var upgrade := RewardOffer.new()
	upgrade.type = RewardOffer.Type.UPGRADE
	upgrade.id = RewardOffer.UPGRADE_CARD_ID
	upgrade.payload = {"from": &"red_orb", "to": &"red_laser", "remove_card": &"blue_ice"}
	assert_true(manager.apply_reward(upgrade))
	assert_true(state.deck.has(&"red_laser"))
	assert_false(state.deck.has(&"red_orb"))
	assert_false(state.deck.has(&"blue_ice"))
	var relic := RewardOffer.new()
	relic.type = RewardOffer.Type.RELIC
	relic.id = &"haggler"
	relic.payload = {"curse": "bane_green"}
	assert_true(manager.apply_reward(relic))
	assert_true(state.relic_ids.has(&"haggler"))
	assert_equal(state.pending_floor_curse_id, &"bane_green")
	var restored := RunState.from_dict(state.to_dict())
	assert_equal(restored.pending_floor_curse_id, &"bane_green")
	manager.free()


func test_route_boss_preview_names_mechanic() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb", &"blue_ice", &"green_growth"]
	var options := RouteOption.generate_options(12345, 4, 12, 1.0, state)
	assert_equal(options.size(), 1)
	var boss := options[0]
	assert_equal(boss.kind, RouteOption.Kind.BOSS)
	assert_false(boss.boss_id == &"")
	assert_false(boss.boss_name.is_empty())
	assert_false(boss.boss_mechanic == &"")
	assert_false(boss.boss_description.is_empty())
	assert_true(boss.description.contains("Угроза"))
	assert_true(boss.description.contains(boss.boss_description))


func test_full_deck_smuggler_offers_supplies_instead_of_dead_card_buttons() -> void:
	var state := RunState.new()
	while not state.is_deck_full():
		state.add_card(&"red_orb")
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var dilemma := DilemmaCatalog._smuggler(rng, 6, state)
	for choice in dilemma["choices"]:
		assert_true(bool(choice.get("enabled", true)))
		for effect in choice["effects"]:
			assert_false(effect["type"] == DilemmaCatalog.EFFECT_CARD)
