extends Node

enum RunPhase { IDLE, FLOOR_ACTIVE, FLOOR_CLEARED, REWARD_PICK, SHOP, EVENT, RUN_OVER }

signal run_started(run_state: RunState)
signal floor_started(floor_data: FloorData)
signal floor_cleared(floor_number: int)
signal run_ended(result: RunResult)
signal hp_changed(current: int, maximum: int)
signal score_changed(score: int, target_score: int)
signal turns_changed(turns_used: int, turn_limit: int)
signal shards_granted(shard_ids: Array[StringName])

const DEFAULT_MAX_FLOORS := 12
const SHARD_POOL_PATHS: Array[String] = RuleShardManager.DEFAULT_SHARD_PATHS

var max_floors: int = DEFAULT_MAX_FLOORS
var ascension_level: int = 0

var _phase: RunPhase = RunPhase.IDLE
var _run_state: RunState
var _floor_generator: FloorGenerator
var _current_floor: FloorData
var _last_result: RunResult
var _reward_chosen := false
var floor_score: int = 0
var turns_used: int = 0
var turn_limit_value: int = 0
var target_score: int = 0


func get_phase() -> RunPhase:
	return _phase


func get_run_state() -> RunState:
	return _run_state


func get_current_floor() -> FloorData:
	return _current_floor


func get_last_result() -> RunResult:
	return _last_result


func get_floor_score() -> int:
	return floor_score


func get_target_score() -> int:
	return target_score


func get_turns_used() -> int:
	return turns_used


func get_turn_limit() -> int:
	return turn_limit_value


func get_timeout_damage() -> int:
	if _run_state == null:
		return 0
	return 4 + maxi(_run_state.floor_number, 1)


func is_reward_chosen() -> bool:
	return _reward_chosen


func restore_saved_run(data: Dictionary) -> bool:
	if data.is_empty():
		return false
	var state_value: Variant = data.get("run_state", {})
	if not state_value is Dictionary:
		return false
	var state_data: Dictionary = state_value
	_run_state = RunState.from_dict(state_data)
	_phase = _phase_from_int(int(data.get("phase", int(RunPhase.FLOOR_ACTIVE))))
	floor_score = maxi(int(data.get("floor_score", 0)), 0)
	turns_used = maxi(int(data.get("turns_used", 0)), 0)
	turn_limit_value = maxi(int(data.get("turn_limit", 0)), 0)
	target_score = maxi(int(data.get("target_score", 0)), 0)
	_reward_chosen = bool(data.get("reward_chosen", false))
	var floor_value: Variant = data.get("floor", {})
	if floor_value is Dictionary:
		var floor_data: Dictionary = floor_value
		_current_floor = FloorData.from_dict(floor_data)
	else:
		_current_floor = null
	_last_result = null
	ascension_level = _run_state.ascension_level
	hp_changed.emit(_run_state.hp, _run_state.max_hp)
	score_changed.emit(floor_score, target_score)
	turns_changed.emit(turns_used, turn_limit_value)
	return _current_floor != null


