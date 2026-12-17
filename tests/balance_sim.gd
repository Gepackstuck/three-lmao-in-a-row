extends SceneTree

const RunManagerScript := preload("res://scripts/run/run_manager.gd")

var _seed_offset := 0
var _agent := "greedy"
var _agent_rng := RandomNumberGenerator.new()
var _records: FileAccess
var _max_turn_score := 0
var _max_depth := 0
var _cascade_cap_hits := 0
var _best_turn: Dictionary = {}
var _runs_per_combo := 2
var _deck_filter: Array[String] = []
var _stake_filter: Array[int] = []
var _policy := "normal"
var _shard := 0
var _shards := 1
var _pick_counts: Dictionary = {}
var _relic_counts: Dictionary = {}
var _skip_counts: int = 0
var _tag_counts: Dictionary = {}
var _death_floors: Dictionary = {}
var _top_scores: Array[int] = []
var _dilemma_counts: Dictionary = {}
var _boss_deaths: Dictionary = {}
var _trace_seed := -1
var _trace_stake := 0
var _trace_deck := "base"
var _override_cards: Array[StringName] = []
var _override_relics: Array[StringName] = []
var _gold_spent_sum: int = 0
var _shop_purchase_sum: int = 0
var _final_gold_sum: int = 0
var _dilemma_gold_spent_sum: int = 0
var _card_runs: Dictionary = {}
var _card_wins: Dictionary = {}
var _relic_runs: Dictionary = {}
var _relic_wins: Dictionary = {}


func _initialize() -> void:
	_parse_args()
	_run.call_deferred()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed-offset="):
			_seed_offset = maxi(int(arg.substr(14)), 0)
		elif arg.begins_with("--agent="):
			_agent = arg.substr(8)
		elif arg.begins_with("--records="):
			_records = FileAccess.open(arg.substr(10), FileAccess.WRITE)
			if _records == null:
				push_error("Cannot open records file")
				quit(2)
		elif arg.begins_with("--runs="):
			_runs_per_combo = maxi(int(arg.substr(7)), 1)
		elif arg.begins_with("--decks="):
			for part in arg.substr(8).split(",", false):
				_deck_filter.append(part.strip_edges())
		elif arg.begins_with("--stakes="):
			for part in arg.substr(9).split(",", false):
				if part.strip_edges().is_valid_int():
					_stake_filter.append(int(part.strip_edges()))
		elif arg.begins_with("--policy="):
			_policy = arg.substr(9).strip_edges()
		elif arg.begins_with("--shard="):
			_shard = maxi(int(arg.substr(8)), 0)
		elif arg.begins_with("--shards="):
			_shards = maxi(int(arg.substr(9)), 1)
		elif arg.begins_with("--trace-seed="):
			_trace_seed = int(arg.substr(13))
		elif arg.begins_with("--trace-stake="):
			_trace_stake = int(arg.substr(14))
		elif arg.begins_with("--trace-deck="):
			_trace_deck = arg.substr(13).strip_edges()
		elif arg.begins_with("--set-cards="):
			_override_cards = _strings_to_ids(arg.substr(12).split(",", false))
		elif arg.begins_with("--extra-relics="):
			_override_relics = _strings_to_ids(arg.substr(15).split(",", false))


func _run() -> void:
	if not ["greedy", "random", "largest"].has(_agent) or _shard >= _shards:
		push_error("Invalid agent or shard")
		quit(2)
		return
	if _trace_seed >= 0:
		var trace_outcome := _simulate_run(
			RunSetupCatalog.deck_by_id(StringName(_trace_deck)),
			_trace_stake,
			_trace_seed
		)
		print("TRACE OUTCOME: ", trace_outcome)
		quit(0)
		return
	print("BALANCE SIM: %d runs per deck/stake, policy=%s agent=%s seed_offset=%d" % [_runs_per_combo, _policy, _agent, _seed_offset])
	var header := "deck            stake | runs wins  win%   avg_floor best_floor avg_score"
	print(header)
	for deck in RunSetupCatalog.all_decks():
		var deck_id: StringName = deck.get("id", &"base")
		if not _deck_filter.is_empty() and not _deck_filter.has(String(deck_id)):
			continue
		for stake in RunSetupCatalog.all_stakes():
			var level := int(stake.get("level", 0))
			if not _stake_filter.is_empty() and not _stake_filter.has(level):
				continue
			var wins_total := 0
			var floor_sum := 0
			var best_floor_value := 0
			var score_sum := 0
			var run_count := 0
			for run_index in range(_shard, _runs_per_combo, _shards):
				var seed_value := 100000 + (run_index + _seed_offset) * 7919 + level * 131 + RunSetupCatalog.deck_index(deck_id) * 1009
				var outcome := _simulate_run(deck, level, seed_value)
				run_count += 1
				if bool(outcome.get("victory", false)):
					wins_total += 1
				var cleared := int(outcome.get("floors", 0))
				if not bool(outcome.get("victory", false)):
					var death_floor := mini(cleared + 1, 12)
					_death_floors[death_floor] = int(_death_floors.get(death_floor, 0)) + 1
				var run_score := int(outcome.get("score", 0))
				if _top_scores.size() < 8:
					_top_scores.append(run_score)
					_top_scores.sort_custom(func(a: int, b: int) -> bool: return a > b)
				elif run_score > _top_scores[_top_scores.size() - 1]:
					_top_scores[_top_scores.size() - 1] = run_score
					_top_scores.sort_custom(func(a: int, b: int) -> bool: return a > b)
				floor_sum += cleared
				best_floor_value = maxi(best_floor_value, cleared)
				score_sum += int(outcome.get("score", 0))
			var runs := maxi(run_count, 1)
			print("%-16s A%d    | %4d %4d %5.1f%% %9.2f %10d %9d" % [
				String(deck_id).to_upper(),
				level,
				runs,
				wins_total,
				float(wins_total) * 100.0 / float(runs),
				float(floor_sum) / float(runs),
				best_floor_value,
				score_sum / runs,
			])
	print("")
	print("DEATHS BY FLOOR: " + str(_death_floors))
	print("TOP SCORES: " + str(_top_scores))
	print("DILEMMAS: " + str(_dilemma_counts))
	print("BOSS DEATHS: " + str(_boss_deaths))
	var total_runs := 0
	for deck in RunSetupCatalog.all_decks():
		var deck_id: StringName = deck.get("id", &"base")
		if not _deck_filter.is_empty() and not _deck_filter.has(String(deck_id)):
			continue
		for stake in RunSetupCatalog.all_stakes():
			var level := int(stake.get("level", 0))
			if not _stake_filter.is_empty() and not _stake_filter.has(level):
				continue
			total_runs += maxi(_runs_per_combo - _shard + _shards - 1, 0) / _shards
	if total_runs > 0:
		print("GOLD: avg_final=%.1f avg_spent=%.1f avg_shop_purchases=%.2f avg_dilemma_spent=%.1f" % [
			float(_final_gold_sum) / float(total_runs),
			float(_gold_spent_sum) / float(total_runs),
			float(_shop_purchase_sum) / float(total_runs),
			float(_dilemma_gold_spent_sum) / float(total_runs),
		])
	_print_pick_stats()
	_print_ownership_stats()
	quit(0)


