extends RefCounted

const MAX_CASCADE_STEPS := 64
const SCAN_OFFSETS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]


static func is_passable(
	data: FloorData,
	run_state: RunState,
	target_score: int,
	turn_limit: int,
	seed_value: int
) -> bool:
	if data == null or run_state == null:
		return true
	if target_score <= 0 or turn_limit <= 0:
		return false
	var grid := data.create_grid()
	var sim_state := RunState.from_dict(run_state.to_dict())
	var event_rng := EventRNG.new(seed_value, data.floor_number)
	var logic := MatchThreeLogic.new(event_rng.get_rng())
	var gravity := GravityController.new(10)
	gravity.force_direction(data.initial_gravity_direction)
	var gravity_vector := gravity.get_gravity_vector()
	var deck_manager := DeckManager.new(grid, gravity, sim_state, event_rng)
	for modifier in data.modifiers:
		match modifier.effect_type:
			FloorModifier.EffectType.BANE_COLOR:
				deck_manager.banned_color = modifier.color
			FloorModifier.EffectType.MIN_GROUP_FOUR:
				deck_manager.min_group_size = maxi(deck_manager.min_group_size, modifier.effect_value)
	var total_score := 0
	for _turn in turn_limit:
		var best_move := _find_best_move(grid, deck_manager, sim_state)
		if best_move.size() < 2:
			return false
		grid.swap(best_move[0], best_move[1])
		total_score += _resolve_cascades(grid, deck_manager, logic, gravity_vector, sim_state)
		if total_score >= target_score:
			return true
	return total_score >= target_score


static func _resolve_cascades(
	grid: GridManager,
	deck_manager: DeckManager,
	logic: MatchThreeLogic,
	gravity_vector: Vector2i,
	sim_state: RunState
) -> int:
	var total := 0
	var cascade_depth := 0
	while cascade_depth < MAX_CASCADE_STEPS:
		var matches := MatchThreeLogic.find_matches(grid)
		if matches.is_empty():
			break
		cascade_depth += 1
		var distinct_colors: Dictionary = {}
		var frozen_cleared := 0
		for match_group in matches:
			distinct_colors[match_group.piece_type] = true
			for cell in match_group.cells:
				if grid.is_frozen(cell) and grid.get_piece(cell) == match_group.piece_type:
					frozen_cleared += 1
		MatchThreeLogic.clear_matches(grid, matches)
		for match_group in matches:
			var logs := deck_manager.resolve_match_group(match_group, cascade_depth, false)
			for entry in logs:
				if str(entry.get("event", "")) == "score_calculated":
					total += int(entry.get("score", 0))
		var group_count := matches.size()
		var color_count := distinct_colors.size()
		if group_count >= 2 or color_count >= 2:
			var combo_bonus := 15 * maxi(group_count - 1, 0) + 25 * maxi(color_count - 1, 0)
			if cascade_depth > 1:
				combo_bonus = maxi(floori(float(combo_bonus) / float(cascade_depth)), 1)
			total += combo_bonus
		if frozen_cleared > 0:
			var ice_multiplier := 20 + sim_state.ice_break_bonus_extra
			total += frozen_cleared * ice_multiplier
		if cascade_depth >= 2 and sim_state.cascade_score_bonus > 0:
			total += sim_state.cascade_score_bonus
		GravityController.compact_grid(grid, gravity_vector)
		logic.refill(grid)
	return total


static func _find_best_move(
	grid: GridManager,
	deck_manager: DeckManager,
	sim_state: RunState
) -> Array:
	var best_score := -1
	var best_score_with_mult := -1
	var best_move: Array = []
	for y in grid.height:
		for x in grid.width:
			var first := Vector2i(x, y)
			if grid.is_empty(first) or grid.is_immovable(first):
				continue
			for offset in SCAN_OFFSETS:
				var second := first + offset
				if not grid.is_valid_position(second):
					continue
				if grid.is_empty(second) or grid.is_immovable(second):
					continue
				if grid.get_piece(first) == grid.get_piece(second):
					continue
				grid.swap(first, second)
				if not MatchThreeLogic.has_match_at(grid, first) \
						and not MatchThreeLogic.has_match_at(grid, second):
					grid.swap(first, second)
					continue
				var matches := MatchThreeLogic.find_matches(grid)
				var move_score := 0
				var move_mult := 0
				var frozen_bonus := 0
				for match_group in matches:
					var preview := deck_manager.preview_match_group(match_group)
					move_score += int(preview.get("score", 0))
					move_mult += int(preview.get("mult", 1))
					for cell in match_group.cells:
						if grid.is_frozen(cell):
							frozen_bonus += 20 + sim_state.ice_break_bonus_extra
				move_score += frozen_bonus
				grid.swap(first, second)
				if move_score > best_score or (move_score == best_score and move_mult > best_score_with_mult):
					best_score = move_score
					best_score_with_mult = move_mult
					best_move = [first, second]
	return best_move