func start_run(seed: int = -1, loadout: Dictionary = {}) -> RunState:
	var chosen_seed := seed
	if chosen_seed < 0:
		var seed_rng := RandomNumberGenerator.new()
		seed_rng.randomize()
		chosen_seed = seed_rng.randi()
	_run_state = RunState.new()
	ascension_level = clampi(int(loadout.get("ascension", 0)), 0, RunSetupCatalog.max_stake_level())
	_run_state.run_seed = chosen_seed
	var deck_text := str(loadout.get("deck_id", "base"))
	_run_state.deck_id = StringName(deck_text) if not deck_text.is_empty() else &"base"
	var deck_entry := RunSetupCatalog.deck_by_id(_run_state.deck_id)
	var deck_bonuses: Dictionary = deck_entry.get("bonuses", {})
	var stake_effects := RunSetupCatalog.stake_effects_for(_run_state.deck_id, ascension_level)
	_run_state.bonus_turns_per_floor = maxi(int(deck_bonuses.get("turns", 0)), 0)
	_run_state.ice_break_bonus_extra = maxi(int(deck_bonuses.get("ice_break_bonus", 0)), 0)
	_run_state.cascade_score_bonus = maxi(int(deck_bonuses.get("cascade_score", 0)), 0)
	_run_state.cascade_charge_perk = maxi(int(deck_bonuses.get("cascade_charge", 0)), 0)
	_run_state.free_shop_rerolls_per_shop = maxi(int(deck_bonuses.get("free_rerolls", 0)), 0)
	_run_state.combo_bonus_multiplier = maxi(int(deck_bonuses.get("combo_multiplier", 1)), 1)
	_run_state.turn_limit_modifier = clampi(int(deck_bonuses.get("turn_modifier", 0)), -2, 2)
	_run_state.free_lever_interval = maxi(int(deck_bonuses.get("free_lever_interval", 0)), 0)
	_run_state.target_bonus_percent = maxi(int(deck_bonuses.get("target_percent", 0)), 0)
	var extra_gold := maxi(int(loadout.get("bonus_gold", 0)), 0)
	var extra_charges := 0
	var extra_random_cards := maxi(int(loadout.get("starting_random_cards", 0)), 0)
	_run_state.flat_turns_per_floor = maxi(int(loadout.get("flat_turns_per_floor", 0)), 0)
	_run_state.shop_discount_percent = clampi(int(loadout.get("shop_discount_percent", 0)), 0, 50)
	_run_state.target_bonus_percent = clampi(
		_run_state.target_bonus_percent + maxi(int(loadout.get("bonus_target_percent", 0)), 0),
		0,
		100
	)
	_run_state.turn_limit_modifier = clampi(
		_run_state.turn_limit_modifier + int(loadout.get("bonus_turn_modifier", 0)),
		-2,
		2
	)
	if loadout.has("bonus_combo_multiplier"):
		_run_state.combo_bonus_multiplier = maxi(
			_run_state.combo_bonus_multiplier,
			int(loadout.get("bonus_combo_multiplier", 1))
		)
	if loadout.has("bonus_free_lever_interval") and _run_state.free_lever_interval <= 0:
		_run_state.free_lever_interval = maxi(int(loadout.get("bonus_free_lever_interval", 0)), 0)
	_run_state.is_daily = bool(loadout.get("is_daily", false))
	_run_state.daily_date = str(loadout.get("daily_date", ""))
	_run_state.is_weekly = bool(loadout.get("is_weekly", false))
	_run_state.weekly_key = str(loadout.get("weekly_key", ""))
	_run_state.weekly_title = str(loadout.get("weekly_title", ""))
	_run_state.weekly_rule_text = str(loadout.get("weekly_rule_text", ""))
	_run_state.is_puzzle = bool(loadout.get("is_puzzle", false))
	var puzzle_id_text := str(loadout.get("puzzle_id", ""))
	_run_state.puzzle_id = StringName(puzzle_id_text) if not puzzle_id_text.is_empty() else &""
	var daily_modifier_value: Variant = loadout.get("daily_modifier", {})
	if daily_modifier_value is Dictionary:
		var daily_modifier: Dictionary = daily_modifier_value
		if not daily_modifier.is_empty():
			var modifier_id_text := str(daily_modifier.get("id", ""))
			_run_state.daily_modifier_id = StringName(modifier_id_text) \
				if not modifier_id_text.is_empty() else &""
			_run_state.daily_modifier_title = str(daily_modifier.get("title", ""))
			_run_state.daily_modifier_description = str(daily_modifier.get("description", ""))
			var modifier_value := int(daily_modifier.get("value", 1))
			match StringName(str(daily_modifier.get("effect", ""))):
				&"start_gold":
					extra_gold += modifier_value
				&"gravity_charges":
					extra_charges += modifier_value
				&"flat_turns":
					_run_state.flat_turns_per_floor += modifier_value
				&"free_rerolls":
					_run_state.free_shop_rerolls_per_shop += modifier_value
				&"random_card":
					extra_random_cards += modifier_value
				_:
					pass
	_run_state.endless = bool(loadout.get("endless", false))
	_run_state.ascension_level = ascension_level
	_run_state.floor_number = 1
	_run_state.floors_cleared = 0
	var max_hp_value := maxi(int(loadout.get("max_hp", RunState.DEFAULT_MAX_HP)), 1)
	_run_state.max_hp = max_hp_value
	_run_state.hp = max_hp_value
	_run_state.gold = maxi(
		int(loadout.get("gold", 0))
		+ int(deck_bonuses.get("gold", 0))
		+ extra_gold
		- int(stake_effects.get("gold_penalty", 0)),
		0
	)
	var max_charges := maxi(
		int(loadout.get("gravity_charges", RunState.DEFAULT_GRAVITY_CHARGES))
		+ int(deck_bonuses.get("gravity_charges", 0))
		+ extra_charges
		- int(stake_effects.get("charge_penalty", 0)),
		0
	)
	_run_state.max_gravity_charges = max_charges
	_run_state.gravity_charges = max_charges
	_run_state.unlocked_cards = _ids_from_variant(loadout.get("unlocked_cards", []))
	var loadout_deck := _ids_from_variant(loadout.get("deck", []))
	if loadout_deck.is_empty():
		_run_state.add_card(&"red_orb")
		_run_state.add_card(&"blue_ice")
		_run_state.add_card(&"green_growth")
	else:
		for card_id in loadout_deck:
			_run_state.add_card(card_id)
	var starting_random_cards := maxi(
		int(deck_bonuses.get("starting_random_cards", 0)),
		0
	) + extra_random_cards
	if starting_random_cards > 0:
		var extra_rng := RandomNumberGenerator.new()
		extra_rng.seed = hash([chosen_seed, "starting_random_cards"])
		var pool: Array[StringName] = CardCatalog.get_card_ids()
		for extra_index in starting_random_cards:
			if pool.is_empty():
				break
			var pick := extra_rng.randi_range(0, pool.size() - 1)
			_run_state.add_card(pool[pick])
			pool.remove_at(pick)
	for relic_id in _ids_from_variant(loadout.get("relics", [])):
		if _run_state.add_relic(relic_id):
			RelicEffects.apply_acquire(relic_id, _run_state)
	_current_floor = null
	_last_result = null
	_reward_chosen = false
	floor_score = 0
	turns_used = 0
	turn_limit_value = 0
	target_score = 0
	_phase = RunPhase.IDLE
	run_started.emit(_run_state)
	hp_changed.emit(_run_state.hp, _run_state.max_hp)
	advance_floor()
	return _run_state