func _print_pick_stats() -> void:
	if _pick_counts.is_empty():
		return
	if _skip_counts > 0:
		print("")
		print("SKIPS: %d" % _skip_counts)
		for tag_key in _tag_counts.keys():
			print("  %-16s %d" % [str(tag_key), int(_tag_counts[tag_key])])
	print("")
	print("TOP PICKS")
	var card_entries: Array[Dictionary] = []
	for key in _pick_counts.keys():
		card_entries.append({"key": str(key), "count": int(_pick_counts[key])})
	card_entries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return int(first["count"]) > int(second["count"])
	)
	for index in mini(card_entries.size(), 12):
		print("  %-24s %d" % [str(card_entries[index]["key"]), int(card_entries[index]["count"])])
	if _relic_counts.is_empty():
		return
	var relic_entries: Array[Dictionary] = []
	for key in _relic_counts.keys():
		relic_entries.append({"key": str(key), "count": int(_relic_counts[key])})
	relic_entries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return int(first["count"]) > int(second["count"])
	)
	for index in mini(relic_entries.size(), 8):
		print("  RELIC %-18s %d" % [str(relic_entries[index]["key"]), int(relic_entries[index]["count"])])


func _print_ownership_stats() -> void:
	if _card_runs.is_empty():
		return
	print("")
	print("CARD WIN RATES (owned at end)")
	var card_entries: Array[Dictionary] = []
	for key in _card_runs.keys():
		var runs := int(_card_runs[key])
		if runs < 5:
			continue
		card_entries.append({
			"key": str(key),
			"runs": runs,
			"wins": int(_card_wins.get(key, 0)),
			"rate": float(int(_card_wins.get(key, 0))) * 100.0 / float(runs),
		})
	card_entries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return int(first["runs"]) > int(second["runs"])
	)
	for index in mini(card_entries.size(), 20):
		var entry: Dictionary = card_entries[index]
		print("  %-22s %5d %5.1f%%" % [str(entry["key"]), int(entry["runs"]), float(entry["rate"])])
	if _relic_runs.is_empty():
		return
	print("RELIC WIN RATES (owned at end)")
	var relic_entries: Array[Dictionary] = []
	for key in _relic_runs.keys():
		var runs := int(_relic_runs[key])
		if runs < 5:
			continue
		relic_entries.append({
			"key": str(key),
			"runs": runs,
			"wins": int(_relic_wins.get(key, 0)),
			"rate": float(int(_relic_wins.get(key, 0))) * 100.0 / float(runs),
		})
	relic_entries.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		return int(second["runs"]) > int(first["runs"])
	)
	for index in mini(relic_entries.size(), 16):
		var entry: Dictionary = relic_entries[index]
		print("  %-22s %5d %5.1f%%" % [str(entry["key"]), int(entry["runs"]), float(entry["rate"])])


