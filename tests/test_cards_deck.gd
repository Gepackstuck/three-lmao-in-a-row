extends TestCase


func _group(piece_type: int, tier: MatchThreeLogic.Tier, cells: Array[Vector2i]) -> MatchThreeLogic.MatchGroup:
	var group := MatchThreeLogic.MatchGroup.new()
	group.piece_type = piece_type
	group.tier = tier
	group.cells = cells
	return group


func _manager(
	grid: GridManager,
	state: RunState,
	scores: Array[int],
	seed_value: int = 1
) -> DeckManager:
	var callback := func(points: int) -> void: scores.append(points)
	return DeckManager.new(grid, GravityController.new(3), state, EventRNG.new(seed_value, 1), callback)


func _line_group(piece_type: int, tier: MatchThreeLogic.Tier) -> MatchThreeLogic.MatchGroup:
	var cells: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	return _group(piece_type, tier, cells)


func _has_log(logs: Array[Dictionary], event_name: String) -> bool:
	for entry in logs:
		if str(entry.get("event", "")) == event_name:
			return true
	return false


func _find_log(logs: Array[Dictionary], event_name: String) -> Dictionary:
	for entry in logs:
		if str(entry.get("event", "")) == event_name:
			return entry
	return {}


func test_card_catalog_and_match_lookup() -> void:
	var cards := CardCatalog.all_cards()
	assert_equal(cards.size(), 56)
	assert_equal(CardCatalog.get_card(&"red_laser").upgrade_id, &"red_overload")
	assert_equal(CardCatalog.get_card(&"cursed_jackpot").upgrade_id, &"blessed_jackpot")
	var ids: Array[StringName] = []
	for card in cards:
		assert_false(card.id == &"")
		assert_false(card.display_name.is_empty())
		assert_false(card.effect_type == &"")
		assert_false(ids.has(card.id))
		ids.append(card.id)
		assert_true(card.chips_bonus > 0 or card.mult_bonus > 0 or card.effect_type == &"activate_all" or card.effect_type == &"thermal_reactor")
	assert_equal(CardCatalog.card_for_match(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE).id, &"red_orb")
	assert_equal(CardCatalog.get_card(&"missing"), null)


func test_red_orb_adds_mult_and_scores_chips_times_mult() -> void:
	var grid := GridManager.new(Vector2i(4, 4))
	var state := RunState.new()
	state.deck = [&"red_orb"]
	var scores: Array[int] = []
	var manager := _manager(grid, state, scores)
	var group := _line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE)
	var preview := manager.preview_match_group(group)
	assert_equal(preview["chips"], 30)
	assert_equal(preview["mult"], 2)
	assert_equal(preview["score"], 60)
	var logs := manager.resolve_match_group(group)
	assert_equal(state.deck, [&"red_orb"])
	assert_equal(scores, [60])
	assert_true(_has_log(logs, "card_triggered"))
	assert_true(_has_log(logs, "score_calculated"))
	var score_log := _find_log(logs, "score_calculated")
	assert_equal(score_log["base_chips"], 30)
	assert_equal(score_log["chips"], 30)
	assert_equal(score_log["mult"], 2)
	assert_equal(score_log["score"], 60)


func test_red_lens_doubles_red_card_activation() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb"]
	state.add_relic(&"red_lens")
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	manager.resolve_match_group(_line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE))
	assert_equal(scores, [90])


func test_red_lens_doubles_only_first_red_card_and_purple_lens_works() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb", &"red_mirror"]
	state.add_relic(&"red_lens")
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	var group := _group(GridManager.PieceType.RED, MatchThreeLogic.Tier.ENHANCED, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	])
	var logs := manager.resolve_match_group(group)
	assert_equal(scores, [300])
	var triggered := 0
	for entry in logs:
		if str(entry.get("event", "")) == "card_triggered":
			triggered += 1
	assert_equal(triggered, 3)
	var purple_state := RunState.new()
	purple_state.deck = [&"purple_vortex"]
	purple_state.add_relic(&"purple_lens")
	assert_true(RelicEffects.is_color_doubled(purple_state, GridManager.PieceType.PURPLE))
	assert_false(RelicEffects.is_color_doubled(purple_state, GridManager.PieceType.RED))
	var purple_scores: Array[int] = []
	_manager(GridManager.new(Vector2i(4, 4)), purple_state, purple_scores).resolve_match_group(
		_line_group(GridManager.PieceType.PURPLE, MatchThreeLogic.Tier.BASE)
	)
	assert_equal(purple_scores, [90])