func advance_floor() -> FloorData:
	return _advance_floor_internal(1, -1)


func _floor_cap() -> int:
	if _run_state != null and _run_state.endless:
		return 999
	return max_floors


func get_route_options() -> Array[RouteOption]:
	if _run_state == null or _current_floor == null:
		return []
	var next_floor := _run_state.floor_number + 1
	var cap := _floor_cap()
	if next_floor > cap:
		return []
	var target_multiplier := 1.0
	if _run_state.ascension_level > 0:
		var stake_effects := RunSetupCatalog.stake_effects_for(
			_run_state.deck_id,
			_run_state.ascension_level
		)
		target_multiplier = float(stake_effects.get("target_multiplier", 1.0))
	return RouteOption.generate_options(_run_state.run_seed, next_floor, cap, target_multiplier, _run_state)


func advance_through_route(option: RouteOption) -> FloorData:
	if option == null:
		return advance_floor()
	if _run_state == null or _phase != RunPhase.REWARD_PICK:
		push_error("Route can only be chosen after a cleared floor.")
		return null
	if option.kind == RouteOption.Kind.SKIP and option.target_floor > _floor_cap():
		push_error("Cannot skip past the final floor.")
		return null
	var step := 1
	if option.kind == RouteOption.Kind.SKIP:
		_apply_skip_tag(option)
		step = 2
	var forced_type := -1
	match option.kind:
		RouteOption.Kind.NORMAL:
			forced_type = int(FloorData.FloorType.NORMAL)
		RouteOption.Kind.ELITE:
			forced_type = int(FloorData.FloorType.ELITE)
		RouteOption.Kind.BOSS:
			forced_type = int(FloorData.FloorType.BOSS)
	return _advance_floor_internal(step, forced_type)


