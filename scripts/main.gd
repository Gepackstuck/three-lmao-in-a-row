class_name Main
extends Node3D

const RunManagerScript := preload("res://scripts/run/run_manager.gd")
const INVALID_CELL := Vector2i(-1, -1)
const MAX_CASCADE_STEPS := 128
const BASE_LEVER_USES_PER_FLOOR := 1
@export var start_seed: int = -1
@export var turn_timer_seconds: float = 15.0

@onready var _board_visual: BoardVisual = $Board3D
@onready var _board_input: BoardInput = $BoardInput
@onready var _camera_rig: CameraRig = $CameraRig
@onready var _hud: Hud = $HUD
@onready var _screen_fx: ScreenFx = $ScreenFx
@onready var _fx: FxDirector = $FxDirector
@onready var _reward_screen: RewardScreen = $RewardScreen
@onready var _death_screen: DeathScreen = $DeathScreen
@onready var _journal_screen: RuleJournal = $RuleJournal
@onready var _shop_screen: ShopScreen = $ShopScreen
@onready var _event_screen: EventScreen = $EventScreen
@onready var _sfx: SfxDirector = $SfxDirector
@onready var _tutorial_screen: TutorialScreen = $TutorialScreen

var _grid: GridManager
var _gravity: GravityController
var _logic: MatchThreeLogic
var _event_rng: EventRNG
var _run_state: RunState
var _floor_data: FloorData
var _mutations: DeckMutationManager
var _shards: RuleShardManager
var _side_effects: SideEffectManager
var _deck: DeckManager
var _shard_catalog: Dictionary = {}
var _selected_cell := INVALID_CELL
var _is_resolving := false
var _modal_open := false
var _timer_remaining := 0.0
var _undo_redo: UndoRedo
var _can_undo := false
var _shop_offers: Array[RewardOffer] = []
var _lever_uses_left := 0
var _lever_uses_max := 0
var _floor_cascade_bonus := 0
var _floor_turn_damage := 0
var _color_goal_color := -1
var _color_goal_target := 0
var _color_goal_progress := 0
var _color_goal_rewarded := false
var _run_manager
var _meta


func _ready() -> void:
	_run_manager = get_node("/root/RunManager")
	_meta = get_node("/root/MetaProgression")
	_undo_redo = UndoRedo.new()
	_undo_redo.clear_history()
	_load_shard_catalog()
	_fx.bind(_camera_rig.camera)
	_connect_signals()
	_start_new_run()


func _exit_tree() -> void:
	if _undo_redo != null:
		_undo_redo.free()
		_undo_redo = null


func get_grid() -> GridManager:
	return _grid


func get_gravity() -> GravityController:
	return _gravity


func is_resolving_animation() -> bool:
	return _is_resolving


func _process(delta: float) -> void:
	var timer_running := _can_time_tick()
	if timer_running:
		_timer_remaining -= delta
		if _timer_remaining <= 0.0:
			_handle_turn_timeout()
			timer_running = _can_time_tick()
			if _timer_remaining <= 0.0:
				_timer_remaining = turn_timer_seconds
	_hud.update_timer(maxf(_timer_remaining, 0.0), timer_running)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_Z:
			_request_undo()
		KEY_J:
			if _journal_screen.visible:
				_on_journal_closed()
			else:
				_open_journal()
		KEY_H:
			if _tutorial_screen.is_open():
				_tutorial_screen.close()
			else:
				_open_tutorial()
		KEY_F11:
			_toggle_fullscreen()


func _connect_signals() -> void:
	_run_manager.run_started.connect(_on_run_started)
	_run_manager.floor_started.connect(_on_floor_started)
	_run_manager.floor_cleared.connect(_on_floor_cleared)
	_run_manager.run_ended.connect(_on_run_ended)
	_run_manager.shards_granted.connect(_on_shards_granted)
	_run_manager.hp_changed.connect(_on_hp_changed)
	_run_manager.score_changed.connect(_on_score_changed)
	_run_manager.turns_changed.connect(_on_turns_changed)
	_hud.rotate_gravity_requested.connect(_on_rotate_gravity_requested)
	_hud.shard_activate_requested.connect(_on_shard_activate_requested)
	_hud.shard_stack_requested.connect(_on_shard_stack_requested)
	_hud.journal_requested.connect(_open_journal)
	_hud.undo_requested.connect(_request_undo)
	_hud.tutorial_requested.connect(_open_tutorial)
	_tutorial_screen.closed.connect(_on_tutorial_closed)
	_board_input.cell_clicked.connect(_on_cell_clicked)
	_board_input.swap_requested.connect(_on_swap_requested)
	_board_input.drag_started.connect(_on_drag_started)
	_board_input.drag_moved.connect(_on_drag_moved)
	_board_input.drag_cancelled.connect(_on_drag_cancelled)
	_reward_screen.reward_chosen.connect(_on_reward_chosen)
	_death_screen.restart_requested.connect(_on_restart_requested)
	_journal_screen.closed.connect(_on_journal_closed)
	_shop_screen.burn_requested.connect(_on_shop_burn_requested)
	_shop_screen.merge_requested.connect(_on_shop_merge_requested)
	_shop_screen.buy_requested.connect(_on_shop_buy_requested)
	_shop_screen.continue_requested.connect(_on_shop_continue_requested)
	_event_screen.event_choice.connect(_on_event_choice)


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _start_new_run() -> void:
	var loadout: Dictionary = _meta.get_starting_loadout()
	_run_manager.start_run(start_seed, loadout)


func _on_run_started(state: RunState) -> void:
	_run_state = state
	_mutations = DeckMutationManager.new()
	_mutations.configure(_meta.get_discovered_mutations(), _meta.get_mutation_observations())
	_mutations.recompute_from_ids(state.deck)
	_undo_redo.clear_history()
	_can_undo = false
	_close_all_modals_silent()
	_hud.update_undo_enabled(false)


func _apply_floor_modifiers(data: FloorData) -> void:
	var floor_free_rotation := false
	_floor_cascade_bonus = 0
	_floor_turn_damage = 0
	_color_goal_color = -1
	_color_goal_target = 0
	_color_goal_progress = 0
	_color_goal_rewarded = false
	for modifier in data.modifiers:
		match modifier.effect_type:
			FloorModifier.EffectType.FREE_ROTATION:
				floor_free_rotation = true
			FloorModifier.EffectType.CASCADE_CHARGE_BONUS:
				_floor_cascade_bonus += maxi(modifier.effect_value, 1)
			FloorModifier.EffectType.COLOR_COLLECTION_GOAL:
				_color_goal_color = modifier.color
				_color_goal_target = maxi(modifier.effect_value, 1)
			FloorModifier.EffectType.IMMOVABLE_COLOR:
				_apply_immovable_floor_color(modifier.color)
			FloorModifier.EffectType.TURN_DAMAGE:
				_floor_turn_damage = maxi(modifier.effect_value, 1)
	var has_free_rotation := RelicEffects.has_free_rotation(_run_state) or floor_free_rotation
	_lever_uses_max = BASE_LEVER_USES_PER_FLOOR + (1 if has_free_rotation else 0)
	_lever_uses_left = _lever_uses_max
	var free_rotations := 0
	if has_free_rotation:
		free_rotations = maxi(RelicEffects.free_rotations_per_floor(_run_state), _lever_uses_max)
	_run_state.free_rotations_remaining = free_rotations


func _apply_immovable_floor_color(color: int) -> void:
	if _grid == null:
		return
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			if _grid.get_piece(cell) == color:
				_grid.freeze_cell(cell, 999)


func _update_color_goal_progress(matches: Array[MatchThreeLogic.MatchGroup]) -> void:
	if _color_goal_color < 0 or _color_goal_target <= 0 or _color_goal_rewarded:
		return
	var gained := 0
	for match_group in matches:
		if match_group.piece_type == _color_goal_color:
			gained += match_group.cells.size()
	if gained <= 0:
		return
	_color_goal_progress = mini(_color_goal_progress + gained, _color_goal_target)
	if _color_goal_progress >= _color_goal_target:
		_color_goal_rewarded = true
		_run_manager.add_score(60)
		_fx.show_banner("ЦЕЛЬ ВЫПОЛНЕНА! +60", Color(0.66, 0.96, 0.7, 1.0))
		_hud.show_message("ЦВЕТОВАЯ ЦЕЛЬ ВЫПОЛНЕНА: +60 ОЧКОВ")
	_refresh_floor_rules_hud()