func _simulate_run(deck: Dictionary, stake_level: int, seed_value: int) -> Dictionary:
	_max_turn_score = 0
	_max_depth = 0
	_cascade_cap_hits = 0
	_best_turn = {}
	_agent_rng.seed = hash([seed_value, "balance_agent"])
	var manager = RunManagerScript.new()
	var cards: Array[StringName] = []
	var deck_id: StringName = deck.get("id", &"base")
	var raw_cards: Array = deck.get("cards", [])
	for card_value in raw_cards:
		cards.append(StringName(str(card_value)))
	if not _override_cards.is_empty():
		cards = _override_cards.duplicate()
	var loadout := {
		"deck": cards,
		"deck_id": deck_id,
		"ascension": stake_level,
		"max_hp": RunState.DEFAULT_MAX_HP,
		"gravity_charges": RunState.DEFAULT_GRAVITY_CHARGES,
		"gold": 0,
		"relics": _override_relics,
		"unlocked_cards": CardCatalog.get_card_ids(),
	}
	manager.start_run(seed_value, loadout)
	var reward_table := RewardTable.new()
	var last_data: FloorData = null
	var floor_results: Array[Dictionary] = []
	while manager.get_run_state() != null:
		if manager.get_phase() == RunManagerScript.RunPhase.RUN_OVER:
			break
		var state: RunState = manager.get_run_state()
		var data: FloorData = manager.get_current_floor()
		if state == null or data == null:
			break
		last_data = data
		var trace_this := _trace_seed >= 0
		if trace_this:
			print("FLOOR %d %s target=%d turns=%d mods=%s boss=%s/%s gold=%d deck=%s relics=%s" % [
				data.floor_number,
				FloorData.FloorType.keys()[int(data.floor_type)],
				manager.get_target_score(),
				manager.get_turn_limit(),
				str(data.get_modifier_ids()),
				String(data.boss_id),
				String(data.boss_mechanic),
				state.gold,
				str(state.deck),
				str(state.relic_ids),
			])
		_play_floor(manager, reward_table, state, data)
		floor_results.append({
			"floor": data.floor_number, "type": int(data.floor_type),
			"target": manager.get_target_score(), "score": manager.get_floor_score(),
			"turns": manager.get_turns_used(), "turn_limit": manager.get_turn_limit(),
			"boss": String(data.boss_id), "hp": state.hp,
		})
		if trace_this:
			var trace_state_after: RunState = manager.get_run_state()
			print("  played: score=%d turns=%d gold=%d" % [
				manager.get_floor_score(),
				manager.get_turns_used(),
				trace_state_after.gold if trace_state_after != null else -1,
			])
		if manager.get_run_state() == null:
			break
		if manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK:
			break
		var cleared_floor := data.floor_number
		var clear_gold := RelicEffects.boosted_gold(
			state,
			FloorGenerator.clear_gold_base(cleared_floor, data.floor_type)
		)
		state.add_gold(clear_gold)
		if trace_this:
			print("  clear_gold=+%d gold=%d" % [clear_gold, state.gold])
		if data.floor_type == FloorData.FloorType.BOSS \
				or data.floor_type == FloorData.FloorType.ELITE:
			var reward_index := _choose_reward_index(reward_table, state, data)
			if reward_index >= 0:
				if trace_this:
					var chosen_reward: RewardOffer = data.reward_options[reward_index]
					print("  reward=%s (%s) options=%s" % [
						String(chosen_reward.id),
						RewardOffer.Type.keys()[int(chosen_reward.type)],
						str(data.reward_options.map(func(offer: RewardOffer) -> String: return String(offer.id))),
					])
				manager.choose_reward(reward_index)
				state = manager.get_run_state()
			else:
				manager.mark_reward_skipped()
			if data.floor_type == FloorData.FloorType.BOSS:
				var gold_before_shop := state.gold
				_shop_phase(manager, reward_table, state, data)
				_gold_spent_sum += maxi(gold_before_shop - state.gold, 0)
				if trace_this:
					print("  shop: spent=%d gold=%d deck=%s relics=%s" % [
						gold_before_shop - state.gold,
						state.gold,
						str(state.deck),
						str(state.relic_ids),
					])
			elif trace_this:
				print("  elite reward gold=%d deck=%s relics=%s" % [
					state.gold,
					str(state.deck),
					str(state.relic_ids),
				])
		else:
			var dilemma_has_offer := DilemmaCatalog.should_offer(state.run_seed, data.floor_number)
			if dilemma_has_offer:
				var gold_before_dilemma := state.gold
				_dilemma_phase(state, data)
				var dilemma_spent := maxi(gold_before_dilemma - state.gold, 0)
				_dilemma_gold_spent_sum += dilemma_spent
				_gold_spent_sum += dilemma_spent
				if trace_this:
					print("  dilemma: gold_delta=%d gold=%d deck=%s relics=%s" % [
						state.gold - gold_before_dilemma,
						state.gold,
						str(state.deck),
						str(state.relic_ids),
					])
			elif trace_this:
				print("  dilemma: none")
			manager.mark_reward_skipped()
			var is_pre_boss := data.floor_number + 1 <= FloorGenerator.FINAL_FLOOR \
				and (data.floor_number + 1) % FloorGenerator.BOSS_FLOOR_INTERVAL == 0
			if is_pre_boss and manager.get_phase() == RunManagerScript.RunPhase.REWARD_PICK:
				var pre_boss_gold := state.gold
				_shop_phase(manager, reward_table, state, data)
				_gold_spent_sum += maxi(pre_boss_gold - state.gold, 0)
		var options: Array[RouteOption] = manager.get_route_options()
		if options.is_empty():
			break
		var chosen := _pick_route(options)
		if chosen.kind == RouteOption.Kind.SKIP:
			_skip_counts += 1
			_tag_counts[str(chosen.tag_id)] = int(_tag_counts.get(str(chosen.tag_id), 0)) + 1
		if trace_this:
			print("  route=%s -> %d tag=%s options=%s" % [
				RouteOption.Kind.keys()[int(chosen.kind)],
				chosen.target_floor,
				String(chosen.tag_id),
				str(options.map(func(option: RouteOption) -> String: return "%s:%d:%s" % [
					RouteOption.Kind.keys()[int(option.kind)],
					option.target_floor,
					String(option.tag_id),
				])),
			])
		manager.advance_through_route(chosen)
	var result: RunResult = manager.get_last_result()
	var outcome := {"victory": false, "floors": 0, "score": 0, "gold": 0}
	if result != null:
		outcome = {
			"victory": result.victory,
			"floors": result.floors_cleared,
			"score": result.final_score,
			"gold": result.final_gold,
		}
		var reported_gold := maxi(result.final_gold, 0)
		if result.victory and last_data != null:
			reported_gold += FloorGenerator.clear_gold_base(last_data.floor_number, last_data.floor_type)
		_final_gold_sum += reported_gold
		var final_deck := _strings_to_ids(result.final_state.get("deck", []))
		var final_relics := _strings_to_ids(result.final_state.get("relic_ids", []))
		for card_id in final_deck:
			var card_key := String(card_id)
			_card_runs[card_key] = int(_card_runs.get(card_key, 0)) + 1
			if result.victory:
				_card_wins[card_key] = int(_card_wins.get(card_key, 0)) + 1
		for relic_id in final_relics:
			var relic_key := String(relic_id)
			_relic_runs[relic_key] = int(_relic_runs.get(relic_key, 0)) + 1
			if result.victory:
				_relic_wins[relic_key] = int(_relic_wins.get(relic_key, 0)) + 1
	if not bool(outcome.get("victory", false)) and last_data != null \
			and last_data.floor_type == FloorData.FloorType.BOSS:
		var boss_key := "%s/%s" % [String(last_data.boss_id), String(last_data.boss_mechanic)]
		_boss_deaths[boss_key] = int(_boss_deaths.get(boss_key, 0)) + 1
	outcome.merge({
		"seed": seed_value, "deck": String(deck_id), "stake": stake_level,
		"policy": _policy, "agent": _agent, "floor_results": floor_results,
		"max_turn_score": _max_turn_score, "max_depth": _max_depth,
		"cascade_cap_hits": _cascade_cap_hits, "best_turn": _best_turn,
		"final_deck": result.final_state.get("deck", []) if result != null else [],
		"final_relics": result.final_state.get("relic_ids", []) if result != null else [],
		"final_engines": result.final_state.get("card_progress", []) if result != null else [],
	})
	if _records != null:
		_records.store_line(JSON.stringify(outcome))
		_records.flush()
	manager.free()
	return outcome