func test_rainbow_prism_and_rainbow_bridge_activate_all_cards_twice() -> void:
	var state := RunState.new()
	state.deck = [&"rainbow_bridge", &"red_orb"]
	state.add_relic(&"rainbow_prism")
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	var logs := manager.resolve_match_group(_line_group(GridManager.PieceType.GREEN, MatchThreeLogic.Tier.RARE))
	assert_equal(scores, [240])
	assert_equal(state.deck.size(), 2)
	var score_log := _find_log(logs, "score_calculated")
	assert_equal(score_log["base_chips"], 80)
	assert_equal(score_log["mult"], 3)
	assert_equal(score_log["card_count"], 2)


func test_rainbow_bridge_adds_chips_and_mult_from_whole_deck() -> void:
	var state := RunState.new()
	state.deck = [&"rainbow_bridge", &"red_orb", &"yellow_spark"]
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	var logs := manager.resolve_match_group(_line_group(GridManager.PieceType.GREEN, MatchThreeLogic.Tier.RARE))
	assert_equal(scores, [200])
	assert_true(_has_log(logs, "cards_activated"))
	assert_equal(state.deck.size(), 3)


func test_blue_ice_freezes_and_green_growth_spawns() -> void:
	var blue_grid := GridManager.new(Vector2i(4, 4))
	var logic := MatchThreeLogic.new(RandomNumberGenerator.new())
	logic.refill(blue_grid)
	var blue_state := RunState.new()
	blue_state.deck = [&"blue_ice"]
	var blue_scores: Array[int] = []
	var blue_manager := _manager(blue_grid, blue_state, blue_scores)
	var blue_logs := blue_manager.resolve_match_group(_line_group(GridManager.PieceType.BLUE, MatchThreeLogic.Tier.BASE))
	assert_equal(blue_scores, [50])
	assert_equal(blue_grid.get_frosted_cells().size(), 1)
	assert_equal(blue_grid.get_frozen_turns(blue_grid.get_frosted_cells()[0]), 2)
	assert_false(blue_grid.is_immovable(blue_grid.get_frosted_cells()[0]))
	assert_true(_has_log(blue_logs, "card_effect"))
	var green_grid := BoardFixture.from_layout(PackedStringArray([
		"RBG.",
		"GYBR",
		"BRG.",
		"YGBR",
	]))
	assert_equal(green_grid.get_empty_cells().size(), 2)
	var green_state := RunState.new()
	green_state.deck = [&"green_growth"]
	var green_scores: Array[int] = []
	var green_manager := _manager(green_grid, green_state, green_scores)
	green_manager.resolve_match_group(_line_group(GridManager.PieceType.GREEN, MatchThreeLogic.Tier.BASE))
	assert_equal(green_grid.get_empty_cells().size(), 2)
	assert_equal(green_state.deck, [&"green_growth"])
	assert_equal(green_scores, [50])
	assert_true(MatchThreeLogic.find_matches(green_grid).is_empty())