func _on_floor_started(data: FloorData) -> void:
	_floor_data = data
	_run_state = _run_manager.get_run_state()
	if _run_state == null:
		return
	_close_all_modals_silent()
	_shop_offers = []
	_event_rng = EventRNG.new(_run_state.run_seed, data.floor_number)
	_logic = MatchThreeLogic.new(_event_rng.get_rng())
	_grid = data.create_grid()
	_apply_floor_modifiers(data)
	_gravity = GravityController.new(maxi(_run_state.max_gravity_charges, 1))
	_gravity.force_direction(data.initial_gravity_direction)
	_gravity.charges = _run_state.gravity_charges
	_mutations.recompute_from_ids(_run_state.deck)
	_shards = RuleShardManager.new(_grid, _gravity, _run_state, _event_rng)
	for shard_id in _run_state.shard_ids:
		if _shard_catalog.has(shard_id):
			var shard: RuleShardResource = _shard_catalog[shard_id]
			_shards.add_shard(shard)
	_side_effects = SideEffectManager.new(
		_grid,
		_gravity,
		_run_state,
		_event_rng,
		Callable(self, "_on_manager_score"),
		_mutations
	)
	_deck = DeckManager.new(
		_grid,
		_gravity,
		_run_state,
		_event_rng,
		Callable(self, "_on_manager_score"),
		_mutations
	)
	if PuzzleStateValidator.is_soft_locked(_grid):
		_ensure_playable_board()
	_board_visual.bind(_grid)
	_board_visual.set_table_rotation_for_gravity(data.initial_gravity_direction)
	_board_visual.refresh_status_markers()
	_board_input.configure(_camera_rig.camera, Vector2i(_grid.width, _grid.height), _board_visual)
	_board_input.cancel_pointer()
	_selected_cell = INVALID_CELL
	_is_resolving = false
	_gravity.set_resolving(false)
	_modal_open = false
	_timer_remaining = turn_timer_seconds
	_can_undo = false
	_undo_redo.clear_history()
	_hud.update_undo_enabled(false)
	_gravity.set_resolving(false)
	_refresh_all_hud()
	_hud.update_timer(_timer_remaining, true)
	_fx.show_banner("ЭТАЖ %d" % data.floor_number, Color(1.0, 0.94, 0.16, 1.0))
	_sfx.play(&"match")
	if data.floor_number == 1 and not bool(_meta.tutorial_seen):
		_open_tutorial()
	elif data.floor_type == FloorData.FloorType.SHOP:
		_open_shop()
	elif data.floor_type == FloorData.FloorType.EVENT:
		_open_event()
	_update_input_state()


func _on_floor_cleared(_floor_number: int) -> void:
	_modal_open = true
	_clear_selection()
	_update_input_state()
	_sfx.play(&"reward")
	call_deferred("_show_reward_screen")


func _show_reward_screen() -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK or _floor_data == null:
		return
	_modal_open = true
	_clear_selection()
	_update_input_state()
	_reward_screen.show_offers(
		_floor_data.reward_options,
		"ЭТАЖ %d ПРОЙДЕН - ВЫБЕРИ НАГРАДУ" % _floor_data.floor_number
	)


func _on_reward_chosen(index: int) -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK:
		return
	var chosen: RewardOffer = _run_manager.choose_reward(index)
	if chosen == null:
		return
	_reward_screen.hide_screen()
	_modal_open = false
	_run_state = _run_manager.get_run_state()
	if _run_state != null:
		_mutations.recompute_from_ids(_run_state.deck)
		_sync_gravity_from_state()
	_refresh_all_hud()
	_sfx.play(&"reward")
	_run_manager.advance_floor()


func _on_run_ended(result: RunResult) -> void:
	if result == null:
		return
	if _mutations != null:
		result.discovered_mutations = _mutations.discovered_mutations.duplicate()
		result.mutation_observations = _mutations.discovery_counts.duplicate(true)
	_meta.apply_run_result(result)
	_reward_screen.hide_screen()
	_journal_screen.hide_screen()
	_shop_screen.hide_screen()
	_event_screen.hide_screen()
	_tutorial_screen.hide_screen()
	_modal_open = true
	_can_undo = false
	_is_resolving = false
	_gravity.set_resolving(false)
	_run_state = null
	_board_input.set_enabled(false)
	_hud.update_undo_enabled(false)
	_death_screen.show_result(result)
	_sfx.play(&"damage")


func _on_restart_requested() -> void:
	_death_screen.hide_screen()
	_modal_open = false
	_start_new_run()


func _on_shards_granted(shard_ids: Array[StringName]) -> void:
	if _shards == null:
		return
	for shard_id in shard_ids:
		if _shard_catalog.has(shard_id):
			var shard: RuleShardResource = _shard_catalog[shard_id]
			_shards.add_shard(shard)
	_refresh_shards_hud()


func _on_hp_changed(_current: int, _maximum: int) -> void:
	_refresh_run_hud()


func _on_score_changed(_score: int, _target_score: int) -> void:
	_refresh_run_hud()


func _on_turns_changed(_turns_used: int, _turn_limit: int) -> void:
	_refresh_run_hud()


func _on_manager_score(points: int) -> void:
	if _run_manager.get_run_state() != null:
		_run_manager.add_score(points)


func _on_drag_started(cell: Vector2i) -> void:
	if not _can_player_act():
		return
	_board_visual.begin_drag(cell)


func _on_drag_moved(world_position: Vector3) -> void:
	if not _can_player_act():
		return
	_board_visual.update_drag(world_position)


func _on_drag_cancelled() -> void:
	if _board_visual != null:
		_board_visual.end_drag(true)


func _on_cell_clicked(cell: Vector2i) -> void:
	if _board_visual.is_dragging():
		_board_visual.end_drag(true)
	if not _can_player_act() or _grid.is_empty(cell) or _grid.is_immovable(cell):
		return
	if _selected_cell == INVALID_CELL:
		_select_cell(cell)
	elif _selected_cell == cell:
		_clear_selection()
	elif _are_adjacent(_selected_cell, cell):
		var from := _selected_cell
		_clear_selection()
		_attempt_swap(from, cell)
	else:
		_select_cell(cell)


func _on_swap_requested(from: Vector2i, to: Vector2i) -> void:
	if not _can_player_act():
		_board_visual.cancel_drag()
		return
	if not _is_valid_swap(from, to):
		_board_visual.end_drag(true)
		return
	_clear_selection()
	if _board_visual.is_dragging():
		_board_visual.end_drag(false)
	_attempt_swap(from, to)


func _is_valid_swap(from: Vector2i, to: Vector2i) -> bool:
	if _grid == null:
		return false
	if not _grid.is_valid_position(from) or not _grid.is_valid_position(to):
		return false
	if not _are_adjacent(from, to):
		return false
	if _grid.is_empty(from) or _grid.is_empty(to):
		return false
	if _grid.is_immovable(from) or _grid.is_immovable(to):
		return false
	return _grid.get_piece(from) != _grid.get_piece(to)


func _attempt_swap(from: Vector2i, to: Vector2i) -> void:
	if not _can_player_act():
		return
	if not _is_valid_swap(from, to):
		return
	var before_snapshot := _capture_undo_snapshot()
	_set_resolving(true)
	_grid.swap(from, to)
	await _board_visual.animate_swap(from, to)
	if MatchThreeLogic.find_matches(_grid).is_empty():
		_grid.swap(from, to)
		await _board_visual.animate_swap(from, to)
		_play_miss_fx(from, to)
		_sfx.play(&"swap")
		_set_resolving(false)
		return
	_sfx.play(&"swap")
	await _resolve_board_cascades(true)
	_ensure_playable_board()
	await _finish_turn_effects(before_snapshot)