func _play_floor(
	manager,
	reward_table: RewardTable,
	state: RunState,
	data: FloorData
) -> void:
	_consume_pending_route_upgrades(state)
	var pending_turns := state.pending_route_turns
	state.pending_route_turns = 0
	var pending_free_levers := state.pending_route_free_levers
	state.pending_route_free_levers = 0
	var grid: GridManager = data.create_grid()
	var event_rng := EventRNG.new(state.run_seed, data.floor_number)
	for entry in data.special_cells:
		var special_cell := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
		grid.set_special_cell(special_cell, StringName(str(entry.get("kind", ""))))
	for extra_index in RelicEffects.special_cell_extra(state):
		var special_candidates: Array[Vector2i] = []
		for y in grid.height:
			for x in grid.width:
				var candidate := Vector2i(x, y)
				if grid.is_empty(candidate) or grid.is_immovable(candidate) \
						or grid.has_special_cell(candidate):
					continue
				special_candidates.append(candidate)
		if special_candidates.is_empty():
			break
		var picked_cell := special_candidates[event_rng.pick_index(special_candidates.size())]
		var picked_kind := GridManager.SPECIAL_KINDS[
			event_rng.randi_range(0, GridManager.SPECIAL_KINDS.size() - 1)
		]
		grid.set_special_cell(picked_cell, picked_kind)
	var logic := MatchThreeLogic.new(event_rng.get_rng())
	var gravity := GravityController.new(maxi(state.max_gravity_charges, 1))
	gravity.force_direction(data.initial_gravity_direction)
	gravity.charges = state.gravity_charges
	var freeze_rng := RandomNumberGenerator.new()
	freeze_rng.seed = hash([state.run_seed, data.floor_number, "sim_freeze"])
	var banned_color := -1
	var min_group := MatchThreeLogic.MIN_MATCH_LENGTH
	var weak_group_scale := 0.0
	var color_goal_color := -1
	var color_goal_target := 0
	var color_goal_progress := 0
	var color_goal_rewarded := false
	var color_goal_state: Dictionary = {}
	var cascade_bonus := 0
	var lever_max := 1
	var free_rotations := 0
	var lever_blocked := false
	var floor_free := false
	var start_frozen := 0
	for modifier in data.modifiers:
		match modifier.effect_type:
			FloorModifier.EffectType.BANE_COLOR:
				banned_color = modifier.color
			FloorModifier.EffectType.MIN_GROUP_FOUR:
				min_group = 4
				weak_group_scale = 0.75
			FloorModifier.EffectType.IMMOVABLE_COLOR:
				for y in grid.height:
					for x in grid.width:
						var cell := Vector2i(x, y)
						if grid.get_piece(cell) == modifier.color:
							grid.freeze_cell(cell, 999)
			FloorModifier.EffectType.START_FROZEN:
				start_frozen = maxi(modifier.effect_value, 1)
			FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
				color_goal_color = modifier.color
				color_goal_target = maxi(modifier.effect_value, 1)
			FloorModifier.EffectType.FREE_ROTATION:
				floor_free = true
			FloorModifier.EffectType.CASCADE_CHARGE_BONUS:
				cascade_bonus += maxi(modifier.effect_value, 1)
			FloorModifier.EffectType.BLOCK_LEVER:
				lever_blocked = true
	color_goal_state = {
		"color": color_goal_color,
		"target": color_goal_target,
		"progress": 0,
		"rewarded": false,
		"floor_number": data.floor_number,
	}
	var boss_mechanic: StringName = &""
	var boss_param := 0
	if data.floor_type == FloorData.FloorType.BOSS:
		boss_mechanic = data.boss_mechanic
		boss_param = data.boss_param
		match boss_mechanic:
			BossCatalog.MECHANIC_BAN_COLOR:
				if data.boss_color >= 0:
					banned_color = data.boss_color
			BossCatalog.MECHANIC_FREEZE_ROW:
				if boss_param >= 0 and boss_param < grid.height:
					for x in grid.width:
						var row_cell := Vector2i(x, boss_param)
						if not grid.is_empty(row_cell):
							grid.freeze_cell(row_cell, 2)
			BossCatalog.MECHANIC_FREEZE_CELLS:
				start_frozen += maxi(boss_param, 1)
			BossCatalog.MECHANIC_MIN_GROUP_FOUR:
				min_group = 4
				weak_group_scale = 0.5
			BossCatalog.MECHANIC_BLOCK_LEVER:
				lever_blocked = true
			_:
				pass
	var has_free := RelicEffects.has_free_rotation(state) or floor_free or pending_free_levers > 0
	lever_max = 1 + (1 if (RelicEffects.has_free_rotation(state) or floor_free) else 0) + pending_free_levers
	var lever_uses_left := 0 if lever_blocked else lever_max
	if has_free:
		free_rotations = maxi(RelicEffects.free_rotations_per_floor(state), lever_max)
		state.free_rotations_remaining = free_rotations
	_apply_start_frozen(grid, start_frozen, freeze_rng)
	var deck := DeckManager.new(
		grid,
		gravity,
		state,
		event_rng,
		func(points: int) -> void: manager.add_score(points),
		null
	)
	deck.banned_color = banned_color
	deck.min_group_size = min_group
	deck.weak_group_score_scale = weak_group_scale
	manager.grant_extra_turns(RelicEffects.extra_turns_per_floor(state) + pending_turns)
	var max_turns: int = manager.get_turn_limit() + 20
	var turns_played := 0
	while manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE and turns_played < max_turns:
		turns_played += 1
		state.begin_engine_turn()
		if PuzzleStateValidator.is_soft_locked(grid):
			var repair := PuzzleStateValidator.find_repair_change(grid)
			if not repair.is_empty():
				grid.set_piece(repair["cell"], repair["piece_type"])
		var score_before: int = manager.get_floor_score()
		var best := _find_best_swap(grid, deck)
		var want_lever := false
		if lever_uses_left > 0 and (state.gravity_charges > 0 or state.free_rotations_remaining > 0):
			var turns_left: int = manager.get_turn_limit() - manager.get_turns_used()
			want_lever = best.is_empty() or (turns_left <= 1 and manager.get_floor_score() < manager.get_target_score())
			if state.condenser_reserve_total() >= 4 and _agent == "greedy":
				want_lever = want_lever or (manager.get_target_score() - manager.get_floor_score() > int(best.get("score", 0)) * 2)
		var used_lever := false
		if want_lever and not lever_blocked:
			used_lever = _use_lever(manager, state, grid, gravity, logic, deck, event_rng, cascade_bonus, color_goal_state)
		if used_lever:
			lever_uses_left -= 1
		elif not best.is_empty():
			var from: Vector2i = best["from"]
			var to: Vector2i = best["to"]
			grid.swap(from, to)
			_resolve_cascades(manager, state, grid, gravity, logic, deck, banned_color, min_group, cascade_bonus, color_goal_state)
		else:
			var first_swap := _find_any_swap(grid)
			if not first_swap.is_empty():
				grid.swap(first_swap["from"], first_swap["to"])
				_resolve_cascades(manager, state, grid, gravity, logic, deck, banned_color, min_group, cascade_bonus, color_goal_state)
		var turn_score: int = manager.get_floor_score() - score_before
		if turn_score > _max_turn_score:
			_max_turn_score = turn_score
			_best_turn = {"floor": data.floor_number, "turn": turns_played,
				"points": turn_score, "target": manager.get_target_score(),
				"deck": state.deck.duplicate(), "relics": state.relic_ids.duplicate(), "engines": state.card_progress.duplicate(true), "discharge": state.discharge_multiplier}
		state.begin_engine_turn()
		grid.tick_cell_statuses()
		manager.finish_turn()
		if manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE:
			match boss_mechanic:
				BossCatalog.MECHANIC_CHARGE_DRAIN:
					state.drain_gravity_charges(maxi(boss_param, 1))
				BossCatalog.MECHANIC_GRAVITY_SHIFT:
					var period := maxi(boss_param, 1)
					if manager.get_turns_used() % period == 0:
						var next_direction := _next_gravity_direction(gravity.current_dir)
						gravity.force_direction(next_direction)
				_:
					pass
		if manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE \
				and manager.get_turns_used() >= manager.get_turn_limit() \
				and manager.get_floor_score() < manager.get_target_score():
			if RelicEffects.try_cheat_death(state):
				manager.grant_extra_turns(1)
			else:
				manager.apply_damage(9999)
				return
		if manager.get_run_state() == null:
			return
		state = manager.get_run_state()
		if manager.get_phase() != RunManagerScript.RunPhase.FLOOR_ACTIVE:
			break
	if manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE \
			and manager.get_turns_used() >= manager.get_turn_limit() \
			and manager.get_floor_score() < manager.get_target_score():
		if RelicEffects.try_cheat_death(state):
			manager.grant_extra_turns(1)
		else:
			manager.apply_damage(9999)