func _apply_skip_tag(option: RouteOption) -> void:
	if _run_state == null or option == null:
		return
	if _run_state.pending_floor_curse_id == &"" and option.tag_id != RouteOption.TAG_TURN:
		_run_state.pending_floor_curse_id = &"curse_turn"
	match option.tag_id:
		RouteOption.TAG_GOLD:
			_run_state.add_gold(option.value)
		RouteOption.TAG_TURN:
			_run_state.pending_route_turns += maxi(option.value, 1)
		RouteOption.TAG_UPGRADE:
			var has_upgradeable := false
			for card_id in _run_state.deck:
				if RewardTable.upgraded_card_id(card_id) != &"":
					has_upgradeable = true
					break
			if has_upgradeable:
				_run_state.pending_route_upgrades += maxi(option.value, 1)
			else:
				_run_state.add_gold(30 + 5 * maxi(option.skipped_floor, 1))
		RouteOption.TAG_CASCADE:
			_run_state.pending_route_free_levers += maxi(option.value, 1)


func _advance_floor_internal(step: int, forced_floor_type: int) -> FloorData:
	if _run_state == null or _phase == RunPhase.RUN_OVER:
		push_error("Cannot advance floor without an active run.")
		return null
	if _phase == RunPhase.REWARD_PICK:
		if not _reward_chosen:
			push_error("Choose a reward before advancing to the next floor.")
			return null
		_run_state.floor_number += step
	elif _phase != RunPhase.IDLE:
		push_error("advance_floor() is not allowed in phase %s." % _phase_name(_phase))
		return null
	var data := _get_floor_generator().generate(
		_run_state.run_seed,
		_run_state.floor_number,
		_run_state,
		forced_floor_type
	)
	if _run_state.pending_floor_curse_id != &"":
		var curse_modifier := FloorGenerator.modifier_by_id(_run_state.pending_floor_curse_id)
		if curse_modifier != null:
			var already_present := false
			for existing in data.modifiers:
				if existing.id == curse_modifier.id:
					already_present = true
					break
			if not already_present:
				data.modifiers.append(curse_modifier)
		_run_state.pending_floor_curse_id = &""
	for modifier in data.modifiers:
		if modifier.effect_type == FloorModifier.EffectType.TURN_MODIFIER:
			data.turn_limit = maxi(data.turn_limit + modifier.effect_value, 2)
	var stake_effects := RunSetupCatalog.stake_effects_for(_run_state.deck_id, ascension_level)
	var target_multiplier := 1.0
	if ascension_level > 0:
		target_multiplier *= float(stake_effects.get("target_multiplier", 1.0))
		data.turn_limit = maxi(
			data.turn_limit - int(stake_effects.get("turn_penalty", 0)),
			3
		)
	if _run_state.target_bonus_percent > 0:
		target_multiplier *= 1.0 + float(_run_state.target_bonus_percent) / 100.0
	if not is_equal_approx(target_multiplier, 1.0):
		data.target_score = int(round(
			float(data.target_score) * target_multiplier / 10.0
		)) * 10
	if _run_state.turn_limit_modifier != 0:
		data.turn_limit = maxi(data.turn_limit + _run_state.turn_limit_modifier, 2)
	if _run_state.bonus_turns_per_floor > 0 and (_run_state.floor_number - 1) % 4 == 0:
		data.turn_limit = maxi(data.turn_limit + _run_state.bonus_turns_per_floor, 2)
	if _run_state.flat_turns_per_floor > 0:
		data.turn_limit = maxi(data.turn_limit + _run_state.flat_turns_per_floor, 2)
	if _run_state.free_lever_interval > 0 \
			and _run_state.floor_number % _run_state.free_lever_interval == 0:
		_run_state.pending_route_free_levers += 1
	_get_floor_generator().ensure_solvable_floor(data, _run_state)
	_current_floor = data
	_reward_chosen = false
	floor_score = 0
	turns_used = 0
	target_score = data.target_score
	turn_limit_value = data.turn_limit
	_phase = _phase_for_floor_type(data.floor_type)
	score_changed.emit(floor_score, target_score)
	turns_changed.emit(turns_used, turn_limit_value)
	_grant_floor_shards(data)
	floor_started.emit(data)
	return data