func _on_rotate_gravity_requested() -> void:
	if not _can_player_act():
		return
	var state: RunState = _run_manager.get_run_state()
	if _lever_uses_left <= 0:
		return
	var before_snapshot := _capture_undo_snapshot()
	var before_direction := _gravity.current_dir
	var gravity_bias := _mutations.get_gravity_bias()
	var free_rotation := RelicEffects.has_free_rotation(state) and state.free_rotations_remaining > 0
	if not _gravity.rotate_gravity(gravity_bias, free_rotation):
		return
	if free_rotation:
		state.free_rotations_remaining = maxi(state.free_rotations_remaining - 1, 0)
	_lever_uses_left = maxi(_lever_uses_left - 1, 0)
	var active_effects := _shards.get_active_effects()
	var overrides: Array = active_effects.get("gravity_overrides", [])
	if not overrides.is_empty():
		_gravity.force_direction(_direction_from_value(int(overrides[overrides.size() - 1])))
	_sync_state_from_gravity()
	if gravity_bias != 0:
		var hinted := false
		for mutation in _mutations.active_mutations:
			if mutation.mutation_type == DeckMutationResource.MutationType.GRAVITY_BIAS:
				if not hinted and not _mutations.is_discovered(mutation.id):
					_hud.show_message("СТОЛ КРУТАНУЛСЯ КАК-ТО НЕ ТАК...")
					hinted = true
				_observe_mutation_event("gravity", mutation.trigger_color, true)
	var rotation_steps := posmod(int(_gravity.current_dir) - int(before_direction), 4)
	if rotation_steps == 0:
		rotation_steps = 4
	_set_resolving(true)
	_camera_rig.play_gravity_tilt(_gravity.current_dir)
	var table_tween: Tween = _board_visual.animate_table_rotation(rotation_steps)
	_play_lever_fx()
	_sfx.play(&"lever")
	_refresh_gravity_hud()
	await table_tween.finished
	var edge_cells := _gravity.get_bottom_edge_cells(_grid)
	var edge_colors: Array[int] = []
	for cell in edge_cells:
		edge_colors.append(_grid.get_piece(cell))
	var swept_cells := _gravity.clear_bottom_edge(_grid)
	_play_sweep_fx(swept_cells, edge_colors)
	await _board_visual.animate_sweep_off(swept_cells, _gravity.current_dir)
	var moves := _gravity.apply_gravity_to_grid(_grid)
	await _board_visual.animate_gravity(moves)
	var spawned_cells := _logic.refill(_grid)
	await _board_visual.animate_spawn(spawned_cells, _grid)
	await _resolve_board_cascades(true)
	_ensure_playable_board()
	await _finish_turn_effects(before_snapshot)


func _finish_turn_effects(before_snapshot: Dictionary) -> void:
	await _tick_shards_fx()
	if _grid != null:
		_grid.tick_cell_statuses()
		_board_visual.refresh_status_markers()
	_sync_gravity_from_state()
	_refresh_all_hud()
	_run_manager.finish_turn()
	_run_state = _run_manager.get_run_state()
	if _run_state != null and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE:
		if _floor_turn_damage > 0:
			var toxic_damage: int = _floor_turn_damage
			_run_manager.apply_damage(toxic_damage)
			_run_state = _run_manager.get_run_state()
		if _run_state != null and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE:
			_timer_remaining = turn_timer_seconds
			_push_undo(before_snapshot)
	_set_resolving(false)


func _resolve_board_cascades(trigger_side_effects: bool = true) -> void:
	var cascade_depth := 0
	var side_queue: Array[MatchThreeLogic.MatchGroup] = []
	while cascade_depth < MAX_CASCADE_STEPS:
		var matches := MatchThreeLogic.find_matches(_grid)
		if matches.is_empty():
			break
		cascade_depth += 1
		var cleared_cells := MatchThreeLogic.clear_matches(_grid, matches)
		if cleared_cells.is_empty():
			break
		_update_color_goal_progress(matches)
		_award_base_match_score(matches)
		_play_match_clear_fx(matches, cascade_depth)
		_sfx.play(&"match" if cascade_depth == 1 else &"combo")
		if trigger_side_effects:
			for match_group in matches:
				if match_group.tier != MatchThreeLogic.Tier.BASE and side_queue.size() < 2:
					side_queue.append(match_group)
		var pre_effect_rows := _grid.to_rows()
		_apply_shard_clear_colors(matches)
		var activation_logs: Array[Dictionary] = []
		for match_group in matches:
			activation_logs.append_array(_deck.resolve_match_group(match_group, cascade_depth))
			_apply_mutation_spawn_on_match(match_group)
		if not activation_logs.is_empty():
			_play_card_logs_fx(activation_logs)
		_run_state = _run_manager.get_run_state()
		if _run_state != null:
			_mutations.recompute_from_ids(_run_state.deck)
		var diff := _diff_grid_since(pre_effect_rows)
		_apply_visual_diff(diff)
		var extra_cleared: Array[Vector2i] = diff["cleared_cells"]
		if not extra_cleared.is_empty():
			_play_extra_clear_fx(diff)
		var all_cleared := cleared_cells.duplicate()
		all_cleared.append_array(extra_cleared)
		await _board_visual.animate_clear(all_cleared)
		var pre_spawned: Array[Vector2i] = diff["spawned_cells"]
		if not pre_spawned.is_empty():
			await _board_visual.animate_spawn(pre_spawned, _grid)
		_board_visual.refresh_status_markers()
		var gravity_vector := _gravity.get_gravity_vector()
		var moves := GravityController.compact_grid(_grid, gravity_vector)
		await _board_visual.animate_gravity(moves)
		var refill_cells := _logic.refill(_grid)
		await _board_visual.animate_spawn(refill_cells, _grid)
		if cascade_depth >= 2:
			_apply_cascade_bonuses(cascade_depth)
	if cascade_depth >= MAX_CASCADE_STEPS:
		push_error("Cascade resolution did not stabilize within %d steps." % MAX_CASCADE_STEPS)
	if trigger_side_effects and not side_queue.is_empty():
		await _apply_side_effects_for_matches(side_queue)


func _award_base_match_score(matches: Array[MatchThreeLogic.MatchGroup]) -> void:
	var total := 0
	for match_group in matches:
		total += _base_match_score(match_group)
		_observe_mutation_event("score", match_group.piece_type, false)
	if total > 0:
		_run_manager.add_score(total)


func _base_match_score(match_group: MatchThreeLogic.MatchGroup) -> int:
	var base_score := float(match_group.cells.size() * 10)
	if match_group.tier == MatchThreeLogic.Tier.ENHANCED:
		base_score *= 1.5
	elif match_group.tier == MatchThreeLogic.Tier.RARE:
		base_score *= 2.0
	var bonus := _mutations.get_color_score_bonus(match_group.piece_type)
	if bonus > 0:
		base_score *= 1.0 + float(bonus) / 100.0
	return floori(base_score)


func _apply_shard_clear_colors(matches: Array[MatchThreeLogic.MatchGroup]) -> void:
	if _shards == null or _grid == null:
		return
	var clear_colors: Array = _shards.get_active_effects().get("clear_colors", [])
	if clear_colors.is_empty():
		return
	for match_group in matches:
		if not clear_colors.has(match_group.piece_type):
			continue
		for y in _grid.height:
			for x in _grid.width:
				var cell := Vector2i(x, y)
				if _grid.get_piece(cell) == match_group.piece_type:
					_grid.set_piece(cell, GridManager.EMPTY)


func _apply_mutation_spawn_on_match(match_group: MatchThreeLogic.MatchGroup) -> void:
	if _mutations == null or _grid == null:
		return
	var spawn_count := _mutations.get_spawn_on_match(match_group.piece_type)
	if spawn_count <= 0:
		return
	var empty_cells := _grid.get_empty_cells()
	for spawn_index in spawn_count:
		if empty_cells.is_empty():
			break
		var pick := _event_rng.pick_index(empty_cells.size())
		var cell := empty_cells[pick]
		empty_cells.remove_at(pick)
		var type_index := _event_rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)
		_grid.set_piece(cell, GridManager.PIECE_TYPES[type_index])
	_observe_mutation_event("spawn", match_group.piece_type, false)


func _apply_cascade_bonuses(cascade_depth: int) -> void:
	if _run_state == null:
		return
	var mutation_bonus := _mutations.get_cascade_charge_bonus()
	var relic_bonus := RelicEffects.cascade_charge_bonus(_run_state)
	var total_bonus := mutation_bonus + relic_bonus + _floor_cascade_bonus
	if total_bonus <= 0:
		return
	var granted := _run_state.add_gravity_charges(total_bonus)
	_sync_gravity_from_state()
	if granted > 0:
		_fx.float_text_at_world(
			Vector3(0.0, 1.4, 0.0),
			"ЗАРЯД +%d" % granted,
			Color(0.35, 1.0, 0.45, 1.0),
			24,
			0.8,
			60.0
		)
	if mutation_bonus > 0:
		for mutation in _mutations.active_mutations:
			if mutation.mutation_type == DeckMutationResource.MutationType.CASCADE_BONUS:
				_observe_mutation_event("cascade", mutation.trigger_color, true)
	if cascade_depth >= 3:
		_fx.show_banner("КАСКАД x%d" % cascade_depth, Color(1.0, 0.3, 0.95, 1.0))