func _next_gravity_direction(direction: GravityController.Direction) -> GravityController.Direction:
	match direction:
		GravityController.Direction.DOWN:
			return GravityController.Direction.RIGHT
		GravityController.Direction.RIGHT:
			return GravityController.Direction.UP
		GravityController.Direction.UP:
			return GravityController.Direction.LEFT
	return GravityController.Direction.DOWN


func _consume_pending_route_upgrades(state: RunState) -> void:
	var remaining := state.pending_route_upgrades
	state.pending_route_upgrades = 0
	while remaining > 0:
		remaining -= 1
		var best_index := -1
		var best_gain := 0.0
		for card_index in state.deck.size():
			var card_id := state.deck[card_index]
			var upgraded_id := RewardTable.upgraded_card_id(card_id)
			if upgraded_id == &"":
				continue
			var before := _deck_strength(state)
			var probe := RunState.from_dict(state.to_dict())
			probe.deck[card_index] = upgraded_id
			var gain := _deck_strength(probe) - before
			if gain > best_gain:
				best_gain = gain
				best_index = card_index
		if best_index < 0:
			state.add_gold(30 * (remaining + 1))
			break
		var chosen_id := state.deck[best_index]
		var chosen_upgrade := RewardTable.upgraded_card_id(chosen_id)
		if not state.replace_card(chosen_id, chosen_upgrade):
			break


func _apply_start_frozen(grid: GridManager, count: int, rng: RandomNumberGenerator) -> void:
	if count <= 0:
		return
	var candidates: Array[Vector2i] = []
	for y in grid.height:
		for x in grid.width:
			var cell := Vector2i(x, y)
			if not grid.is_empty(cell) and not grid.is_immovable(cell):
				candidates.append(cell)
	var frozen := 0
	while frozen < count and not candidates.is_empty():
		var pick := rng.randi_range(0, candidates.size() - 1)
		var cell := candidates[pick]
		candidates.remove_at(pick)
		if grid.freeze_cell(cell, 2):
			frozen += 1