func test_laser_bolt_ram_and_charge_cards() -> void:
	var laser_grid := BoardFixture.from_layout(PackedStringArray([
		"RBGY",
		"GYBR",
		"BRGY",
		"YGBR",
	]))
	var laser_state := RunState.new()
	laser_state.deck = [&"red_laser"]
	var laser_scores: Array[int] = []
	var laser_logs := _manager(laser_grid, laser_state, laser_scores).resolve_match_group(
		_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.ENHANCED, [
			Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1),
		])
	)
	assert_equal(laser_scores, [180])
	for x in laser_grid.width:
		assert_true(laser_grid.is_empty(Vector2i(x, 1)))
	assert_true(_has_log(laser_logs, "extra_clear"))
	var bolt_grid := BoardFixture.from_layout(PackedStringArray([
		"RBGY",
		"GYBR",
		"BRGY",
		"YGBR",
	]))
	var bolt_state := RunState.new()
	bolt_state.deck = [&"yellow_bolt"]
	var bolt_scores: Array[int] = []
	_manager(bolt_grid, bolt_state, bolt_scores).resolve_match_group(
		_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.ENHANCED, [
			Vector2i(2, 0), Vector2i(2, 1), Vector2i(2, 2), Vector2i(2, 3),
		])
	)
	assert_equal(bolt_scores, [110])
	for y in bolt_grid.height:
		assert_true(bolt_grid.is_empty(Vector2i(2, y)))
	var ram_grid := GridManager.new(Vector2i(4, 4))
	ram_grid.from_rows([
		PackedInt32Array([0, 1, 2, 3]),
		PackedInt32Array([1, 2, 3, 0]),
		PackedInt32Array([2, 3, 0, 1]),
		PackedInt32Array([3, 0, 1, 2]),
	])
	var ram_state := RunState.new()
	ram_state.deck = [&"orange_ram"]
	var ram_scores: Array[int] = []
	_manager(ram_grid, ram_state, ram_scores).resolve_match_group(
		_line_group(GridManager.PieceType.ORANGE, MatchThreeLogic.Tier.BASE)
	)
	assert_equal(ram_grid.get_empty_cells().size(), 2)
	assert_equal(ram_scores, [40])
	var charge_grid := GridManager.new(Vector2i(4, 4))
	var charge_state := RunState.new()
	charge_state.gravity_charges = 1
	charge_state.max_gravity_charges = 3
	charge_state.deck = [&"purple_vortex"]
	var charge_scores: Array[int] = []
	_manager(charge_grid, charge_state, charge_scores).resolve_match_group(
		_line_group(GridManager.PieceType.PURPLE, MatchThreeLogic.Tier.BASE)
	)
	assert_equal(charge_state.gravity_charges, 2)
	assert_equal(charge_scores, [60])


func test_stone_heart_relic_adds_flat_mult_and_banned_color_scores_half() -> void:
	var state := RunState.new()
	state.deck = [&"yellow_spark"]
	state.add_relic(&"stone_heart")
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	manager.resolve_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	assert_equal(scores, [50])
	manager.resolve_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE), 2)
	assert_equal(scores, [50, 88])
	manager.banned_color = GridManager.PieceType.YELLOW
	var preview := manager.preview_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	assert_equal(preview["score"], 25)
	assert_true(bool(preview["banned"]))
	var logs := manager.resolve_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	assert_equal(scores.size(), 3)
	assert_equal(scores[2], 25)
	var score_log := _find_log(logs, "score_calculated")
	assert_true(bool(score_log["banned"]))
	assert_equal(score_log["score"], 25)


func test_freeze_cards_respect_board_freeze_cap_and_skip_existing_ice() -> void:
	var grid := GridManager.new(Vector2i(4, 4))
	for y in grid.height:
		for x in grid.width:
			grid.set_piece(Vector2i(x, y), GridManager.PieceType.RED)
	for index in 12:
		grid.freeze_cell(Vector2i(index % grid.width, index / grid.width), 2)
	var state := RunState.new()
	state.deck = [&"cursed_jackpot", &"fragile_genius"]
	var scores: Array[int] = []
	var manager := _manager(grid, state, scores)
	var red_group := _line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE)
	manager.resolve_match_group(red_group)
	assert_equal(grid.get_frosted_cells().size(), 12, "Freeze cards cannot exceed the board cap")
	assert_equal(CardCatalog.get_card(&"blessed_jackpot").effect_value, 1)
	var fresh_grid := GridManager.new(Vector2i(4, 4))
	for y in fresh_grid.height:
		for x in fresh_grid.width:
			fresh_grid.set_piece(Vector2i(x, y), GridManager.PieceType.PURPLE)
	fresh_grid.freeze_cell(Vector2i(0, 0), 2)
	var fresh_state := RunState.new()
	fresh_state.deck = [&"fragile_genius"]
	var fresh_manager := _manager(fresh_grid, fresh_state, scores)
	var purple_group := _line_group(GridManager.PieceType.PURPLE, MatchThreeLogic.Tier.BASE)
	fresh_manager.resolve_match_group(purple_group)
	assert_equal(fresh_grid.get_frosted_cells().size(), 3, "A freeze card skips already frozen cells and freezes new ones")


