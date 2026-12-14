extends Node

enum RunPhase { IDLE, FLOOR_ACTIVE, FLOOR_CLEARED, REWARD_PICK, SHOP, EVENT, RUN_OVER }

signal run_started(run_state: RunState)
signal floor_started(floor_data: FloorData)
signal floor_cleared(floor_number: int)
signal run_ended(result: RunResult)
signal hp_changed(current: int, maximum: int)

const DEFAULT_MAX_FLOORS := 10

var max_floors: int = DEFAULT_MAX_FLOORS

var _phase: RunPhase = RunPhase.IDLE
var _run_state: RunState
var _floor_generator: FloorGenerator
var _current_floor: FloorData
var _last_result: RunResult
var _reward_chosen := false


func get_phase() -> RunPhase:
	return _phase


func get_run_state() -> RunState:
	return _run_state


func get_current_floor() -> FloorData:
	return _current_floor


func get_last_result() -> RunResult:
	return _last_result


func start_run(seed: int = -1) -> RunState:
	var chosen_seed := seed
	if chosen_seed < 0:
		var seed_rng := RandomNumberGenerator.new()
		seed_rng.randomize()
		chosen_seed = seed_rng.randi()
	_run_state = RunState.new()
	_run_state.run_seed = chosen_seed
	_run_state.floor_number = 1
	_run_state.floors_cleared = 0
	_run_state.max_hp = RunState.DEFAULT_MAX_HP
	_run_state.hp = _run_state.max_hp
	_run_state.gold = 0
	_run_state.max_gravity_charges = RunState.DEFAULT_GRAVITY_CHARGES
	_run_state.gravity_charges = _run_state.max_gravity_charges
	_run_state.add_card(&"red_orb")
	_run_state.add_card(&"blue_ice")
	_run_state.add_card(&"green_growth")
	_current_floor = null
	_last_result = null
	_reward_chosen = false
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
	_current_floor = data
	_reward_chosen = false
	_phase = _phase_for_floor_type(data.floor_type)
	floor_started.emit(data)
	return data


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
			_run_state.add_gold(offer.value)
			return true
		RewardOffer.Type.CARD:
			return _run_state.add_card(offer.id)
		RewardOffer.Type.RELIC:
			return _run_state.add_relic(offer.id)
		RewardOffer.Type.UPGRADE:
			return _apply_upgrade_reward(offer)
	return false


func apply_damage(amount: int) -> void:
	if _run_state == null or _phase == RunPhase.IDLE or _phase == RunPhase.RUN_OVER:
		return
	if amount <= 0:
		return
	_run_state.take_damage(amount)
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


func _phase_name(phase: RunPhase) -> String:
	return RunPhase.keys()[phase]


func _get_floor_generator() -> FloorGenerator:
	if _floor_generator == null:
		_floor_generator = FloorGenerator.new()
	return _floor_generator