func _find_best_swap(grid: GridManager, deck: DeckManager) -> Dictionary:
	var offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	var best: Dictionary = {}
	var best_score := -1
	for y in grid.height:
		for x in grid.width:
			var from := Vector2i(x, y)
			if grid.is_empty(from) or grid.is_immovable(from):
				continue
			for offset in offsets:
				var to := from + offset
				if not grid.is_valid_position(to) or grid.is_empty(to) or grid.is_immovable(to):
					continue
				if grid.get_piece(from) == grid.get_piece(to):
					continue
				grid.swap(from, to)
				if not MatchThreeLogic.has_match_at(grid, from) \
						and not MatchThreeLogic.has_match_at(grid, to):
					grid.swap(from, to)
					continue
				var matches := MatchThreeLogic.find_matches(grid)
				var score := 0
				for match_group in matches:
					var preview := deck.preview_match_group(match_group)
					score += int(preview.get("score", 0))
				if _agent == "random":
					score = _agent_rng.randi_range(0, 1000000000)
				elif _agent == "largest":
					score = 0
					for match_group in matches:
						score += match_group.cells.size()
				grid.swap(from, to)
				if score > best_score:
					best_score = score
					best = {"from": from, "to": to, "score": score}
	return best


func _find_any_swap(grid: GridManager) -> Dictionary:
	var offsets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
	for y in grid.height:
		for x in grid.width:
			var from := Vector2i(x, y)
			if grid.is_empty(from) or grid.is_immovable(from):
				continue
			for offset in offsets:
				var to := from + offset
				if not grid.is_valid_position(to) or grid.is_empty(to) or grid.is_immovable(to):
					continue
				if grid.get_piece(from) == grid.get_piece(to):
					continue
				grid.swap(from, to)
				var has_match := MatchThreeLogic.has_match_at(grid, from) \
					or MatchThreeLogic.has_match_at(grid, to)
				grid.swap(from, to)
				if has_match:
					return {"from": from, "to": to}
	return {}


func _use_lever(
	manager,
	state: RunState,
	grid: GridManager,
	gravity: GravityController,
	logic: MatchThreeLogic,
	deck: DeckManager,
	event_rng: EventRNG,
	cascade_bonus: int = 0,
	color_goal_state: Dictionary = {}
) -> bool:
	var free_rotation := state.free_rotations_remaining > 0
	if not gravity.rotate_gravity(0, free_rotation):
		return false
	if free_rotation:
		state.free_rotations_remaining = maxi(state.free_rotations_remaining - 1, 0)
	else:
		state.drain_gravity_charges(1)
	state.discharge_condenser()
	gravity.clear_bottom_edge(grid)
	gravity.apply_gravity_to_grid(grid)
	logic.refill(grid)
	_resolve_cascades(manager, state, grid, gravity, logic, deck, deck.banned_color, deck.min_group_size, cascade_bonus, color_goal_state)
	return true


func _resolve_cascades(
	manager,
	state: RunState,
	grid: GridManager,
	gravity: GravityController,
	logic: MatchThreeLogic,
	deck: DeckManager,
	banned_color: int,
	min_group: int,
	cascade_bonus: int = 0,
	color_goal_state: Dictionary = {}
) -> void:
	var cascade_depth := 0
	while cascade_depth < 128:
		var matches := MatchThreeLogic.find_matches(grid)
		if matches.is_empty():
			break
		cascade_depth += 1
		_max_depth = maxi(_max_depth, cascade_depth)
		var step_colors: Dictionary = {}
		var frozen_cleared := 0
		var match_specials: Array[Dictionary] = []
		var matched_gold := 0
		var bomb_centers: Array[Vector2i] = []
		for match_group in matches:
			step_colors[match_group.piece_type] = true
			var group_special := {"rainbow": 0, "glass": 0}
			for cell in match_group.cells:
				if grid.is_frozen(cell) and grid.get_piece(cell) == match_group.piece_type:
					frozen_cleared += 1
				if grid.is_rainbow_cell(cell):
					group_special["rainbow"] = int(group_special["rainbow"]) + 1
				if grid.is_glass_cell(cell):
					group_special["glass"] = int(group_special["glass"]) + 1
				if grid.is_gold_cell(cell):
					matched_gold += 1
				if grid.is_bomb_cell(cell):
					bomb_centers.append(cell)
			match_specials.append(group_special)
		if not color_goal_state.is_empty() and not bool(color_goal_state.get("rewarded", false)):
			var goal_color := int(color_goal_state.get("color", -1))
			var goal_target := int(color_goal_state.get("target", 0))
			if goal_color >= 0 and goal_target > 0:
				var goal_gained := 0
				for match_group in matches:
					if match_group.piece_type == goal_color:
						goal_gained += match_group.cells.size()
				var new_progress := mini(
					int(color_goal_state.get("progress", 0)) + goal_gained,
					goal_target
				)
				color_goal_state["progress"] = new_progress
				if new_progress >= goal_target:
					color_goal_state["rewarded"] = true
					manager.add_score(FloorGenerator.color_goal_bonus(
						int(color_goal_state.get("floor_number", 1))
					))
		var cleared_cells := MatchThreeLogic.clear_matches(grid, matches)
		if cleared_cells.is_empty():
			break
		var pending_bombs: Array[Vector2i] = bomb_centers.duplicate()
		var processed_bombs: Dictionary = {}
		var bombs_triggered := 0
		var gold_cells := matched_gold
		while not pending_bombs.is_empty():
			var bomb_center: Vector2i = pending_bombs.pop_back()
			if processed_bombs.has(bomb_center):
				continue
			processed_bombs[bomb_center] = true
			bombs_triggered += 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					var bomb_cell := bomb_center + Vector2i(dx, dy)
					if not grid.is_valid_position(bomb_cell) or grid.is_empty(bomb_cell):
						continue
					if grid.is_bomb_cell(bomb_cell):
						pending_bombs.append(bomb_cell)
					if grid.is_gold_cell(bomb_cell):
						gold_cells += 1
					grid.set_piece(bomb_cell, GridManager.EMPTY)
		if gold_cells > 0:
			state.add_gold(gold_cells * (3 + RelicEffects.gold_cell_bonus(state)))
		if bombs_triggered > 0:
			manager.add_score(bombs_triggered * (40 + RelicEffects.bomb_score_bonus(state)))
		for match_index in matches.size():
			var match_group := matches[match_index]
			var specials: Dictionary = match_specials[match_index] \
				if match_index < match_specials.size() else {}
			deck.resolve_match_group(match_group, cascade_depth, true, specials)
		var combo_bonus := floori(
			float(state.combo_score_bonus(matches.size(), step_colors.size())) * DeckManager.cascade_score_scale(cascade_depth)
		)
		if combo_bonus > 0:
			manager.add_score(combo_bonus)
		if frozen_cleared > 0:
			manager.add_score(frozen_cleared * (20 + state.ice_break_bonus_extra))
		if cascade_depth >= 2 and state.cascade_score_bonus > 0:
			manager.add_score(state.cascade_score_bonus)
		if cascade_depth >= 2:
			var charge_gain := RelicEffects.cascade_charge_bonus(state) + cascade_bonus + state.cascade_charge_perk
			if charge_gain > 0:
				state.add_gravity_charges(charge_gain)
		var moves := GravityController.compact_grid(grid, gravity.get_gravity_vector())
		logic.refill(grid)
		if moves.is_empty() and cleared_cells.is_empty():
			break
	if cascade_depth >= 128:
		_cascade_cap_hits += 1
	if manager.get_run_state() != null:
		state = manager.get_run_state()


