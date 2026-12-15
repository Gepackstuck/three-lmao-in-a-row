extends "res://tests/balance_sim.gd"

# Exploratory purchase policy: include five-cell groups without changing play.
# 20% is a deliberate research weight, not an estimated match probability.
func _deck_strength(state: RunState) -> float:
	var usual := super._deck_strength(state)
	var rare_total := 0.0
	var weight_sum := 0.0
	var color_counts: Dictionary = {}
	for id in state.deck:
		var card := CardCatalog.get_card(id)
		if card != null and card.color >= 0:
			color_counts[card.color] = int(color_counts.get(card.color, 0)) + 1
	var deck := DeckManager.new(null, null, state, EventRNG.new(0, 1), Callable(), null)
	for color in GridManager.PIECE_TYPES:
		var group := MatchThreeLogic.MatchGroup.new()
		group.piece_type = color
		group.tier = MatchThreeLogic.Tier.RARE
		group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
		var weight := 1.0 + float(int(color_counts.get(color, 0))) * 2.0
		rare_total += float(deck.preview_match_group(group).get("score", 0)) * weight
		weight_sum += weight
	return usual * 0.8 + (rare_total / maxf(weight_sum, 1.0)) * 0.2