func _apply_side_effects_for_matches(matches: Array[MatchThreeLogic.MatchGroup]) -> void:
	if _side_effects == null or _run_state == null:
		return
	var grid_changed := false
	var gravity_changed := false
	var applied_count := 0
	for match_group in matches:
		if _run_state == null:
			break
		var effect := _side_effects.roll_side_effect(_run_state.floor_number)
		if effect == null:
			continue
		var result := _side_effects.apply_side_effect(effect)
		applied_count += 1
		_play_side_effect_result_fx(result)
		if result.effect_type == SideEffectResource.SideEffectType.NEGATIVE_FREEZE:
			for mutation in _mutations.active_mutations:
				if mutation.mutation_type == DeckMutationResource.MutationType.FREEZE_RESISTANCE:
					_observe_mutation_event("freeze", mutation.trigger_color, false)
		if not result.affected_cells.is_empty() or result.soft_lock_shuffled or result.cancelled:
			grid_changed = true
		if result.gravity_changed:
			gravity_changed = true
	_run_state = _run_manager.get_run_state()
	if applied_count > 0:
		_sync_gravity_from_state()
		if grid_changed:
			_board_visual.rebuild()
			_board_visual.refresh_status_markers()
		if gravity_changed:
			var gravity_tween: Tween = _board_visual.animate_to_gravity(_gravity.current_dir)
			if gravity_tween != null:
				await gravity_tween.finished
		if _run_state != null:
			_mutations.recompute_from_ids(_run_state.deck)
		_refresh_all_hud()
		if not MatchThreeLogic.find_matches(_grid).is_empty():
			await _resolve_board_cascades(false)
		_ensure_playable_board()
		_board_visual.refresh_status_markers()


func _tick_shards_fx() -> void:
	if _shards == null or _grid == null:
		return
	var results := _shards.tick_turn()
	_refresh_shards_hud()
	var applied: Array[ExplosionResult] = []
	for result in results:
		if result.applied:
			applied.append(result)
	if applied.is_empty():
		return
	var center := Vector3(0.0, 1.0, 0.0)
	for result in applied:
		for cell in result.affected_cells:
			var color := Color(1.0, 0.9, 0.2, 1.0)
			if _grid.is_valid_position(cell) and not _grid.is_empty(cell):
				color = PieceVisual.color_for(_grid.get_piece(cell))
			var burst_scale := 0.9 if applied.size() == 1 else 0.55
			_fx.spawn_burst(_board_visual.cell_to_world_global(cell) + Vector3.UP * 0.2, color, burst_scale)
	if applied.size() == 1:
		var single := applied[0]
		_fx.float_text_at_world(center, single.explosion_name.to_upper(), Color(1.0, 0.85, 0.2, 1.0), 32, 1.0, 48.0)
		_hud.show_message(single.explosion_name + " - " + single.description)
	else:
		var names: Array[String] = []
		for result in applied:
			names.append(result.explosion_name.to_upper())
		_fx.show_banner("ВЗРЫВ x%d" % applied.size(), Color(1.0, 0.85, 0.2, 1.0))
		_hud.show_message("ВЗРЫВЫ: " + ", ".join(names))
		var headline := ""
		for index in mini(names.size(), 3):
			if index > 0:
				headline += " + "
			headline += names[index]
		_fx.float_text_at_world(center, headline, Color(1.0, 0.85, 0.2, 1.0), 22, 0.9, 44.0)
	_fx.spawn_ring(Vector3(0.0, 0.6, 0.0), Color(1.0, 0.85, 0.2, 1.0), 1.6, 0.4)
	_screen_fx.pulse_flash(Color(1.0, 0.3, 0.85, 1.0), 0.18, 0.25)
	_screen_fx.pulse_aberration(0.006, 0.3)
	_camera_rig.shake(0.22, 0.28)
	_sfx.play(&"explosion")
	_board_visual.rebuild()
	_run_state = _run_manager.get_run_state()
	if _run_state != null:
		_mutations.recompute_from_ids(_run_state.deck)
	_sync_gravity_from_state()
	var shard_gravity_tween: Tween = _board_visual.animate_to_gravity(_gravity.current_dir)
	if shard_gravity_tween != null:
		await shard_gravity_tween.finished
	_refresh_all_hud()
	_board_visual.refresh_status_markers()
	await get_tree().create_timer(0.4).timeout


func _play_side_effect_result_fx(result: SideEffectResult) -> void:
	var color := Color(0.95, 0.93, 1.0, 1.0)
	var prefix := ""
	if result.effect_type == SideEffectResource.SideEffectType.POSITIVE_CHARGE \
			or result.effect_type == SideEffectResource.SideEffectType.POSITIVE_CARD \
			or result.effect_type == SideEffectResource.SideEffectType.POSITIVE_SCORE:
		color = Color(0.35, 1.0, 0.45, 1.0)
	elif result.effect_type == SideEffectResource.SideEffectType.NEGATIVE_FREEZE \
			or result.effect_type == SideEffectResource.SideEffectType.NEGATIVE_GRAVITY \
			or result.effect_type == SideEffectResource.SideEffectType.NEGATIVE_BLOCK:
		color = Color(1.0, 0.3, 0.4, 1.0)
	if result.cancelled:
		prefix = "ОТМЕНЕНО! "
	var screen_center := get_viewport().get_visible_rect().size
	_fx.float_text_screen(
		Vector2(screen_center.x * 0.5, screen_center.y * 0.24),
		prefix + result.effect_name.to_upper(),
		color,
		32,
		0.95,
		44.0
	)
	_hud.show_message(prefix + result.effect_name + " - " + result.description)
	for cell in result.affected_cells:
		if _grid.is_valid_position(cell) and not _grid.is_empty(cell):
			var burst_color := PieceVisual.color_for(_grid.get_piece(cell))
			_fx.spawn_burst(_board_visual.cell_to_world_global(cell) + Vector3.UP * 0.2, burst_color, 0.85)
	if not result.affected_cells.is_empty():
		_fx.spawn_ring(Vector3(0.0, 0.5, 0.0), color, 1.35, 0.34)
	if result.score_changed > 0:
		_fx.float_text_at_world(Vector3(0.0, 1.35, 0.0), "+%d" % result.score_changed, Color(1.0, 0.94, 0.16, 1.0), 24, 0.8, 54.0)
	if result.charges_changed != 0:
		var charge_text := "ЗАРЯД +%d" % result.charges_changed
		if result.charges_changed < 0:
			charge_text = "ЗАРЯД %d" % result.charges_changed
		_fx.float_text_at_world(Vector3(0.0, 1.35, 0.0), charge_text, Color(0.0, 0.9, 1.0, 1.0), 24, 0.8, 54.0)
	_camera_rig.shake(0.14, 0.2)
	_screen_fx.pulse_aberration(0.0045, 0.25)
	if color.r > 0.9 and color.g < 0.5:
		_sfx.play(&"damage")
	else:
		_sfx.play(&"clear")