func _dilemma_phase(state: RunState, data: FloorData) -> void:
	var dilemma := DilemmaCatalog.generate(state.run_seed, data.floor_number, state)
	var choices_value: Variant = dilemma.get("choices", [])
	if not choices_value is Array:
		return
	var choices: Array = choices_value
	var best_index := -1
	var best_value := -100000.0
	for index in choices.size():
		if not choices[index] is Dictionary:
			continue
		var choice: Dictionary = choices[index]
		if not bool(choice.get("enabled", true)):
			continue
		var value := _dilemma_choice_value(state, choice, data.floor_number)
		if value > best_value:
			best_value = value
			best_index = index
	if best_index >= 0:
		var chosen: Dictionary = choices[best_index]
		var dilemma_title := str(dilemma.get("title", ""))
		_dilemma_counts[dilemma_title] = int(_dilemma_counts.get(dilemma_title, 0)) + 1
		DilemmaCatalog.apply_choice(chosen, state)


func _dilemma_choice_value(state: RunState, choice: Dictionary, floor_number: int) -> float:
	var value := 0.0
	var effects_value: Variant = choice.get("effects", [])
	if not effects_value is Array:
		return 0.0
	var effects: Array = effects_value
	var turn_value := 110.0 + float(floor_number) * 22.0
	for effect_value in effects:
		if not effect_value is Dictionary:
			continue
		var effect: Dictionary = effect_value
		var effect_type := StringName(str(effect.get("type", "")))
		match effect_type:
			DilemmaCatalog.EFFECT_GOLD:
				value += float(effect.get("value", 0))
			DilemmaCatalog.EFFECT_PAY_GOLD:
				value -= float(effect.get("value", 0)) * 1.1
			DilemmaCatalog.EFFECT_TURNS_NEXT:
				value += float(effect.get("value", 1)) * turn_value
			DilemmaCatalog.EFFECT_FREE_LEVER_NEXT:
				value += float(effect.get("value", 1)) * (80.0 + float(floor_number) * 8.0)
			DilemmaCatalog.EFFECT_UPGRADE_NEXT:
				value += float(effect.get("value", 1)) * (95.0 + float(floor_number) * 10.0)
			DilemmaCatalog.EFFECT_CURSE:
				value -= _curse_cost(state, StringName(str(effect.get("id", ""))), floor_number)
			DilemmaCatalog.EFFECT_RELIC:
				value += 170.0 + float(floor_number) * 14.0
			DilemmaCatalog.EFFECT_CARD:
				value += 150.0 + float(floor_number) * 12.0
	return value


func _curse_cost(state: RunState, curse_id: StringName, floor_number: int) -> float:
	if curse_id == &"curse_turn":
		return 120.0 + float(floor_number) * 24.0
	if curse_id == &"":
		return 0.0
	var color := -1
	match curse_id:
		&"bane_red":
			color = GridManager.PieceType.RED
		&"bane_blue":
			color = GridManager.PieceType.BLUE
		&"bane_green":
			color = GridManager.PieceType.GREEN
		&"bane_yellow":
			color = GridManager.PieceType.YELLOW
		&"bane_purple":
			color = GridManager.PieceType.PURPLE
		&"bane_orange":
			color = GridManager.PieceType.ORANGE
	if color < 0 or state == null:
		return 60.0
	var same_color := 0
	for card_id in state.deck:
		var card := CardCatalog.get_card(card_id)
		if card != null and card.color == color:
			same_color += 1
	return (50.0 + float(same_color) * 55.0) * (1.0 + float(floor_number) * 0.05)


func _choose_reward_index(reward_table: RewardTable, state: RunState, data: FloorData) -> int:
	var best_index := -1
	var best_value := -1.0
	for index in data.reward_options.size():
		var offer: RewardOffer = data.reward_options[index]
		var value := _offer_value(state, offer)
		if value > best_value:
			best_value = value
			best_index = index
	if best_index >= 0:
		var chosen := data.reward_options[best_index]
		_pick_counts[str(chosen.id)] = int(_pick_counts.get(str(chosen.id), 0)) + 1
		if chosen.type == RewardOffer.Type.RELIC:
			_relic_counts[str(chosen.id)] = int(_relic_counts.get(str(chosen.id), 0)) + 1
	return best_index