func test_new_card_scaling_cascade_synergy_and_blocked_group() -> void:
	var state := RunState.new()
	state.deck = [&"yellow_coin", &"yellow_spark"]
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	manager.resolve_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	assert_equal(scores, [76])
	var mirror_state := RunState.new()
	mirror_state.deck = [&"red_mirror"]
	var mirror_scores: Array[int] = []
	var mirror_manager := _manager(GridManager.new(Vector2i(4, 4)), mirror_state, mirror_scores)
	var four_group := _group(GridManager.PieceType.RED, MatchThreeLogic.Tier.ENHANCED, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	])
	mirror_manager.resolve_match_group(four_group)
	mirror_manager.resolve_match_group(four_group, 2)
	assert_equal(mirror_scores, [180, 211])
	var tide_state := RunState.new()
	tide_state.deck = [&"blue_tide", &"purple_vortex", &"purple_maelstrom"]
	var tide_scores: Array[int] = []
	var tide_manager := _manager(GridManager.new(Vector2i(4, 4)), tide_state, tide_scores)
	var tide_group := _group(GridManager.PieceType.BLUE, MatchThreeLogic.Tier.ENHANCED, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	])
	tide_manager.resolve_match_group(tide_group)
	assert_equal(tide_scores, [320])
	var stone_state := RunState.new()
	stone_state.deck = [&"yellow_spark"]
	var stone_scores: Array[int] = []
	var stone_manager := _manager(GridManager.new(Vector2i(4, 4)), stone_state, stone_scores)
	stone_manager.min_group_size = 4
	var preview := stone_manager.preview_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	assert_equal(preview["score"], 0)
	assert_true(bool(preview["blocked"]))
	stone_manager.resolve_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	assert_equal(stone_scores.size(), 0)


func test_special_cells_scoring_and_new_cards() -> void:
	var grid := BoardFixture.from_layout(PackedStringArray([
		"RGBY",
		"GYBR",
		"BRGY",
		"YGBR",
	]))
	var state := RunState.new()
	state.deck = [&"yellow_spark"]
	var scores: Array[int] = []
	var manager := _manager(grid, state, scores)
	var group := _group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
	])
	var base_preview := manager.preview_match_group(group)
	grid.set_special_cell(Vector2i(0, 0), &"rainbow")
	var preview_rainbow := manager.preview_match_group(group)
	assert_equal(int(preview_rainbow["score"]), int(base_preview["score"]) * 2)
	state.add_relic(&"prism_cell")
	var preview_rainbow_relic := manager.preview_match_group(group)
	assert_equal(int(preview_rainbow_relic["mult"]), int(preview_rainbow["mult"]) + 1)
	grid.set_special_cell(Vector2i(0, 0), &"glass")
	var preview_glass := manager.preview_match_group(group)
	assert_equal(int(preview_glass["score"]), int(base_preview["score"]) * 2)
	state.add_relic(&"glass_cutter")
	var preview_glass_relic := manager.preview_match_group(group)
	assert_equal(int(preview_glass_relic["chips"]), int(preview_glass["chips"]) + 15)
	var before := scores.size()
	manager.resolve_match_group(group)
	assert_equal(scores.size(), before + 1)
	assert_false(grid.is_glass_cell(Vector2i(0, 0)))
	var spawn_grid := BoardFixture.from_layout(PackedStringArray([
		"RGBY",
		"GYBR",
		"BRGY",
		"YGBR",
	]))
	var spawn_state := RunState.new()
	spawn_state.deck = [&"gold_fever", &"bomb_shell", &"rainbow_cell", &"glass_edge"]
	var spawn_scores: Array[int] = []
	var spawn_manager := _manager(spawn_grid, spawn_state, spawn_scores)
	var spawn_logs := spawn_manager.resolve_match_group(_group(
		GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE,
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	))
	assert_true(_has_log(spawn_logs, "card_effect"))
	assert_true(spawn_grid.get_special_cells_of_kind(&"rainbow").size() >= 1)
	spawn_manager.resolve_match_group(_group(
		GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE,
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	))
	assert_true(spawn_grid.get_special_cells_of_kind(&"gold").size() >= 2)
	spawn_manager.resolve_match_group(_group(
		GridManager.PieceType.ORANGE, MatchThreeLogic.Tier.BASE,
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	))
	assert_true(spawn_grid.get_special_cells_of_kind(&"bomb").size() >= 1)
	spawn_manager.resolve_match_group(_group(
		GridManager.PieceType.BLUE, MatchThreeLogic.Tier.BASE,
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	))
	assert_true(spawn_grid.get_special_cells_of_kind(&"glass").size() >= 1)
	var risky_grid := BoardFixture.from_layout(PackedStringArray([
		"RGBY",
		"GYBR",
		"BRGY",
		"YGBR",
	]))
	var risky_state := RunState.new()
	risky_state.deck = [&"glass_cannon"]
	var risky_scores: Array[int] = []
	var risky_manager := _manager(risky_grid, risky_state, risky_scores)
	var risky_logs := risky_manager.resolve_match_group(_group(
		GridManager.PieceType.RED, MatchThreeLogic.Tier.ENHANCED,
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	))
	assert_equal(risky_scores.size(), 1)
	assert_true(_has_log(risky_logs, "card_effect"))
	assert_true(risky_grid.get_frosted_cells().size() >= 1)