func add_score(points: int) -> void:
	if _run_state == null or points == 0 or not _is_floor_phase():
		return
	floor_score = maxi(floor_score + points, 0)
	if _run_state != null:
		_run_state.run_score = maxi(_run_state.run_score + points, 0)
	score_changed.emit(floor_score, target_score)


func finish_turn() -> void:
	if _run_state == null or not _is_floor_phase():
		return
	turns_used += 1
	turns_changed.emit(turns_used, turn_limit_value)
	if floor_score >= target_score:
		complete_floor()
		return
	if turns_used > turn_limit_value:
		apply_timeout_damage()


func grant_extra_turns(amount: int) -> void:
	if _run_state == null or amount <= 0 or not _is_floor_phase():
		return
	turn_limit_value += amount
	turns_changed.emit(turns_used, turn_limit_value)


func apply_timeout_damage() -> int:
	if _run_state == null or _phase == RunPhase.IDLE or _phase == RunPhase.RUN_OVER:
		return 0
	var damage := get_timeout_damage()
	apply_damage(damage)
	return damage


func complete_floor() -> bool:
	if _run_state == null or _current_floor == null or not _is_floor_phase():
		push_error("No active floor to complete.")
		return false
	var cleared_floor := _run_state.floor_number
	_run_state.floors_cleared += 1
	_phase = RunPhase.FLOOR_CLEARED
	floor_cleared.emit(cleared_floor)
	if _run_state.is_puzzle:
		end_run(true)
		return true
	if cleared_floor >= max_floors and not _run_state.endless:
		end_run(true)
		return true
	_reward_chosen = false
	_phase = RunPhase.REWARD_PICK
	return true


func mark_reward_skipped() -> bool:
	if _phase != RunPhase.REWARD_PICK or _reward_chosen:
		return false
	_reward_chosen = true
	return true


func choose_reward(option_index: int) -> RewardOffer:
	if _phase != RunPhase.REWARD_PICK or _reward_chosen or _current_floor == null:
		return null
	if option_index < 0 or option_index >= _current_floor.reward_options.size():
		return null
	refresh_reward_availability()
	var offer := _current_floor.reward_options[option_index]
	if not apply_reward(offer):
		return null
	_reward_chosen = true
	return offer


func apply_reward(offer: RewardOffer) -> bool:
	if _run_state == null or offer == null:
		return false
	match offer.type:
		RewardOffer.Type.GOLD:
			_run_state.add_gold(RelicEffects.boosted_gold(_run_state, offer.value))
			return true
		RewardOffer.Type.CARD:
			if not _run_state.add_card(offer.id):
				return false
			_run_state.record_card_pick(offer.id)
			return true
		RewardOffer.Type.RELIC:
			if not _run_state.add_relic(offer.id):
				return false
			if not RelicEffects.apply_acquire(offer.id, _run_state):
				return false
			_run_state.record_relic_pick(offer.id)
			var curse_text := str(offer.payload.get("curse", ""))
			if not curse_text.is_empty():
				_run_state.pending_floor_curse_id = StringName(curse_text)
			return true
		RewardOffer.Type.UPGRADE:
			return _apply_upgrade_reward(offer)
		RewardOffer.Type.SHARD:
			var shard_id := StringName(str(offer.payload.get("shard_id", offer.id)))
			if shard_id == &"" or not _run_state.add_shard(shard_id):
				return false
			var granted: Array[StringName] = [shard_id]
			shards_granted.emit(granted)
			return true
	return false


func apply_damage(amount: int) -> void:
	if _run_state == null or _phase == RunPhase.IDLE or _phase == RunPhase.RUN_OVER:
		return
	if amount <= 0:
		return
	_run_state.take_damage(amount)
	if _run_state.is_dead() and RelicEffects.try_cheat_death(_run_state):
		_run_state.hp = 1
	hp_changed.emit(_run_state.hp, _run_state.max_hp)
	if _run_state.is_dead():
		end_run(false)