func _play_card_logs_fx(logs: Array[Dictionary]) -> void:
	var triggered_ids: Array[StringName] = []
	var triggered: Dictionary = {}
	var synergy := false
	var synergy_total := 0
	var effects: Array[Dictionary] = []
	var charges: Array[Dictionary] = []
	for entry in logs:
		var event_name := str(entry.get("event", ""))
		match event_name:
			"card_triggered":
				var card_id := StringName(str(entry.get("card_id", "")))
				if not triggered.has(card_id):
					triggered[card_id] = {
						"name": str(entry.get("display_name", "")),
						"color": int(entry.get("color", -1)),
						"count": 0,
						"score": 0,
					}
					triggered_ids.append(card_id)
				var item: Dictionary = triggered[card_id]
				item["count"] = int(item["count"]) + 1
				item["score"] = int(item["score"]) + int(entry.get("score", 0))
			"synergy":
				synergy = true
				synergy_total = int(entry.get("score", 0))
			"card_effect":
				effects.append(entry)
			"card_charges":
				charges.append(entry)
	if not triggered_ids.is_empty():
		_hud.pulse_cards(triggered_ids)
	if synergy:
		_fx.show_banner("СИНЕРГИЯ! +%d" % synergy_total, Color(1.0, 0.3, 0.95, 1.0))
	var popup_index := 0
	for card_id in triggered_ids:
		var item: Dictionary = triggered[card_id]
		var card_score := int(item["score"])
		if synergy or card_score <= 0:
			continue
		var card_count := int(item["count"])
		var popup_text := "%s +%d" % [str(item["name"]).to_upper(), card_score]
		if card_count > 1:
			popup_text = "%s x%d +%d" % [str(item["name"]).to_upper(), card_count, card_score]
		var entry_color := int(item["color"])
		var card_color := Color(1.0, 0.81, 0.46, 1.0)
		if entry_color >= 0:
			card_color = PieceVisual.color_for(entry_color)
		var popup_position := Vector3(
			-2.1 + float(popup_index % 3) * 1.6,
			1.55,
			2.5 - float(popup_index / 3) * 0.8
		)
		_fx.float_text_at_world(popup_position, popup_text, card_color, 22, 0.85, 52.0)
		popup_index += 1
	for entry in effects:
		if popup_index >= 5:
			break
		var entry_color := int(entry.get("color", -1))
		var card_color := Color(1.0, 0.81, 0.46, 1.0)
		if entry_color >= 0:
			card_color = PieceVisual.color_for(entry_color)
		_fx.float_text_at_world(
			Vector3(-1.4 + float(popup_index % 3) * 1.4, 1.25, 2.3),
			str(entry.get("display_name", "")).to_upper(),
			card_color,
			22,
			0.8,
			62.0
		)
		popup_index += 1
	for entry in charges:
		_fx.float_text_at_world(
			Vector3(0.0, 1.35, 0.0),
			"ЗАРЯД +%d" % int(entry.get("charges", 0)),
			Color(0.35, 1.0, 0.45, 1.0),
			24,
			0.8,
			60.0
		)


func _observe_mutation_event(event_type: String, color: int, explicit: bool) -> void:
	if _mutations == null:
		return
	var events: Array = [{"type": event_type, "color": color, "explicit": explicit}]
	for mutation in _mutations.active_mutations:
		if mutation.trigger_color != color:
			continue
		if _mutations.check_discovery(mutation, events):
			_on_mutation_discovered(mutation)


func _on_mutation_discovered(_mutation: DeckMutationResource) -> void:
	_hud.show_message("ЧТО-ТО ЩЁЛКНУЛО В ЖУРНАЛЕ...")
	_sfx.play(&"reward")


func _on_shard_activate_requested(shard_id: StringName) -> void:
	if not _can_use_shards():
		return
	var target: RuleShardResource = null
	for shard in _shards.available_shards:
		if shard.id == shard_id:
			target = shard
			break
	if target == null:
		return
	await _activate_shards([target])


func _on_shard_stack_requested() -> void:
	if not _can_use_shards():
		return
	if _shards.available_shards.size() < 2:
		return
	var free_slots := RuleShardManager.MAX_ACTIVE_SHARDS - _shards.active_shards.size()
	if free_slots < 2:
		return
	var targets: Array[RuleShardResource] = []
	for shard in _shards.available_shards:
		if targets.size() >= free_slots:
			break
		targets.append(shard)
	await _activate_shards(targets)


func _activate_shards(shards: Array[RuleShardResource]) -> void:
	if _shards == null or shards.is_empty():
		return
	var before_dir := _gravity.current_dir
	var before_rows := _grid.capture_state()
	_set_resolving(true)
	if not _shards.stack_shards(shards):
		_set_resolving(false)
		return
	var names: Array[String] = []
	for shard in shards:
		names.append(shard.display_name)
	_fx.show_banner("ОСКОЛОК: " + names[0].to_upper(), Color(1.0, 0.3, 0.95, 1.0))
	_hud.show_message("АКТИВИРОВАН ОСКОЛОК: " + ", ".join(names))
	_screen_fx.pulse_flash(Color(1.0, 0.3, 0.95, 1.0), 0.16, 0.24)
	_screen_fx.pulse_aberration(0.005, 0.28)
	_camera_rig.shake(0.14, 0.2)
	_sfx.play(&"lever")
	if _grid.capture_state() != before_rows:
		_board_visual.rebuild()
	_board_visual.refresh_status_markers()
	if _gravity.current_dir != before_dir:
		var shard_table_tween: Tween = _board_visual.animate_to_gravity(_gravity.current_dir)
		if shard_table_tween != null:
			await shard_table_tween.finished
		_camera_rig.play_gravity_tilt(_gravity.current_dir)
	_sync_gravity_from_state()
	_refresh_all_hud()
	if not MatchThreeLogic.find_matches(_grid).is_empty():
		await _resolve_board_cascades(false)
	_ensure_playable_board()
	_set_resolving(false)


func _open_tutorial() -> void:
	if _is_resolving or _modal_open or _run_state == null:
		return
	if _tutorial_screen.is_open():
		return
	_modal_open = true
	_clear_selection()
	_tutorial_screen.show_tutorial(_tutorial_pages())
	_update_input_state()


func _on_tutorial_closed() -> void:
	_modal_open = false
	if _meta != null and not bool(_meta.tutorial_seen):
		_meta.mark_tutorial_seen()
	_update_input_state()


func _tutorial_pages() -> Array[Dictionary]:
	var pages: Array[Dictionary] = [
		{
			"title": "ЦЕЛЬ ЗАБЕГА",
			"body": "У ТЕБЯ 12 ЭТАЖЕЙ. НА КАЖДОМ НУЖНО НАБРАТЬ ЦЕЛЬ ПО ОЧКАМ ЗА ОТВЕДЁННЫЕ ХОДЫ. НЕ УСПЕЛ - ТЕРЯЕШЬ HP, А ЗА ПРОСРОЧЕННЫЕ ХОДЫ ПЛАТИШЬ HP. КОГДА HP КОНЧАЕТСЯ, ЗАБЕГ ЗАВЕРШЁН. ЗА КАЖДЫЙ ПРОЙДЕННЫЙ ЭТАЖ ВЫБИРАЕШЬ ОДНУ НАГРАДУ ИЗ ТРЁХ.",
			"hint": "ПОСМОТРИ ВВЕРХ: ТАМ ЦЕЛЬ ПО ОЧКАМ, ОСТАТОК ХОДОВ И HP.",
		},
		{
			"title": "КАК СОБИРАТЬ",
			"body": "МЕНЯЙ МЕСТАМИ ДВЕ СОСЕДНИЕ ФИШКИ: КЛИКНИ ПО ОДНОЙ, ПОТОМ ПО ДРУГОЙ ИЛИ ПОТЯНИ ФИШКУ МЫШКОЙ. ЕСЛИ РЯДОМ ОКАЗАЛОСЬ 3+ ОДИНАКОВЫХ ФИШЕК В ЛЮБУЮ ФОРМУ, ОНИ ВЗРЫВАЮТСЯ И ДАЮТ ОЧКИ. ОБМЕН БЕЗ ГРУППЫ НЕ ТРАТИТ ХОД. ГРУППА ИЗ 4+ ДАЁТ БОЛЬШЕ ОЧКОВ И ЗАПУСКАЕТ ПОБОЧНЫЙ ЭФФЕКТ.",
			"hint": "СОБЕРИ ЛЮБУЮ ГРУППУ ИЗ 3 ОДИНАКОВЫХ ФИШЕК РЯДОМ.",
		},
		{
			"title": "КОЛОДА - ТВОЯ СИЛА",
			"body": "СПРАВА ВИДНЫ ВСЕ ТВОИ КАРТЫ И ЧТО ОНИ ДЕЛАЮТ. КАРТЫ СРАБАТЫВАЮТ САМИ, КОГДА ТЫ СОБИРАЕШЬ ГРУППУ ИХ ЦВЕТА: 3+ ФИШКИ ДЛЯ БАЗОВОЙ, 4+ ДЛЯ УСИЛЕННОЙ. НОВЫЕ КАРТЫ ТЫ ВЫБИРАЕШЬ В НАГРАДЕ ПОСЛЕ ЭТАЖА - СОБИРАЙ КОЛОДУ ПОД СВОЙ ЦВЕТ. КАРТЫ РАЗНЫХ ЦВЕТОВ В ОДНОМ ХОДЕ ПЕРЕМНОЖАЮТ ОЧКИ.",
			"hint": "ПОСМОТРИ В ПАНЕЛЬ СПРАВА: КАКИЕ КАРТЫ У ТЕБЯ УЖЕ ЕСТЬ?",
		},
		{
			"title": "РЫЧАГ, ОСКОЛКИ, НАГРАДЫ",
			"body": "РЫЧАГ СПРАВА ВНИЗУ ПОВОРАЧИВАЕТ СТОЛ НА 90 ГРАДУСОВ, СДУВАЕТ НИЖНИЙ КРАЙ И ПЕРЕСЫПАЕТ ФИШКИ ВНИЗ. ЭТО ХОД И 1 ЗАРЯД. СЛЕВА - ОСКОЛКИ: НЕОБЯЗАТЕЛЬНЫЕ РАЗОВЫЕ УСИЛЕНИЯ, НАЖМИ, ЧТОБЫ АКТИВИРОВАТЬ. ПОСЛЕ ЭТАЖА ВЫБИРАЙ НАГРАДУ: КАРТУ, РЕЛИКВИЮ ИЛИ УЛУЧШЕНИЕ. Z - ОТМЕНА ХОДА, J - ЖУРНАЛ.",
			"hint": "ПРОБУЙ РАЗНЫЕ ЦВЕТА КАРТ - КАЖДЫЙ ЗАБЕГ СОБИРАЕТСЯ ПО-НОВОМУ.",
		},
	]
	return pages