func test_reward_screen_build_clarity_analysis() -> void:
	var four_colors: Array[StringName] = [&"red_orb", &"blue_ice", &"green_growth", &"yellow_spark"]
	var summary := RewardScreen.deck_color_summary(four_colors)
	assert_equal(int(summary.get("color", -1)), GridManager.PieceType.RED)
	assert_equal(int(summary.get("distinct", 0)), 4)
	assert_false(str(summary.get("warning", "")).is_empty())
	var three_colors: Array[StringName] = [&"red_orb", &"red_orb", &"blue_ice", &"green_growth"]
	var three_summary := RewardScreen.deck_color_summary(three_colors)
	assert_equal(int(three_summary.get("color", -1)), GridManager.PieceType.RED)
	assert_equal(int(three_summary.get("count", 0)), 2)
	assert_true(str(three_summary.get("warning", "")).is_empty())
	var red_offer := RewardOffer.new()
	red_offer.type = RewardOffer.Type.CARD
	red_offer.id = &"red_orb"
	var red_text := RewardScreen.offer_synergy_text(red_offer, three_colors)
	assert_equal(red_text, "")
	assert_true(RewardScreen.offer_strengthens_main_color(red_offer, three_colors))
	var blue_offer := RewardOffer.new()
	blue_offer.type = RewardOffer.Type.CARD
	blue_offer.id = &"blue_ice"
	assert_false(RewardScreen.offer_strengthens_main_color(blue_offer, three_colors))
	var rainbow_offer := RewardOffer.new()
	rainbow_offer.type = RewardOffer.Type.CARD
	rainbow_offer.id = &"rainbow_cell"
	assert_equal(RewardScreen.offer_synergy_text(rainbow_offer, three_colors), "")
	var relic_offer := RewardOffer.new()
	relic_offer.type = RewardOffer.Type.RELIC
	relic_offer.id = &"gold_magnet"
	assert_equal(RewardScreen.offer_synergy_text(relic_offer, three_colors), "")
	var blue_majority: Array[StringName] = [&"red_orb", &"blue_ice", &"blue_ice"]
	assert_equal(RewardScreen.offer_synergy_text(red_offer, blue_majority), "ОСНОВНОЙ ЦВЕТ СТАНЕТ: КРАСНЫЙ")
	assert_equal(RewardScreen.offer_synergy_text(blue_offer, blue_majority), "")
	var upgrade_offer := RewardOffer.new()
	upgrade_offer.type = RewardOffer.Type.UPGRADE
	upgrade_offer.payload = {"from": "blue_ice", "to": "blue_glacier", "remove_card": "blue_ice"}
	assert_equal(RewardScreen.offer_synergy_text(upgrade_offer, blue_majority), "ОСНОВНОЙ ЦВЕТ СТАНЕТ: КРАСНЫЙ")
	assert_true(RewardScreen.impact_text(blue_offer, blue_majority).contains("СОВПАДЕНИЕ 3"))
	upgrade_offer.payload = {"from": "blue_ice", "to": "blue_glacier"}
	assert_equal(RewardScreen.offer_synergy_text(upgrade_offer, blue_majority), "")
	assert_true(RewardScreen.impact_text(upgrade_offer, blue_majority).contains("СОВПАДЕНИЕ 4"))