func start_puzzle(puzzle_id: StringName) -> RunState:
	var puzzle := PuzzleCatalog.puzzle_by_id(puzzle_id)
	if puzzle.is_empty():
		return null
	var state := RunState.new()
	state.run_seed = absi(hash([String(puzzle_id), "puzzle"]))
	state.deck_id = StringName(str(puzzle.get("id", "puzzle")))
	state.is_puzzle = true
	state.puzzle_id = puzzle_id
	state.floor_number = 1
	state.max_hp = 30
	state.hp = 30
	var deck_value: Variant = puzzle.get("deck", [])
	if deck_value is Array:
		var raw_deck: Array = deck_value
		for card_value in raw_deck:
			state.add_card(StringName(str(card_value)))
	for card_id in CardCatalog.get_card_ids():
		if not state.unlocked_cards.has(card_id):
			state.unlocked_cards.append(card_id)
	_run_state = state
	ascension_level = 0
	_last_result = null
	_reward_chosen = false
	floor_score = 0
	turns_used = 0
	var data := PuzzleCatalog.build_floor(puzzle)
	_current_floor = data
	target_score = data.target_score
	turn_limit_value = data.turn_limit
	_phase = RunPhase.FLOOR_ACTIVE
	run_started.emit(_run_state)
	hp_changed.emit(_run_state.hp, _run_state.max_hp)
	score_changed.emit(floor_score, target_score)
	turns_changed.emit(turns_used, turn_limit_value)
	floor_started.emit(data)
	return _run_state


func can_continue_endless() -> bool:
	return _run_state == null and _last_result != null \
		and _last_result.victory and not _last_result.is_puzzle


func continue_endless_after_victory() -> FloorData:
	if not can_continue_endless():
		return null
	var result := _last_result
	var state := RunState.from_dict(result.final_state)
	state.endless = true
	state.is_puzzle = false
	state.floor_number = max_floors + 1
	state.floors_cleared = result.floors_cleared
	_run_state = state
	ascension_level = state.ascension_level
	_last_result = null
	_reward_chosen = false
	floor_score = 0
	turns_used = 0
	turn_limit_value = 0
	target_score = 0
	_phase = RunPhase.IDLE
	run_started.emit(_run_state)
	hp_changed.emit(_run_state.hp, _run_state.max_hp)
	return _advance_floor_internal(1, -1)


func end_run(victory: bool) -> RunResult:
	if _run_state == null:
		return _last_result
	if _phase == RunPhase.RUN_OVER:
		return _last_result
	var result := RunResult.new(_run_state, victory)
	_last_result = result
	_run_state = null
	_current_floor = null
	_phase = RunPhase.RUN_OVER
	_reward_chosen = false
	run_ended.emit(result)
	return result


func capture_snapshot() -> Dictionary:
	if _run_state == null:
		return {}
	var snapshot := {
		"run_state": _run_state.to_dict(),
		"phase": int(_phase),
		"floor_score": floor_score,
		"turns_used": turns_used,
		"turn_limit": turn_limit_value,
		"target_score": target_score,
		"reward_chosen": _reward_chosen,
	}
	if _current_floor != null:
		snapshot["floor"] = _current_floor.to_dict()
	return snapshot


func restore_snapshot(snapshot: Dictionary) -> bool:
	if snapshot.is_empty() or _run_state == null:
		return false
	var state_value: Variant = snapshot.get("run_state", {})
	if not state_value is Dictionary:
		return false
	var state_data: Dictionary = state_value
	_run_state.restore_from_dict(state_data)
	_phase = _phase_from_int(int(snapshot.get("phase", int(_phase))))
	floor_score = int(snapshot.get("floor_score", 0))
	turns_used = int(snapshot.get("turns_used", 0))
	turn_limit_value = int(snapshot.get("turn_limit", 0))
	target_score = int(snapshot.get("target_score", 0))
	_reward_chosen = bool(snapshot.get("reward_chosen", false))
	hp_changed.emit(_run_state.hp, _run_state.max_hp)
	score_changed.emit(floor_score, target_score)
	turns_changed.emit(turns_used, turn_limit_value)
	return true


