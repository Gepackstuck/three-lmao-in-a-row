extends SceneTree

# A controlled scoring probe, not a run or an estimate of build availability.
# Utility effects, board preparation, acquisition cost and survival are excluded.
var _evaluations := 0
var _best: Array[Dictionary] = []

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ids := CardCatalog.get_card_ids()
	var shells: Array[Array] = [
		[&"rainbow_bridge", &"red_frenzy", &"glass_edge", &"yellow_bolt"],
		[&"red_orb", &"red_ember", &"red_frenzy", &"red_mirror"],
	]
	for shell_index in shells.size():
		for first in ids.size():
			for second in range(first, ids.size()):
				var state := RunState.new()
				for id in shells[shell_index]:
					state.deck.append(id)
				state.deck.append(ids[first])
				state.deck.append(ids[second])
				state.relic_ids.append(&"rainbow_prism" if shell_index == 0 else &"red_lens")
				var deck := DeckManager.new(null, null, state, EventRNG.new(42, 1), Callable(), null)
				for color in GridManager.PIECE_TYPES:
					var group := MatchThreeLogic.MatchGroup.new()
					group.piece_type = color
					group.tier = MatchThreeLogic.Tier.RARE
					group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
					for depth in [1, 11]:
						for glass in [0, 1]:
							for event in deck.resolve_match_group(group, depth, false, {"rainbow": 0, "glass": glass}):
								if event.get("event", "") != "score_calculated":
									continue
								_evaluations += 1
								var score := int(event.get("score", 0))
								if _best.size() >= 20 and score <= int(_best[-1]["score"]):
									continue
								_best.append({"score": score, "chips": event.get("chips"), "mult": event.get("mult"),
									"deck": state.deck.duplicate(), "relics": state.relic_ids.duplicate(),
									"color": color, "depth": depth, "glass": glass, "shell": shell_index})
								_best.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
								if _best.size() > 20:
									_best.resize(20)
	print(JSON.stringify({"evaluations": _evaluations, "card_count": ids.size(), "top": _best, "controlled_ablation": _ablation_results(), "card_order": _order_results(),
		"note": "Controlled five-cell groups; two fixed shells, two variable slots with duplicates; injected relics and glass. Not full-run simulations."}))
	quit()


func _ablation_results() -> Dictionary:
	var results: Dictionary = {}
	var core: Array[StringName] = [&"rainbow_bridge", &"red_frenzy", &"glass_edge", &"yellow_bolt", &"rainbow_bridge", &"red_frenzy"]
	for variant in ["full", "single_bridge", "no_prism", "no_glass", "first_wave"]:
		var state := RunState.new()
		state.deck = core.duplicate()
		if variant == "single_bridge":
			state.deck[4] = &"red_ember"
		if variant != "no_prism":
			state.relic_ids.append(&"rainbow_prism")
		var group := MatchThreeLogic.MatchGroup.new()
		group.piece_type = GridManager.PieceType.RED
		group.tier = MatchThreeLogic.Tier.RARE
		group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
		var deck := DeckManager.new(null, null, state, EventRNG.new(42, 1), Callable(), null)
		for event in deck.resolve_match_group(group, 1 if variant == "first_wave" else 11, false,
				{"rainbow": 0, "glass": 0 if variant == "no_glass" else 1}):
			if event.get("event", "") == "score_calculated":
				results[variant] = {"score": event.get("score"), "chips": event.get("chips"), "mult": event.get("mult")}
	return results


func _order_results() -> Dictionary:
	var cards: Array[StringName] = [&"rainbow_bridge", &"red_frenzy", &"glass_edge", &"yellow_bolt", &"rainbow_bridge", &"red_frenzy"]
	var permutations: Array[Array] = []
	_permute([], cards, permutations)
	var result := {"orders": permutations.size(), "min_score": 9223372036854775807, "max_score": 0}
	var group := MatchThreeLogic.MatchGroup.new()
	group.piece_type = GridManager.PieceType.RED
	group.tier = MatchThreeLogic.Tier.RARE
	group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0)]
	for order in permutations:
		var state := RunState.new()
		for id in order:
			state.deck.append(id)
		state.relic_ids.append(&"rainbow_prism")
		var deck := DeckManager.new(null, null, state, EventRNG.new(42, 1), Callable(), null)
		for event in deck.resolve_match_group(group, 11, false, {"rainbow": 0, "glass": 1}):
			if event.get("event", "") != "score_calculated":
				continue
			var score := int(event.get("score", 0))
			if score < int(result["min_score"]):
				result["min_score"] = score
				result["min_order"] = order.duplicate()
			if score > int(result["max_score"]):
				result["max_score"] = score
				result["max_order"] = order.duplicate()
	return result


func _permute(prefix: Array, remaining: Array[StringName], output: Array[Array]) -> void:
	if remaining.is_empty():
		output.append(prefix.duplicate())
		return
	var used: Dictionary = {}
	for index in remaining.size():
		var id := remaining[index]
		if used.has(id):
			continue
		used[id] = true
		var rest := remaining.duplicate()
		rest.remove_at(index)
		var next := prefix.duplicate()
		next.append(id)
		_permute(next, rest, output)