func test_color_set_and_alternation_bonuses() -> void:
	var mono_state := RunState.new()
	mono_state.deck = [&"red_orb", &"red_orb", &"red_orb"]
	var mono_scores: Array[int] = []
	var mono_manager := _manager(GridManager.new(Vector2i(4, 4)), mono_state, mono_scores)
	var mono_preview := mono_manager.preview_match_group(
		_line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE)
	)
	assert_equal(int(mono_preview.get("color_set_count", 0)), 3)
	assert_equal(int(mono_preview.get("mult", 0)), 4)
	assert_equal(int(mono_preview.get("score", 0)), 120)
	var green_state := RunState.new()
	green_state.deck = [&"green_growth", &"green_growth", &"green_growth", &"green_spore", &"green_spore", &"green_spore"]
	var green_manager := _manager(GridManager.new(Vector2i(4, 4)), green_state, [])
	var green_preview := green_manager.preview_match_group(
		_line_group(GridManager.PieceType.GREEN, MatchThreeLogic.Tier.BASE)
	)
	assert_true(int(green_preview.get("score", 0)) <= 420)
	var mono_logs := mono_manager.resolve_match_group(
		_line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE)
	)
	assert_true(_has_log(mono_logs, "color_set_bonus"))
	assert_equal(mono_scores, [120])
	var rhythm_state := RunState.new()
	rhythm_state.deck = [&"rainbow_bridge", &"red_orb", &"yellow_spark", &"purple_vortex", &"green_growth"]
	var rhythm_scores: Array[int] = []
	var rhythm_manager := _manager(GridManager.new(Vector2i(4, 4)), rhythm_state, rhythm_scores)
	var rhythm_group := _group(
		GridManager.PieceType.GREEN,
		MatchThreeLogic.Tier.RARE,
		[Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	)
	var rhythm_preview := rhythm_manager.preview_match_group(rhythm_group)
	assert_true(int(rhythm_preview.get("alternations", 0)) >= 2)
	var rhythm_logs := rhythm_manager.resolve_match_group(rhythm_group)
	assert_true(_has_log(rhythm_logs, "alternation_bonus"))
	var score_log := _find_log(rhythm_logs, "score_calculated")
	assert_true(int(score_log.get("score", 0)) > 0)


func test_merged_duplicate_card_doubles_bonuses() -> void:
	var single_state := RunState.new()
	single_state.deck = [&"green_forest"]
	var single_scores: Array[int] = []
	var group := _group(GridManager.PieceType.GREEN, MatchThreeLogic.Tier.ENHANCED, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
	])
	var single_preview := _manager(GridManager.new(Vector2i(4, 4)), single_state, single_scores).preview_match_group(group)
	var merged_state := RunState.new()
	merged_state.deck = [&"green_forest", &"green_forest"]
	assert_true(merged_state.merge_cards(&"green_forest", &""))
	var merged_scores: Array[int] = []
	var merged_manager := _manager(GridManager.new(Vector2i(4, 4)), merged_state, merged_scores)
	var merged_preview := merged_manager.preview_match_group(group)
	assert_equal(merged_state.deck, [&"green_forest"])
	assert_equal(int(merged_preview.get("chips", 0)), int(single_preview.get("chips", 0)) + 35)
	assert_equal(int(merged_preview.get("mult", 0)), int(single_preview.get("mult", 0)) + 1)
	merged_manager.resolve_match_group(group)
	assert_equal(merged_scores.size(), 1)