func _grant_floor_shards(data: FloorData) -> void:
	if _run_state == null:
		return
	var event_rng := EventRNG.new(_run_state.run_seed, data.floor_number)
	var count := 1
	if data.floor_number > 1:
		count = event_rng.randi_range(1, 2)
	var pool := _load_shard_pool()
	if pool.is_empty():
		return
	var granted: Array[StringName] = []
	for grant_index in count:
		var pick := event_rng.pick_index(pool.size())
		var shard_id: StringName = pool[pick]
		if _run_state.add_shard(shard_id):
			granted.append(shard_id)
	if not granted.is_empty():
		shards_granted.emit(granted)


func _load_shard_pool() -> Array[StringName]:
	var pool: Array[StringName] = []
	for path in SHARD_POOL_PATHS:
		var resource: Resource = load(path)
		if resource is RuleShardResource:
			var shard: RuleShardResource = resource
			pool.append(shard.id)
	return pool


func _apply_upgrade_reward(offer: RewardOffer) -> bool:
	match offer.id:
		RewardOffer.UPGRADE_HEAL_ID:
			_run_state.heal(offer.value)
			hp_changed.emit(_run_state.hp, _run_state.max_hp)
			return true
		RewardOffer.UPGRADE_MAX_HP_ID:
			_run_state.increase_max_hp(offer.value)
			hp_changed.emit(_run_state.hp, _run_state.max_hp)
			return true
		RewardOffer.UPGRADE_GRAVITY_CHARGE_ID:
			_run_state.increase_max_gravity_charges(offer.value)
			return true
		RewardOffer.UPGRADE_CARD_ID:
			var from_id := StringName(str(offer.payload.get("from", "")))
			var to_id := StringName(str(offer.payload.get("to", "")))
			if not _run_state.replace_card(from_id, to_id):
				return false
			var remove_text := str(offer.payload.get("remove_card", ""))
			if not remove_text.is_empty() and _run_state.deck.size() > 1:
				_run_state.remove_card(StringName(remove_text))
			return true
	return false


func _is_floor_phase() -> bool:
	return _phase == RunPhase.FLOOR_ACTIVE or _phase == RunPhase.SHOP or _phase == RunPhase.EVENT


func _phase_for_floor_type(floor_type: FloorData.FloorType) -> RunPhase:
	match floor_type:
		FloorData.FloorType.SHOP:
			return RunPhase.SHOP
		FloorData.FloorType.EVENT:
			return RunPhase.EVENT
	return RunPhase.FLOOR_ACTIVE


func _phase_from_int(value: int) -> RunPhase:
	match value:
		1:
			return RunPhase.FLOOR_ACTIVE
		2:
			return RunPhase.FLOOR_CLEARED
		3:
			return RunPhase.REWARD_PICK
		4:
			return RunPhase.SHOP
		5:
			return RunPhase.EVENT
		6:
			return RunPhase.RUN_OVER
	return RunPhase.IDLE


func _phase_name(phase: RunPhase) -> String:
	return RunPhase.keys()[phase]


func _ids_from_variant(raw: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if raw is Array:
		var items: Array = raw
		for value in items:
			var text := str(value)
			if not text.is_empty():
				result.append(StringName(text))
	return result


func _get_floor_generator() -> FloorGenerator:
	if _floor_generator == null:
		_floor_generator = FloorGenerator.new()
	return _floor_generator


func refresh_reward_availability() -> void:
	if _current_floor == null or _run_state == null:
		return
	for index in _current_floor.reward_options.size():
		var offer := _current_floor.reward_options[index]
		var unavailable := offer.type == RewardOffer.Type.CARD and _run_state.is_deck_full()
		unavailable = unavailable or (offer.type == RewardOffer.Type.RELIC \
			and (_run_state.relic_ids.has(offer.id) or _run_state.is_relic_full()))
		if unavailable:
			var compensation := RewardOffer.new()
			compensation.type = RewardOffer.Type.GOLD
			compensation.id = RewardOffer.GOLD_ID
			compensation.value = 12 + _current_floor.floor_number
			compensation.display_name = "Золотой резерв"
			compensation.description = "+%d золота; Колода заполнена — награда остаётся полезной" % compensation.value
			_current_floor.reward_options[index] = compensation