func _offer_value(state: RunState, offer: RewardOffer) -> float:
	if offer == null:
		return 0.0
	match offer.type:
		RewardOffer.Type.CARD:
			var card := CardCatalog.get_card(offer.id)
			if card == null or state.is_deck_full():
				return 0.0
			var before := _deck_strength(state)
			var probe := RunState.from_dict(state.to_dict())
			probe.add_card(card.id)
			var after := _deck_strength(probe)
			var same_color := 0
			for card_id in state.deck:
				var owned := CardCatalog.get_card(card_id)
				if owned != null and owned.color == card.color:
					same_color += 1
			return (after - before) + float(same_color) * 1.5
		RewardOffer.Type.RELIC:
			if state.is_relic_full():
				return 0.0
			var relic_value := 28.0 + float(offer.rarity) * 6.0
			var curse_text := str(offer.payload.get("curse", ""))
			if not curse_text.is_empty():
				relic_value -= _curse_cost(state, StringName(curse_text), state.floor_number) * 0.35
			return relic_value
		RewardOffer.Type.UPGRADE:
			var from_id := StringName(str(offer.payload.get("from", "")))
			var to_id := StringName(str(offer.payload.get("to", "")))
			if from_id == &"" or to_id == &"":
				return 0.0
			var before_upgrade := _deck_strength(state)
			var upgraded := RunState.from_dict(state.to_dict())
			upgraded.replace_card(from_id, to_id)
			var remove_text := str(offer.payload.get("remove_card", ""))
			if not remove_text.is_empty() and upgraded.deck.size() > 1:
				upgraded.remove_card(StringName(remove_text))
			return _deck_strength(upgraded) - before_upgrade + (8.0 if not remove_text.is_empty() else 0.0)
	return 0.0


func _deck_strength(state: RunState) -> float:
	var color_counts: Dictionary = {}
	for card_id in state.deck:
		var owned := CardCatalog.get_card(card_id)
		if owned != null and owned.color >= 0:
			color_counts[owned.color] = int(color_counts.get(owned.color, 0)) + 1
	var total := 0.0
	var weight_sum := 0.0
	for piece_type in GridManager.PIECE_TYPES:
		var weight := 1.0 + float(int(color_counts.get(piece_type, 0))) * 2.0
		var deck := DeckManager.new(null, null, state, EventRNG.new(0, 1), Callable(), null)
		var base_group := MatchThreeLogic.MatchGroup.new()
		base_group.piece_type = piece_type
		base_group.cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
		base_group.tier = MatchThreeLogic.Tier.BASE
		var enhanced_group := MatchThreeLogic.MatchGroup.new()
		enhanced_group.piece_type = piece_type
		enhanced_group.cells = [
			Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0),
		]
		enhanced_group.tier = MatchThreeLogic.Tier.ENHANCED
		var base_score := float(int(deck.preview_match_group(base_group).get("score", 0)))
		var enhanced_score := float(int(deck.preview_match_group(enhanced_group).get("score", 0)))
		total += (base_score + enhanced_score) * 0.5 * weight
		weight_sum += weight
	return total / maxf(weight_sum, 1.0)


func _shop_phase(manager, reward_table: RewardTable, state: RunState, data: FloorData) -> void:
	var shop_rng := RandomNumberGenerator.new()
	shop_rng.seed = hash([state.run_seed, data.floor_number, "shop", 0])
	var offers := reward_table.generate_shop_options(shop_rng, data.floor_number, state)
	var bought_any := true
	while bought_any and not offers.is_empty():
		bought_any = false
		var best_index := -1
		var best_value := 0.0
		for index in offers.size():
			var offer := offers[index]
			if offer.type == RewardOffer.Type.CARD and state.is_deck_full():
				continue
			if offer.type == RewardOffer.Type.RELIC and state.is_relic_full():
				continue
			var price := maxi(floori(float(RewardTable.offer_price(offer, data.floor_number, state)) * RelicEffects.shop_discount_multiplier(state)), 1)
			if state.gold < price:
				continue
			var value := _offer_value(state, offer) / float(price)
			if value > best_value:
				best_value = value
				best_index = index
		if best_index < 0 or best_value < 0.35:
			break
		var chosen_offer := offers[best_index]
		var cost := maxi(floori(float(RewardTable.offer_price(chosen_offer, data.floor_number, state)) * RelicEffects.shop_discount_multiplier(state)), 1)
		if state.spend_gold(cost) and manager.apply_reward(chosen_offer):
			offers.remove_at(best_index)
			_pick_counts[str(chosen_offer.id)] = int(_pick_counts.get(str(chosen_offer.id), 0)) + 1
			_shop_purchase_sum += 1
			bought_any = true
		else:
			state.add_gold(cost)
			break


func _strings_to_ids(raw: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if raw is String:
		var text := str(raw).strip_edges()
		if not text.is_empty():
			result.append(StringName(text))
	elif raw is PackedStringArray:
		var packed_items: PackedStringArray = raw
		for value in packed_items:
			var text := str(value).strip_edges()
			if not text.is_empty():
				result.append(StringName(text))
	elif raw is Array:
		var items: Array = raw
		for value in items:
			var text := str(value).strip_edges()
			if not text.is_empty():
				result.append(StringName(text))
	return result


func _pick_route(options: Array[RouteOption]) -> RouteOption:
	var normal_choice: RouteOption = null
	var elite_choice: RouteOption = null
	var skip_choice: RouteOption = null
	var policy := _policy
	var early_only := false
	if policy.ends_with("_early"):
		early_only = true
		policy = policy.substr(0, policy.length() - 6)
	for option in options:
		if option.kind == RouteOption.Kind.BOSS:
			return option
		if option.kind == RouteOption.Kind.NORMAL and normal_choice == null:
			normal_choice = option
		if option.kind == RouteOption.Kind.ELITE and elite_choice == null:
			elite_choice = option
		if option.kind == RouteOption.Kind.SKIP:
			var matches_policy := false
			if policy == "skip" or policy == "skip_always":
				matches_policy = true
			elif policy.begins_with("skip_"):
				var wanted_tag := StringName("tag_" + policy.substr(5))
				matches_policy = option.tag_id == wanted_tag
			if matches_policy and early_only and option.target_floor > 5:
				matches_policy = false
			if matches_policy:
				skip_choice = option
	if policy == "elite" and elite_choice != null:
		return elite_choice
	if skip_choice != null:
		return skip_choice
	if normal_choice != null:
		return normal_choice
	if elite_choice != null:
		return elite_choice
	return options[0]