func test_full_mono_color_deck_three_match_stays_bounded() -> void:
	var state := RunState.new()
	state.deck = [&"green_forest", &"green_forest", &"green_growth", &"shatter_blast", &"green_spore", &"yellow_clockwork"]
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	var preview := manager.preview_match_group(_line_group(GridManager.PieceType.GREEN, MatchThreeLogic.Tier.BASE))
	assert_equal(int(preview.get("score", 0)), 140)
	var duplicate_state := RunState.new()
	duplicate_state.deck = [&"green_growth", &"green_growth", &"green_spore", &"green_spore", &"green_growth", &"green_spore"]
	var duplicate_scores: Array[int] = []
	var duplicate_manager := _manager(GridManager.new(Vector2i(4, 4)), duplicate_state, duplicate_scores)
	var duplicate_preview := duplicate_manager.preview_match_group(_line_group(GridManager.PieceType.GREEN, MatchThreeLogic.Tier.BASE))
	assert_true(int(duplicate_preview.get("score", 0)) <= 420)


func test_special_characters_render_in_card_fonts() -> void:
	var body := UiStyle.body_font()
	var brand := UiStyle.brand_font()
	assert_true(body.has_char(0x00D7), "body font has multiplication sign")
	assert_true(body.has_char(0x2192), "body font has arrow")
	assert_true(body.has_char(0x2014), "body font has em dash")
	assert_true(body.has_char(0x2022), "body font has bullet")
	assert_true(brand.has_char(0x00D7), "brand font has multiplication sign")


func test_card_and_relic_accents_follow_target_color() -> void:
	assert_equal(
		UiStyle.card_accent(GridManager.PieceType.GREEN),
		PieceVisual.color_for(GridManager.PieceType.GREEN).lightened(0.18)
	)
	assert_equal(
		UiStyle.relic_accent(RelicEffects.get_relic(&"red_pulse")),
		PieceVisual.color_for(GridManager.PieceType.RED).lightened(0.18)
	)
	assert_equal(
		UiStyle.relic_accent(RelicEffects.get_relic(&"red_lens")),
		PieceVisual.color_for(GridManager.PieceType.RED).lightened(0.18)
	)
	assert_equal(
		UiStyle.relic_accent(RelicEffects.get_relic(&"yellow_glow")),
		PieceVisual.color_for(GridManager.PieceType.YELLOW).lightened(0.18)
	)


func test_weak_group_scale_scores_fraction_without_blocking() -> void:
	var state := RunState.new()
	state.deck = [&"yellow_spark"]
	var scores: Array[int] = []
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, scores)
	manager.min_group_size = 4
	manager.weak_group_score_scale = 0.5
	var preview := manager.preview_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	assert_equal(int(preview.get("score", 0)), 25)
	assert_false(bool(preview.get("blocked", true)))
	var logs := manager.resolve_match_group(_line_group(GridManager.PieceType.YELLOW, MatchThreeLogic.Tier.BASE))
	var score_log := _find_log(logs, "score_calculated")
	assert_equal(int(score_log.get("score", 0)), 25)
	assert_equal(scores, [25])


func test_deep_cascades_cool_down_and_floor_scale() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb"]
	var scores: Array[int] = []
	var manager := _manager(null, state, scores)
	var group := _line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE)
	for depth in [1, 2, 5, 11, 64, 128]:
		manager.resolve_match_group(group, depth)
	assert_true(scores[1] < scores[0])
	assert_true(scores[2] < scores[1])
	assert_true(scores[3] < scores[2])
	assert_equal(scores[4], scores[3])
	assert_equal(scores[5], scores[3])
	assert_true(is_equal_approx(DeckManager.cascade_score_scale(1), 1.0))
	assert_true(is_equal_approx(DeckManager.cascade_score_scale(12), 0.3))
	assert_true(is_equal_approx(DeckManager.cascade_score_scale(64), 0.3))


