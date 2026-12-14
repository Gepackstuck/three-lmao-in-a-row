extends TestCase


func _cards(ids: Array[StringName]) -> Array[CardResource]:
	return CardCatalog.cards_for_ids(ids)


func test_catalog_is_complete() -> void:
	var manager := DeckMutationManager.new()
	assert_equal(manager.all_mutations.size(), 8)
	var ids: Array[StringName] = []
	for mutation in manager.all_mutations:
		assert_false(ids.has(mutation.id))
		ids.append(mutation.id)
		assert_false(mutation.discovery_hint.is_empty())
		assert_true(mutation.trigger_count >= 1)
	assert_true(manager.get_mutation(&"red_gravity_bias") != null)


func test_active_mutations_are_deterministic_from_deck() -> void:
	var manager := DeckMutationManager.new()
	var deck := _cards([
		&"red_orb", &"red_orb", &"red_orb",
		&"green_growth", &"green_growth",
		&"blue_ice", &"blue_ice", &"blue_ice",
		&"purple_vortex", &"purple_vortex", &"purple_vortex",
		&"orange_ram", &"orange_ram",
	])
	manager.recompute_active_mutations(deck)
	assert_true(manager.is_active(&"red_gravity_bias"))
	assert_true(manager.is_active(&"green_synergy"))
	assert_true(manager.is_active(&"blue_freeze_resistance"))
	assert_true(manager.is_active(&"purple_cascade_bonus"))
	assert_true(manager.is_active(&"purple_synergy"))
	assert_true(manager.is_active(&"orange_spawn_on_match"))
	assert_false(manager.is_active(&"orange_freeze_resistance"))
	assert_false(manager.is_discovered(&"red_gravity_bias"))
	assert_equal(manager.get_gravity_bias(), 1)
	assert_equal(manager.get_cascade_charge_bonus(), 1)
	assert_equal(manager.get_color_score_bonus(GridManager.PieceType.GREEN), 50)
	assert_equal(manager.get_color_score_bonus(GridManager.PieceType.PURPLE), 25)
	assert_equal(manager.get_color_score_bonus(GridManager.PieceType.RED), 0)
	assert_equal(manager.get_spawn_on_match(GridManager.PieceType.ORANGE), 1)
	assert_true(manager.is_freeze_protected(GridManager.PieceType.BLUE))
	assert_false(manager.is_freeze_protected(GridManager.PieceType.RED))
	var effects: Dictionary = manager.get_active_effects()
	assert_equal(effects["gravity_bias"], 1)
	assert_equal(effects["cascade_charge_bonus"], 1)
	assert_equal(effects["freeze_protected_colors"], [GridManager.PieceType.BLUE])
	var second_manager := DeckMutationManager.new()
	second_manager.recompute_active_mutations(deck)
	assert_equal(second_manager.get_active_effects(), effects)


func test_rainbow_and_duplicate_cards_do_not_trigger_color_mutations() -> void:
	var manager := DeckMutationManager.new()
	manager.recompute_active_mutations(_cards([&"rainbow_bridge", &"rainbow_bridge", &"red_orb"]))
	assert_true(manager.active_mutations.is_empty())
	manager.recompute_active_mutations(_cards([&"orange_ram", &"orange_ram", &"orange_ram"]))
	assert_true(manager.is_active(&"orange_spawn_on_match"))
	assert_true(manager.is_active(&"orange_freeze_resistance"))


func test_discovery_requires_three_observations_or_explicit_event() -> void:
	var manager := DeckMutationManager.new()
	manager.configure([], {})
	var mutation := manager.get_mutation(&"red_gravity_bias")
	var wrong_events: Array = [{"type": "score", "color": GridManager.PieceType.RED}]
	assert_false(manager.check_discovery(mutation, wrong_events))
	assert_equal(int(manager.discovery_counts.get(&"red_gravity_bias", 0)), 0)
	var events: Array = [{"type": "gravity", "color": GridManager.PieceType.RED}]
	assert_false(manager.check_discovery(mutation, events))
	assert_equal(int(manager.discovery_counts[&"red_gravity_bias"]), 1)
	assert_false(manager.check_discovery(mutation, events))
	assert_false(manager.is_discovered(&"red_gravity_bias"))
	assert_true(manager.check_discovery(mutation, events))
	assert_true(manager.is_discovered(&"red_gravity_bias"))
	assert_false(manager.check_discovery(mutation, events))
	assert_equal(int(manager.discovery_counts[&"red_gravity_bias"]), 3)
	var explicit_events: Array = [{"type": "spawn", "color": GridManager.PieceType.ORANGE, "explicit": true}]
	var orange_mutation := manager.get_mutation(&"orange_spawn_on_match")
	assert_true(manager.check_discovery(orange_mutation, explicit_events))
	assert_true(manager.is_discovered(&"orange_spawn_on_match"))
	var restored := DeckMutationManager.new()
	restored.configure(manager.discovered_mutations, manager.discovery_counts)
	assert_true(restored.is_discovered(&"red_gravity_bias"))
	assert_true(restored.is_discovered(&"orange_spawn_on_match"))


func test_journal_hides_undiscovered_details() -> void:
	var manager := DeckMutationManager.new()
	manager.recompute_active_mutations(_cards([&"red_orb", &"red_orb", &"red_orb"]))
	var entries := manager.get_journal_entries()
	assert_equal(entries.size(), 8)
	var red_entry: Dictionary = {}
	for entry in entries:
		if entry["id"] == "red_gravity_bias":
			red_entry = entry
	assert_true(red_entry["active"])
	assert_false(red_entry["discovered"])
	assert_equal(red_entry["name"], "???")
	assert_equal(red_entry["description"], manager.get_mutation(&"red_gravity_bias").discovery_hint)
	manager.record_observation(&"red_gravity_bias", true)
	for entry in manager.get_journal_entries():
		if entry["id"] == "red_gravity_bias":
			red_entry = entry
	assert_true(red_entry["discovered"])
	assert_equal(red_entry["name"], manager.get_mutation(&"red_gravity_bias").display_name)
	assert_equal(red_entry["description"], manager.get_mutation(&"red_gravity_bias").description)
