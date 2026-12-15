extends TestCase

func group(color: int = GridManager.PieceType.BLUE) -> MatchThreeLogic.MatchGroup:
	var result := MatchThreeLogic.MatchGroup.new()
	result.piece_type = color
	result.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	result.tier = MatchThreeLogic.Tier.BASE
	return result

func score(deck: DeckManager, match_group: MatchThreeLogic.MatchGroup, depth: int = 1) -> Dictionary:
	for event in deck.resolve_match_group(match_group, depth, false):
		if event.get("event", "") == "score_calculated": return event
	return {}

func test_reactor_depth_reset_and_duplicates() -> void:
	var state := RunState.new()
	state.deck = [&"thermal_reactor", &"red_orb"]
	var deck := DeckManager.new(null, null, state)
	var red := group(GridManager.PieceType.RED)
	assert_equal(score(deck, red, 3)["engine_scale"], 1.0)
	assert_true(is_equal_approx(score(deck, red, 4)["engine_scale"], 1.15))
	assert_true(is_equal_approx(score(deck, red, 10)["mult"], 4.1))
	assert_equal(score(deck, red, 10)["score"], 233, "fractional mult and cascade scale round down once per stage")
	assert_equal(score(deck, red, 1)["score"], 60, "next turn does not inherit depth")
	state.add_card(&"thermal_reactor")
	assert_true(is_equal_approx(score(deck, red, 4)["engine_scale"], 1.15 * 1.15))
	assert_equal(deck.preview_match_group(red, 4)["score"], score(deck, red, 4)["score"])

func test_bank_real_clear_preview_and_no_interest_on_expiry() -> void:
	var state := RunState.new()
	state.deck = [&"ice_bank"]
	var grid := GridManager.new(Vector2i(3, 3))
	for cell in group().cells: grid.set_piece(cell, GridManager.PieceType.BLUE)
	grid.freeze_cell(Vector2i.ZERO, 2)
	grid.freeze_cell(Vector2i(1, 0), 1)
	var deck := DeckManager.new(grid, null, state)
	var before := state.to_dict()
	var preview := deck.preview_match_group(group())
	assert_equal(state.to_dict(), before, "preview does not grow the bank")
	MatchThreeLogic.clear_matches(grid, [group()])
	assert_equal(state.card_progress[0]["ice_chips"], 4)
	assert_equal(score(deck, group())["score"], preview["score"])
	grid.clear_piece(Vector2i.ZERO)
	assert_equal(state.card_progress[0]["ice_chips"], 4, "same deletion cannot pay twice")
	grid.set_piece(Vector2i.ZERO, GridManager.PieceType.BLUE)
	grid.freeze_cell(Vector2i.ZERO, 1)
	grid.tick_cell_statuses()
	assert_equal(state.card_progress[0]["ice_chips"], 4, "natural thaw gives no deposit")
	grid.freeze_cell(Vector2i.ZERO, 2)
	grid.clear_piece(Vector2i.ZERO)
	assert_equal(state.card_progress[0]["ice_chips"], 6, "utility and sweep deletions also count")

func test_individual_banks_survive_reordering_save_and_sale() -> void:
	var state := RunState.new()
	state.add_card(&"ice_bank")
	state.record_frozen_clear(Vector2i.ZERO)
	state.add_card(&"ice_bank")
	state.record_frozen_clear(Vector2i.ONE)
	assert_equal(state.card_progress[0]["ice_chips"], 4)
	assert_equal(state.card_progress[1]["ice_chips"], 2)
	state.move_card(0, 1)
	assert_equal(state.card_progress[0]["ice_chips"], 2)
	var saved := state.to_dict()
	var restored := RunState.from_dict(JSON.parse_string(JSON.stringify(saved)))
	assert_equal(restored.card_progress, state.card_progress)
	state.remove_card_at(0)
	assert_equal(state.card_progress[0]["ice_chips"], 4)
	state.replace_card(&"ice_bank", &"red_orb")
	assert_equal(state.card_progress[0].get("ice_chips", 0), 0)
	state.restore_from_dict(saved)
	assert_equal(state.card_progress[0]["ice_chips"], 2, "undo restores exact instances")
	assert_equal(state.card_progress[1]["ice_chips"], 4)

func test_condenser_only_banks_overflow_and_discharges_once() -> void:
	var state := RunState.new()
	state.deck = [&"condenser"]
	state.gravity_charges = 1
	assert_equal(state.add_gravity_charges(4), 2)
	assert_equal(state.card_progress[0]["reserve"], 2)
	state.add_gravity_charges(99)
	assert_equal(state.card_progress[0]["reserve"], 12)
	var saved := state.to_dict()
	state.begin_engine_turn()
	assert_equal(state.engine_score_multiplier(1), 1.0, "ordinary swaps cannot use reserve")
	assert_equal(state.discharge_condenser(), 4.0)
	assert_equal(state.card_progress[0]["reserve"], 0)
	assert_equal(state.engine_score_multiplier(8), 4.0)
	assert_equal(state.free_rotations_remaining, 0, "discharge grants no action")
	state.add_gravity_charges(3)
	assert_equal(state.card_progress[0]["reserve"], 3)
	assert_equal(state.discharge_multiplier, 4.0, "new charge does not enlarge current discharge")
	state.begin_engine_turn()
	assert_equal(state.discharge_multiplier, 1.0)
	state.restore_from_dict(saved)
	assert_equal(state.card_progress[0]["reserve"], 12, "undo restores spent reserve")
	assert_equal(state.discharge_multiplier, 1.0)

func test_legacy_save_and_invalid_progress_are_safe() -> void:
	var state := RunState.from_dict({"deck": ["ice_bank", "condenser"], "card_progress": [{"id": "red_orb", "ice_chips": 9999}, {"id": "condenser", "reserve": 999}]})
	assert_equal(state.card_progress[0]["ice_chips"], 0)
	assert_equal(state.card_progress[1]["reserve"], 12)
	state = RunState.from_dict({"deck": ["red_orb", "ice_bank"]})
	assert_equal(state.card_progress.size(), 2)
	assert_equal(state.card_progress[1]["ice_chips"], 0)