func test_card_descriptions_and_art_match_gameplay() -> void:
	var palettes := ["#e65760", "#539ed1", "#65aa75", "#dfaf49", "#9b7dc2", "#dd8350"]
	var custom_art := [&"thermal_reactor", &"ice_bank", &"condenser", &"red_overload", &"blessed_jackpot"]
	for card in CardCatalog.all_cards():
		assert_false(card.description.contains("."), String(card.id) + " description has no dots")
		assert_false(card.description.contains("фишки нельзя двигать"), "frost does not block movement")
		if card.color >= 0 and not card.id in custom_art:
			var art := FileAccess.get_file_as_string("res://assets/cards/%s.svg" % card.id)
			assert_true(art.contains(palettes[card.color]), String(card.id) + " art uses gameplay color")
			assert_false(art.contains("#9b87be"), String(card.id) + " art has no fallback purple")
	assert_true(CardCatalog.get_card(&"purple_surge").description.to_lower().contains("после падения"))
	assert_false(CardCatalog.get_card(&"purple_surge").description.contains("за каждый шаг"))


func test_relic_feedback_reports_only_real_bonuses_without_changing_score() -> void:
	var state := RunState.new()
	state.deck = [&"red_orb"]
	state.relic_ids = [&"orange_spark", &"red_pulse", &"iron_ingot", &"stone_heart", &"red_lens"]
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, [])
	var group := _line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE)
	var first := manager.resolve_match_group(group, 1, false)
	var feedback: Array[StringName] = []
	for entry in first:
		if entry.get("event") == "relic_triggered": feedback.append(entry["relic_id"])
	assert_equal(feedback, [&"red_lens"])
	assert_equal(_find_log(first, "score_calculated")["score"], 90)
	var second := manager.resolve_match_group(group, 2, false)
	feedback.clear()
	for entry in second:
		if entry.get("event") == "relic_triggered": feedback.append(entry["relic_id"])
	assert_true(feedback.has(&"iron_ingot"))
	assert_true(feedback.has(&"stone_heart"))
	assert_false(feedback.has(&"orange_spark"))
	assert_false(feedback.has(&"red_pulse"))
	assert_equal(_find_log(second, "score_calculated")["chips"], 45)
	assert_equal(_find_log(second, "score_calculated")["mult"], 4.0)


func test_repeated_card_relic_feedback_requires_an_actual_repeat() -> void:
	var state := RunState.new()
	state.deck = [&"red_laser", &"green_growth"]
	state.relic_ids = [&"red_lens", &"rainbow_prism"]
	var manager := _manager(GridManager.new(Vector2i(4, 4)), state, [])
	var group := _line_group(GridManager.PieceType.RED, MatchThreeLogic.Tier.BASE)
	assert_false(_has_log(manager.resolve_match_group(group, 1, false), "relic_triggered"), "an unusable red card does not light the lens")
	state.deck = [&"rainbow_bridge", &"green_growth"]
	group.tier = MatchThreeLogic.Tier.RARE
	group.cells.append_array([Vector2i(3, 0), Vector2i(4, 0)])
	var logs := manager.resolve_match_group(group, 1, false)
	var ids: Array[StringName] = []
	for entry in logs:
		if entry.get("event") == "relic_triggered": ids.append(entry["relic_id"])
	assert_equal(ids, [&"rainbow_prism"])


func test_color_set_stops_growing_after_three_cards() -> void:
	for color in GridManager.PIECE_TYPES:
		var cards: Array[CardResource] = []
		for count in range(1, 7):
			var card := CardResource.new()
			card.color = color
			cards.append(card)
			var bonus := DeckManager._color_set_bonus(color, cards)
			var mult_color := color == GridManager.PieceType.RED or color == GridManager.PieceType.PURPLE
			assert_equal(int(bonus["count"]), count)
			assert_equal(int(bonus["chips"]), 15 if count >= 3 and not mult_color else 0)
			assert_equal(int(bonus["mult"]), 1 if count >= 3 and mult_color else 0)