func _open_journal() -> void:
	if _run_state == null or _mutations == null or _shards == null or _side_effects == null:
		return
	if _is_resolving:
		return
	_modal_open = true
	_clear_selection()
	_update_input_state()
	var active_data: Array[Dictionary] = []
	for active in _shards.active_shards:
		active_data.append({
			"name": active.shard.display_name,
			"remaining": active.remaining_turns,
		})
	_journal_screen.show_journal(
		_mutations.get_journal_entries(),
		active_data,
		_side_effects.get_pool_summary()
	)


func _on_journal_closed() -> void:
	_journal_screen.hide_screen()
	_modal_open = false
	_update_input_state()


func _open_shop() -> void:
	_modal_open = true
	_clear_selection()
	if _run_state != null and _floor_data != null:
		var shop_rng := RandomNumberGenerator.new()
		shop_rng.seed = hash([_run_state.run_seed, _floor_data.floor_number, "shop"])
		_shop_offers = RewardTable.new().generate_shop_options(
			shop_rng,
			_floor_data.floor_number,
			_run_state
		)
	_update_input_state()
	_refresh_shop_screen()


func _refresh_shop_screen() -> void:
	if _run_state == null or _floor_data == null:
		return
	var offer_entries: Array[Dictionary] = []
	for offer in _shop_offers:
		var price := RewardTable.offer_price(offer, _floor_data.floor_number)
		offer_entries.append({
			"name": offer.display_name,
			"description": offer.description,
			"price": price,
			"can_buy": _run_state.gold >= price,
		})
	_shop_screen.show_shop(_build_shop_cards(), _run_state.gold, offer_entries)


func _on_shop_buy_requested(offer_index: int) -> void:
	if _run_state == null or _floor_data == null:
		return
	if _run_manager.get_phase() != RunManagerScript.RunPhase.SHOP:
		return
	if offer_index < 0 or offer_index >= _shop_offers.size():
		return
	var offer := _shop_offers[offer_index]
	var price := RewardTable.offer_price(offer, _floor_data.floor_number)
	if not _run_state.spend_gold(price):
		return
	if not _run_manager.apply_reward(offer):
		_run_state.add_gold(price)
		return
	_shop_offers.remove_at(offer_index)
	_run_state = _run_manager.get_run_state()
	if _run_state != null:
		_mutations.recompute_from_ids(_run_state.deck)
		_sync_gravity_from_state()
	_refresh_all_hud()
	_refresh_shop_screen()
	_sfx.play(&"reward")


func _build_shop_cards() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _run_state == null:
		return entries
	var counts: Dictionary = {}
	for card_id in _run_state.deck:
		counts[card_id] = int(counts.get(card_id, 0)) + 1
	for card_id in counts.keys():
		var card := CardCatalog.get_card(card_id)
		if card == null:
			continue
		var count := int(counts[card_id])
		var upgrade_id := card.upgrade_id
		if upgrade_id == &"":
			upgrade_id = RewardTable.upgraded_card_id(card_id)
		var can_burn := _run_state.deck.size() > 1 and _run_state.gold >= ShopScreen.BURN_COST
		var can_merge := count >= 2 and upgrade_id != &"" and _run_state.gold >= ShopScreen.MERGE_COST
		entries.append({
			"id": card_id,
			"name": card.display_name,
			"description": card.description,
			"count": count,
			"can_burn": can_burn,
			"can_merge": can_merge,
		})
	return entries


func _on_shop_burn_requested(card_id: StringName) -> void:
	if _run_state == null or _run_manager.get_phase() != RunManagerScript.RunPhase.SHOP:
		return
	if _run_state.deck.size() <= 1 or _run_state.gold < ShopScreen.BURN_COST:
		return
	if not _run_state.remove_card(card_id):
		return
	_run_state.spend_gold(ShopScreen.BURN_COST)
	_after_shop_deck_changed()


func _on_shop_merge_requested(card_id: StringName) -> void:
	if _run_state == null or _run_manager.get_phase() != RunManagerScript.RunPhase.SHOP:
		return
	var card := CardCatalog.get_card(card_id)
	if card == null or _run_state.gold < ShopScreen.MERGE_COST:
		return
	var upgrade_id := card.upgrade_id
	if upgrade_id == &"":
		upgrade_id = RewardTable.upgraded_card_id(card_id)
	if upgrade_id == &"":
		return
	if not _run_state.merge_cards(card_id, upgrade_id):
		return
	_run_state.spend_gold(ShopScreen.MERGE_COST)
	_after_shop_deck_changed()


func _after_shop_deck_changed() -> void:
	_mutations.recompute_from_ids(_run_state.deck)
	_refresh_all_hud()
	_refresh_shop_screen()
	_sfx.play(&"reward")


func _on_shop_continue_requested() -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.SHOP:
		return
	_shop_screen.hide_screen()
	_modal_open = false
	_run_manager.complete_floor()
	_update_input_state()


func _open_event() -> void:
	_modal_open = true
	_clear_selection()
	_update_input_state()
	_event_screen.show_event(
		"СЛУЧАЙ НА ПОМОЙКЕ",
		"НА ПОМОЙКЕ ЧТО-ТО БЛЕСТИТ. МОЖЕТ, ЭТО ЗОЛОТО? А МОЖЕТ, НЕ ОЧЕНЬ. РЕШАЙ БЫСТРО!",
		["ВЗЯТЬ 15 ЗОЛОТА", "ВОССТАНОВИТЬ 6 HP", "ВЗЯТЬ СЛУЧАЙНЫЙ ОСКОЛОК"]
	)


func _on_event_choice(choice_index: int) -> void:
	if _run_state == null or _run_manager.get_phase() != RunManagerScript.RunPhase.EVENT:
		return
	match choice_index:
		0:
			_run_state.add_gold(15)
		1:
			_run_state.heal(6)
		2:
			var ids: Array = _shard_catalog.keys()
			if not ids.is_empty():
				var pick := _event_rng.pick_index(ids.size())
				var shard_id: StringName = ids[pick]
				_run_state.add_shard(shard_id)
				if _shards != null and _shard_catalog.has(shard_id):
					var shard: RuleShardResource = _shard_catalog[shard_id]
					_shards.add_shard(shard)
	_event_screen.hide_screen()
	_modal_open = false
	_refresh_all_hud()
	_sfx.play(&"reward")
	_run_manager.complete_floor()
	_update_input_state()


func _capture_undo_snapshot() -> Dictionary:
	if _grid == null or _gravity == null or _shards == null:
		return {}
	var run_snapshot: Dictionary = _run_manager.capture_snapshot()
	if run_snapshot.is_empty():
		return {}
	return {
		"run": run_snapshot,
		"grid": _grid.capture_state(),
		"gravity_dir": int(_gravity.current_dir),
		"gravity_charges": _gravity.charges,
		"gravity_max": _gravity.max_charges,
		"lever_uses_left": _lever_uses_left,
		"table_yaw": _board_visual.get_table_yaw(),
		"shards": _shards.snapshot_state(),
	}


