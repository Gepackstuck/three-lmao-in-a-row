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


func start_run(seed: int = -1, loadout: Dictionary = {}) -> RunState:
	var chosen_seed := seed
	if chosen_seed < 0:
		var seed_rng := RandomNumberGenerator.new()
		seed_rng.randomize()
		chosen_seed = seed_rng.randi()
	_run_state = RunState.new()
	ascension_level = clampi(int(loadout.get("ascension", 0)), 0, 5)
	_run_state.run_seed = chosen_seed
	_run_state.is_daily = bool(loadout.get("is_daily", false))
	_run_state.daily_date = str(loadout.get("daily_date", ""))
	_run_state.ascension_level = ascension_level
	_run_state.floor_number = 1
	_run_state.floors_cleared = 0
	var max_hp_value := maxi(int(loadout.get("max_hp", RunState.DEFAULT_MAX_HP)), 1)
	_run_state.max_hp = max_hp_value
	_run_state.hp = max_hp_value
	_run_state.gold = maxi(int(loadout.get("gold", 0)), 0)
	var max_charges := maxi(int(loadout.get("gravity_charges", RunState.DEFAULT_GRAVITY_CHARGES)), 0)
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
	if _run_state == null or _phase == RunPhase.RUN_OVER:
		push_error("Cannot advance floor without an active run.")
		return null
	if _phase == RunPhase.REWARD_PICK:
		if not _reward_chosen:
			push_error("Choose a reward before advancing to the next floor.")
			return null
		_run_state.floor_number += 1
	elif _phase != RunPhase.IDLE:
		push_error("advance_floor() is not allowed in phase %s." % _phase_name(_phase))
		return null
	var data := _get_floor_generator().generate(
		_run_state.run_seed,
		_run_state.floor_number,
		_run_state
	)
	if ascension_level > 0:
		data.target_score = int(round(
			float(data.target_score) * (1.0 + 0.08 * float(ascension_level)) / 10.0
		)) * 10
		if ascension_level >= 3:
			data.turn_limit = maxi(data.turn_limit - 1, 3)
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
	if cleared_floor >= max_floors:
		end_run(true)
		return true
	_reward_chosen = false
	_phase = RunPhase.REWARD_PICK
	return true


func choose_reward(option_index: int) -> RewardOffer:
	if _phase != RunPhase.REWARD_PICK or _reward_chosen or _current_floor == null:
		return null
	if option_index < 0 or option_index >= _current_floor.reward_options.size():
		return null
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
			return _run_state.add_card(offer.id)
		RewardOffer.Type.RELIC:
			if not _run_state.add_relic(offer.id):
				return false
			return RelicEffects.apply_acquire(offer.id, _run_state)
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
	return {
		"run_state": _run_state.to_dict(),
		"phase": int(_phase),
		"floor_score": floor_score,
		"turns_used": turns_used,
		"turn_limit": turn_limit_value,
		"target_score": target_score,
		"reward_chosen": _reward_chosen,
	}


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
			return _run_state.replace_card(from_id, to_id)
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
