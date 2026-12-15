extends "res://tests/balance_rare_builder.gd"

# Exploratory purchase policy. Future weight is a research assumption, not an
# observed probability: eight broken ice cells and four surplus charges.
func _deck_strength(state: RunState) -> float:
	var usual := super._deck_strength(state)
	if not state.deck.has(&"thermal_reactor") and not state.deck.has(&"ice_bank") and not state.deck.has(&"condenser"):
		return usual
	var future := RunState.from_dict(state.to_dict())
	for index in future.deck.size():
		if future.deck[index] == &"ice_bank":
			future.card_progress[index]["ice_chips"] = int(future.card_progress[index].get("ice_chips", 0)) + 16
		elif future.deck[index] == &"condenser":
			future.card_progress[index]["reserve"] = 4
	future.discharge_condenser()
	var deck := DeckManager.new(null, null, future)
	var future_score := 0.0
	for color in GridManager.PIECE_TYPES:
		for size in [3, 4]:
			var group := MatchThreeLogic.MatchGroup.new()
			group.piece_type = color
			for x in size: group.cells.append(Vector2i(x, 0))
			group.tier = MatchThreeLogic.Tier.BASE if size == 3 else MatchThreeLogic.Tier.ENHANCED
			# Remove the universal cascade bonus from this purchase estimate.
			future_score += float(deck.preview_match_group(group, 5).get("score", 0)) / DeckManager.cascade_score_scale(5)
	return usual * 0.8 + (future_score / 12.0) * 0.2