func _push_undo(before_snapshot: Dictionary) -> void:
	if before_snapshot.is_empty():
		return
	var after_snapshot := _capture_undo_snapshot()
	if after_snapshot.is_empty():
		return
	_undo_redo.create_action("Turn")
	_undo_redo.add_do_method(_restore_undo_snapshot.bind(after_snapshot))
	_undo_redo.add_undo_method(_restore_undo_snapshot.bind(before_snapshot))
	_undo_redo.commit_action(false)
	_can_undo = _undo_redo.has_undo()
	_hud.update_undo_enabled(_can_undo)


func _request_undo() -> void:
	if not _can_player_act() or not _can_undo:
		return
	if not _undo_redo.has_undo():
		return
	_undo_redo.undo()
	_can_undo = _undo_redo.has_undo()
	_hud.update_undo_enabled(_can_undo)
	_sfx.play(&"undo")


func _restore_undo_snapshot(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	_is_resolving = false
	_modal_open = false
	_close_all_modals_silent()
	var run_data: Dictionary = snapshot.get("run", {})
	if not _run_manager.restore_snapshot(run_data):
		return
	_run_state = _run_manager.get_run_state()
	if _run_state == null:
		return
	_gravity.set_resolving(false)
	_gravity.force_direction(_direction_from_value(int(snapshot.get("gravity_dir", 0))))
	_gravity.max_charges = int(snapshot.get("gravity_max", _run_state.max_gravity_charges))
	_gravity.charges = int(snapshot.get("gravity_charges", _run_state.gravity_charges))
	var grid_data: Dictionary = snapshot.get("grid", {})
	_grid.restore_state(grid_data)
	if _shards != null:
		var shard_data: Dictionary = snapshot.get("shards", {})
		_shards.restore_state(shard_data)
	_mutations.recompute_from_ids(_run_state.deck)
	_timer_remaining = turn_timer_seconds
	_clear_selection()
	_board_visual.set_table_yaw(float(snapshot.get("table_yaw", 0.0)))
	_board_visual.refresh_status_markers()
	_refresh_all_hud()
	_update_input_state()


func _close_all_modals_silent() -> void:
	if _reward_screen != null:
		_reward_screen.hide_screen()
	if _death_screen != null:
		_death_screen.hide_screen()
	if _journal_screen != null:
		_journal_screen.hide_screen()
	if _shop_screen != null:
		_shop_screen.hide_screen()
	if _event_screen != null:
		_event_screen.hide_screen()
	if _tutorial_screen != null:
		_tutorial_screen.hide_screen()


func _can_player_act() -> bool:
	if _grid == null or _gravity == null:
		return false
	if _is_resolving or _modal_open:
		return false
	return _run_manager.get_run_state() != null and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE


func _can_use_shards() -> bool:
	return _can_player_act() and _shards != null


func _can_time_tick() -> bool:
	if _is_resolving or _modal_open:
		return false
	if _run_manager.get_run_state() == null:
		return false
	return _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE


func _set_resolving(value: bool) -> void:
	_is_resolving = value
	if _gravity != null:
		_gravity.set_resolving(value)
	if value:
		_clear_selection()
	_refresh_gravity_hud()
	_refresh_shards_hud()
	_update_input_state()


func _update_input_state() -> void:
	var can_act := _can_player_act()
	if _board_input != null:
		_board_input.set_enabled(can_act)
	if _hud != null:
		_hud.update_undo_enabled(_can_undo and not _is_resolving and not _modal_open and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE)
	_refresh_shards_hud()


func _select_cell(cell: Vector2i) -> void:
	_selected_cell = cell
	_board_visual.set_selected_cell(cell, true)


func _clear_selection() -> void:
	if _selected_cell == INVALID_CELL and _board_visual == null:
		return
	_selected_cell = INVALID_CELL
	if _board_visual != null:
		_board_visual.set_selected_cell(INVALID_CELL, false)


func _are_adjacent(first: Vector2i, second: Vector2i) -> bool:
	return absi(first.x - second.x) + absi(first.y - second.y) == 1


func _handle_turn_timeout() -> void:
	if not _can_time_tick():
		return
	_timer_remaining = turn_timer_seconds
	var damage: int = _run_manager.apply_timeout_damage()
	if damage > 0:
		_hud.show_message("ВРЕМЯ ВЫШЛО! -%d HP" % damage)
		_fx.show_banner("ВРЕМЯ ВЫШЛО!", Color(1.0, 0.3, 0.35, 1.0))
		_screen_fx.pulse_flash(Color(1.0, 0.15, 0.3, 1.0), 0.22, 0.28)
		_screen_fx.pulse_aberration(0.006, 0.3)
		_camera_rig.shake(0.22, 0.26)
		_sfx.play(&"damage")
	_run_state = _run_manager.get_run_state()
	_refresh_all_hud()
	_update_input_state()


func _sync_gravity_from_state() -> void:
	if _gravity == null or _run_state == null:
		return
	_gravity.max_charges = maxi(_run_state.max_gravity_charges, 0)
	_gravity.charges = clampi(_run_state.gravity_charges, 0, _gravity.max_charges)


func _sync_state_from_gravity() -> void:
	if _gravity == null or _run_state == null:
		return
	_run_state.gravity_charges = clampi(_gravity.charges, 0, _run_state.max_gravity_charges)


func _refresh_all_hud() -> void:
	_refresh_run_hud()
	_refresh_gravity_hud()
	_refresh_shards_hud()
	_refresh_relics_hud()
	if _hud != null:
		_hud.update_undo_enabled(_can_undo and not _is_resolving and not _modal_open and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE)


func _refresh_run_hud() -> void:
	if _run_state == null or _floor_data == null:
		return
	_hud.update_run(
		_run_state,
		_floor_data.floor_number,
		_run_manager.max_floors,
		_floor_type_label(_floor_data.floor_type)
	)
	_hud.update_score(_run_manager.get_floor_score(), _run_manager.get_target_score())
	_hud.update_turns(_run_manager.get_turns_used(), _run_manager.get_turn_limit())
	_refresh_floor_rules_hud()


func _refresh_gravity_hud() -> void:
	if _gravity == null:
		return
	var state: RunState = _run_manager.get_run_state()
	if state == null:
		return
	_sync_gravity_from_state()
	var free_rotations := state.free_rotations_remaining if RelicEffects.has_free_rotation(state) else 0
	_hud.update_gravity(
		_gravity.current_dir,
		_gravity.charges,
		state.max_gravity_charges,
		_is_resolving,
		free_rotations,
		_lever_uses_left,
		_lever_uses_max
	)


func _refresh_shards_hud() -> void:
	if _shards == null:
		return
	var available: Array[Dictionary] = []
	for shard in _shards.available_shards:
		available.append({
			"id": shard.id,
			"name": shard.display_name,
			"description": shard.description,
			"turns": shard.duration_turns,
		})
	var active: Array[Dictionary] = []
	for active_shard in _shards.active_shards:
		active.append({
			"name": active_shard.shard.display_name,
			"remaining": active_shard.remaining_turns,
		})
	_hud.update_shards(available, active, _can_use_shards())


func _refresh_relics_hud() -> void:
	if _run_state == null:
		return
	_hud.update_deck(_run_state.deck, _run_state.relic_ids)


func _refresh_floor_rules_hud() -> void:
	if _floor_data == null:
		return
	_hud.update_floor_rules(_floor_data.modifiers, _color_goal_progress, _color_goal_target)


func _floor_type_label(floor_type: FloorData.FloorType) -> String:
	match floor_type:
		FloorData.FloorType.ELITE:
			return "ЭЛИТА"
		FloorData.FloorType.BOSS:
			return "БОСС"
		FloorData.FloorType.SHOP:
			return "ЛАВКА"
		FloorData.FloorType.EVENT:
			return "СОБЫТИЕ"
	return "ОБЫЧНЫЙ"


func _load_shard_catalog() -> void:
	for path in RuleShardManager.DEFAULT_SHARD_PATHS:
		var resource: Resource = load(path)
		if resource is RuleShardResource:
			var shard: RuleShardResource = resource
			_shard_catalog[shard.id] = shard


func _direction_from_value(value: int) -> GravityController.Direction:
	match posmod(value, 4):
		0:
			return GravityController.Direction.DOWN
		1:
			return GravityController.Direction.RIGHT
		2:
			return GravityController.Direction.UP
		3:
			return GravityController.Direction.LEFT
	return GravityController.Direction.DOWN


func _diff_grid_since(previous_rows: Array[PackedInt32Array]) -> Dictionary:
	var cleared: Array[Vector2i] = []
	var cleared_types: Array[int] = []
	var spawned: Array[Vector2i] = []
	var changed: Array[Vector2i] = []
	var changed_types: Array[int] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			var before := int(previous_rows[y][x])
			var now := _grid.get_piece(cell)
			if before != GridManager.EMPTY and now == GridManager.EMPTY:
				cleared.append(cell)
				cleared_types.append(before)
			elif before == GridManager.EMPTY and now != GridManager.EMPTY:
				spawned.append(cell)
			elif before != GridManager.EMPTY and now != GridManager.EMPTY and before != now:
				changed.append(cell)
				changed_types.append(now)
	return {
		"cleared_cells": cleared,
		"cleared_types": cleared_types,
		"spawned_cells": spawned,
		"changed_cells": changed,
		"changed_types": changed_types,
	}


func _apply_visual_diff(diff: Dictionary) -> void:
	var changed_cells: Array[Vector2i] = diff["changed_cells"]
	var changed_types: Array[int] = diff["changed_types"]
	for index in changed_cells.size():
		_board_visual.update_piece_type(changed_cells[index], changed_types[index])


func _ensure_playable_board() -> void:
	if _grid == null or _run_state == null:
		return
	if not PuzzleStateValidator.is_soft_locked(_grid):
		return
	var replacement := _generate_playable_grid(Vector2i(_grid.width, _grid.height))
	if replacement == null:
		return
	_grid.from_rows(replacement.to_rows())
	_hud.show_message("Ходов нет - поле перемешано")
	_fx.show_banner("ПЕРЕМЕШАЛИ!", Color(0.35, 1.0, 0.45, 1.0))
	_screen_fx.pulse_warp(0.55, 0.45)
	_camera_rig.shake(0.18, 0.22)


func _generate_playable_grid(size: Vector2i) -> GridManager:
	var gravity_vector := GravityController.vector_for_direction(GravityController.Direction.DOWN)
	for attempt in 64:
		var candidate := GridManager.new(size)
		_logic.refill(candidate)
		_logic.resolve_cascades(candidate, gravity_vector)
		if PuzzleStateValidator.has_valid_move(candidate):
			return candidate
	return null


func _play_lever_fx() -> void:
	var yellow := Color(1.0, 0.93, 0.16, 1.0)
	var pink := Color(1.0, 0.16, 0.9, 1.0)
	_fx.show_banner("РЫЧАГ!", yellow)
	_fx.float_text_at_world(Vector3(-1.8, 0.9, 2.4), "КРУТИ!", pink, 24, 0.75, 60.0)
	_fx.float_text_at_world(Vector3(1.8, 0.9, 2.4), "ДАВАЙ!", yellow, 24, 0.75, 60.0)
	_fx.spawn_ring(Vector3(0.0, 0.6, 0.0), yellow, 2.6, 0.46)
	_fx.spawn_burst(Vector3(0.0, 0.7, 0.0), yellow, 1.4)
	_fx.spawn_burst(Vector3(0.0, 0.7, 0.0), pink, 1.2)
	_screen_fx.pulse_flash(yellow, 0.24, 0.32)
	_screen_fx.pulse_aberration(0.007, 0.36)
	_screen_fx.pulse_warp(0.75, 0.5)
	_camera_rig.shake(0.2, 0.24)


func _play_sweep_fx(cells: Array[Vector2i], piece_types: Array[int]) -> void:
	if cells.is_empty():
		return
	var center := Vector3.ZERO
	for index in cells.size():
		var world_position := _board_visual.cell_to_world_global(cells[index])
		center += world_position
		if piece_types[index] == GridManager.EMPTY:
			continue
		var color := PieceVisual.color_for(piece_types[index])
		_fx.spawn_burst(world_position + Vector3.UP * 0.2, color, 1.0)
		_fx.spawn_burst(world_position + Vector3.UP * 0.2, Color(1.0, 0.92, 0.25, 1.0), 0.45)
		_fx.spawn_burst(world_position + Vector3.UP * 0.2, Color(1.0, 1.0, 1.0, 1.0), 0.2)
	center /= float(cells.size())
	var pink := Color(1.0, 0.25, 0.9, 1.0)
	_fx.float_text_at_world(Vector3(center.x, 1.0, center.z), "СДУЛО!", pink, 32, 0.78, 60.0)
	_fx.spawn_ring(Vector3(center.x, 0.5, center.z), pink, 1.5, 0.34)
	_fx.spawn_ring(Vector3(center.x, 0.5, center.z), Color(1.0, 0.84, 0.35, 1.0), 2.1, 0.42)
	_camera_rig.shake(0.26, 0.3)
	_screen_fx.pulse_flash(pink, 0.22, 0.26)
	_screen_fx.pulse_aberration(0.007, 0.32)
	_screen_fx.pulse_warp(0.5, 0.38)


func _play_miss_fx(from: Vector2i, to: Vector2i) -> void:
	var from_world := _board_visual.cell_to_world_global(from)
	var to_world := _board_visual.cell_to_world_global(to)
	var midpoint := (from_world + to_world) * 0.5
	midpoint.y = 0.95
	_fx.float_text_at_world(midpoint, "МИМО!", Color(1.0, 0.94, 0.9, 1.0), 24, 0.62, 38.0)
	_camera_rig.shake(0.07, 0.12)


func _play_match_clear_fx(
	matches: Array[MatchThreeLogic.MatchGroup],
	cascade_depth: int
) -> void:
	var total_cells := 0
	var rare_cleared := false
	for match_group in matches:
		total_cells += match_group.cells.size()
		var color := PieceVisual.color_for(match_group.piece_type)
		var center := Vector3.ZERO
		for cell in match_group.cells:
			center += _board_visual.cell_to_world_global(cell)
		center /= float(match_group.cells.size())
		center.y += 0.85
		var font_size := 32
		if match_group.tier != MatchThreeLogic.Tier.BASE:
			font_size = 40
		_fx.float_text_at_world(center, _match_popup_text(match_group), color, font_size, 0.82, 84.0)
		var ring_scale := 1.0
		if match_group.tier == MatchThreeLogic.Tier.ENHANCED:
			ring_scale = 1.3
		elif match_group.tier == MatchThreeLogic.Tier.RARE:
			ring_scale = 1.65
			rare_cleared = true
		_fx.spawn_ring(center, color, ring_scale, 0.34)
		for cell in match_group.cells:
			var burst_center := _board_visual.cell_to_world_global(cell)
			burst_center.y += 0.2
			_fx.spawn_burst(burst_center, color, 0.82)
			_fx.spawn_burst(burst_center, Color(1.0, 0.92, 0.25, 1.0), 0.34)
	_camera_rig.shake(0.14 + 0.07 * float(cascade_depth) + 0.012 * float(total_cells), 0.22 + 0.04 * float(cascade_depth))
	_camera_rig.play_zoom_punch(0.16 + 0.06 * float(cascade_depth), 0.25)
	_screen_fx.pulse_aberration(0.004 + 0.0025 * float(cascade_depth), 0.28)
	_screen_fx.pulse_flash(Color(1.0, 0.92, 0.3, 1.0), 0.08 + 0.035 * float(cascade_depth), 0.2)
	if rare_cleared:
		_screen_fx.pulse_flash(Color(1.0, 0.25, 0.9, 1.0), 0.22, 0.28)
		_screen_fx.pulse_warp(0.55, 0.42)
	if cascade_depth >= 2:
		_fx.show_banner("КАСКАД x%d" % cascade_depth, Color(1.0, 0.3, 0.95, 1.0))
		_screen_fx.pulse_flash(Color(1.0, 0.25, 0.9, 1.0), 0.2, 0.26)
		_screen_fx.pulse_warp(0.6, 0.4)


func _play_extra_clear_fx(diff: Dictionary) -> void:
	var cleared: Array[Vector2i] = diff["cleared_cells"]
	var cleared_types: Array[int] = diff["cleared_types"]
	for index in cleared.size():
		var cell := cleared[index]
		var color := PieceVisual.color_for(cleared_types[index])
		var center := _board_visual.cell_to_world_global(cell)
		center.y += 0.25
		_fx.spawn_burst(center, color, 0.9)


func _match_popup_text(match_group: MatchThreeLogic.MatchGroup) -> String:
	var points := _base_match_score(match_group)
	match match_group.tier:
		MatchThreeLogic.Tier.ENHANCED:
			return "ЖИРНО! +%d" % points
		MatchThreeLogic.Tier.RARE:
			return "ЛЕГЕНДА! +%d" % points
	return "ЧПОК! +%d" % points
