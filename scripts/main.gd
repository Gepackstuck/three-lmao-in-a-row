class_name Main
extends Node3D

const RunManagerScript := preload("res://scripts/run/run_manager.gd")
const LeverVisualScript := preload("res://scripts/presentation/lever_visual_3d.gd")
const MachineCabinetScript := preload("res://scripts/presentation/machine_cabinet.gd")
const INVALID_CELL := Vector2i(-1, -1)
const MAX_CASCADE_STEPS := 128
const BASE_LEVER_USES_PER_FLOOR := 1
const MAX_LEVER_USES_PER_FLOOR := 3
const UNDO_USES_PER_RUN := 2
const CLEANUP_REMOVE_BASE_PRICE := 12
const CLEANUP_MERGE_BASE_PRICE := 10
const MAX_PINNED_SHOP_OFFERS := 2
@export var start_seed: int = -1
@export var turn_timer_seconds: float = 15.0

@onready var _world_env: WorldEnvironment = $WorldEnvironment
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
var _music: MusicDirector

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
var _undo_uses_left := 0
var _shop_offers: Array[RewardOffer] = []
var _pinned_shop_offers: Array[RewardOffer] = []
var _shop_reroll_count := 0
var _reward_table := RewardTable.new()
var _sky_material: ShaderMaterial
var _pointer_parallax := Vector2.ZERO
var _floor_banned_color := -1
var _floor_min_group_size := 3
var _floor_weak_group_scale := 0.0
var _floor_boss_mechanic: StringName = &""
var _floor_boss_param := 0
var _lever_uses_left := 0
var _lever_uses_max := 0
var _floor_cascade_bonus := 0
var _floor_start_frozen_count := 0
var _shop_free_rerolls_left := 0
var _floor_turn_damage := 0
var _color_goal_color := -1
var _color_goal_target := 0
var _color_goal_progress := 0
var _color_goal_rewarded := false
var _run_manager
var _meta
var _workshop_screen: WorkshopScreen
var _settings_screen: SettingsScreen
var _main_menu: MainMenuScreen
var _leaderboard_screen: LeaderboardScreen
var _progress_screen: ProgressScreen
var _collection_screen: CollectionScreen
var _route_screen: RouteScreen
var _upgrade_screen: UpgradePickScreen
var _puzzle_screen: PuzzleScreen
var _new_run_screen: NewRunScreen
var _transition_fx: TransitionFx
var _menu_open := false
var _preview_active := false
var _last_drag_trail_ms := 0
var _turn_score_before := 0
var _turn_cascade_depth := 0
var _turn_score_groups: Array[Dictionary] = []
var _turn_combo_hits := 0
var _turn_combo_colors: Dictionary = {}
var _dilemma_active := false
var _dilemma_choices: Array[Dictionary] = []
var _pending_swap_active := false
var _pending_swap_from := INVALID_CELL
var _pending_swap_to := INVALID_CELL
var _pending_preview: Dictionary = {}
var _swap_confirm_block_code := 0
var _fast_resolving := false
var _gravity_lever


func _setup_input_actions() -> void:
	_register_action(&"game_confirm", [KEY_SPACE, KEY_ENTER], [JOY_BUTTON_A])
	_register_action(&"game_cancel", [KEY_ESCAPE], [JOY_BUTTON_B])
	_register_action(&"game_undo", [KEY_Z], [JOY_BUTTON_Y])
	_register_action(&"game_lever", [KEY_Q], [JOY_BUTTON_X])
	_register_action(&"game_tutorial", [KEY_H], [JOY_BUTTON_BACK])
	_register_action(&"game_workshop", [KEY_M], [])
	_register_action(&"game_fullscreen", [KEY_F11], [])
	_register_action(&"game_sound", [KEY_F2], [])
	_register_action(&"game_menu", [], [JOY_BUTTON_START])


func _register_action(action: StringName, keycodes: Array[int], joy_buttons: Array[int]) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	for keycode in keycodes:
		var key_event := InputEventKey.new()
		key_event.physical_keycode = keycode
		InputMap.action_add_event(action, key_event)
	for button in joy_buttons:
		var joy_event := InputEventJoypadButton.new()
		joy_event.button_index = button
		InputMap.action_add_event(action, joy_event)


func _ready() -> void:
	DisplayServer.window_set_title("КАСКАД: ПЕРЕГРЕВ")
	_setup_input_actions()
	_run_manager = get_node("/root/RunManager")
	_meta = get_node("/root/MetaProgression")
	_workshop_screen = WorkshopScreen.new()
	_workshop_screen.name = "WorkshopScreen"
	add_child(_workshop_screen)
	_workshop_screen.buy_requested.connect(_on_workshop_buy_requested)
	_workshop_screen.cosmetic_buy_requested.connect(_on_workshop_cosmetic_buy_requested)
	_workshop_screen.cosmetic_equip_requested.connect(_on_workshop_cosmetic_equip_requested)
	_workshop_screen.ascension_changed.connect(_on_workshop_ascension_changed)
	_workshop_screen.sound_toggled.connect(_on_workshop_sound_toggled)
	_workshop_screen.closed.connect(_on_workshop_closed)
	_music = MusicDirector.new()
	_music.name = "MusicDirector"
	add_child(_music)
	_settings_screen = SettingsScreen.new()
	_settings_screen.name = "SettingsScreen"
	add_child(_settings_screen)
	_settings_screen.setting_changed.connect(_on_setting_changed)
	_settings_screen.sound_toggled.connect(_on_settings_sound_toggled)
	_settings_screen.fullscreen_toggled.connect(_on_settings_fullscreen_toggled)
	_settings_screen.closed.connect(_on_settings_closed)
	_main_menu = MainMenuScreen.new()
	_main_menu.name = "MainMenuScreen"
	add_child(_main_menu)
	_leaderboard_screen = LeaderboardScreen.new()
	_leaderboard_screen.name = "LeaderboardScreen"
	add_child(_leaderboard_screen)
	_progress_screen = ProgressScreen.new()
	_progress_screen.name = "ProgressScreen"
	add_child(_progress_screen)
	_progress_screen.collection_requested.connect(_open_collection)
	_collection_screen = CollectionScreen.new()
	_collection_screen.name = "CollectionScreen"
	add_child(_collection_screen)
	_collection_screen.closed.connect(_on_collection_closed)
	_route_screen = RouteScreen.new()
	_route_screen.name = "RouteScreen"
	add_child(_route_screen)
	_upgrade_screen = UpgradePickScreen.new()
	_upgrade_screen.name = "UpgradePickScreen"
	add_child(_upgrade_screen)
	_puzzle_screen = PuzzleScreen.new()
	_puzzle_screen.name = "PuzzleScreen"
	add_child(_puzzle_screen)
	_new_run_screen = NewRunScreen.new()
	_new_run_screen.name = "NewRunScreen"
	add_child(_new_run_screen)
	_new_run_screen.start_requested.connect(_on_new_run_started)
	_new_run_screen.daily_requested.connect(_on_new_run_daily_requested)
	_new_run_screen.weekly_requested.connect(_on_new_run_weekly_requested)
	_new_run_screen.back_requested.connect(_on_new_run_back_requested)
	_transition_fx = TransitionFx.new()
	_transition_fx.name = "TransitionFx"
	add_child(_transition_fx)
	var machine_cabinet: Node3D = MachineCabinetScript.new()
	machine_cabinet.name = "ArcadeCabinet"
	add_child(machine_cabinet)
	_gravity_lever = LeverVisualScript.new()
	_gravity_lever.name = "GravityLever"
	_gravity_lever.call("configure", _camera_rig.camera)
	add_child(_gravity_lever)
	_gravity_lever.connect("pull_requested", _on_rotate_gravity_requested)
	_undo_redo = UndoRedo.new()
	_undo_redo.clear_history()
	if _world_env != null and _world_env.environment != null and _world_env.environment.sky != null:
		var sky_material := _world_env.environment.sky.sky_material
		if sky_material is ShaderMaterial:
			_sky_material = sky_material
	_load_shard_catalog()
	_fx.bind(_camera_rig.camera)
	_connect_signals()
	_apply_settings()
	_apply_cosmetics()
	_update_music_state()
	_preview_active = true
	_menu_open = true
	_modal_open = true
	_start_new_run()
	_preview_active = true
	_open_main_menu()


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
	if _sky_material == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var mouse_position := get_viewport().get_mouse_position()
	var pointer := Vector2(
		clampf((mouse_position.x / viewport_size.x) * 2.0 - 1.0, -1.0, 1.0),
		clampf((mouse_position.y / viewport_size.y) * 2.0 - 1.0, -1.0, 1.0)
	)
	_pointer_parallax = _pointer_parallax.lerp(pointer, clampf(delta * 3.5, 0.0, 1.0))
	_sky_material.set_shader_parameter(&"mouse_parallax", _pointer_parallax)


func _event_confirm_code(event: InputEvent) -> int:
	if event is InputEventKey:
		if event.physical_keycode != 0:
			return int(event.physical_keycode)
		return int(event.keycode)
	if event is InputEventJoypadButton:
		return -int(event.button_index) - 1
	return 0


func _held_confirm_code() -> int:
	if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_SPACE):
		return int(KEY_SPACE)
	if Input.is_physical_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_ENTER):
		return int(KEY_ENTER)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_A):
		return -int(JOY_BUTTON_A) - 1
	return 0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_RIGHT \
				and _pending_swap_active:
			_cancel_pending_swap()
		return
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	var confirm_code := _event_confirm_code(event)
	if event.is_action(&"game_confirm") and event is InputEventKey and event.echo:
		return
	if event.is_action_released(&"game_confirm"):
		if _swap_confirm_block_code == confirm_code:
			_swap_confirm_block_code = 0
		return
	if event.is_action_pressed(&"game_confirm"):
		if _pending_swap_active:
			if _swap_confirm_block_code != 0 and _swap_confirm_block_code == confirm_code:
				return
			_swap_confirm_block_code = 0
			_confirm_pending_swap()
			return
		if _is_resolving:
			_fast_resolving = true
			_swap_confirm_block_code = confirm_code
			return
	if event.is_action_pressed(&"game_cancel"):
		_handle_escape()
		return
	if event.is_action_pressed(&"game_undo"):
		_request_undo()
		return
	if event.is_action_pressed(&"game_lever"):
		_on_rotate_gravity_requested()
		return
	if event.is_action_pressed(&"game_menu"):
		if _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE and not _menu_open:
			_open_main_menu()
		return
	if event.is_action_pressed(&"game_tutorial"):
		if _tutorial_screen.is_open():
			_tutorial_screen.close()
		else:
			_open_tutorial()
		return
	if event.is_action_pressed(&"game_workshop"):
		if _workshop_screen.visible:
			_on_workshop_closed()
			_workshop_screen.hide_screen()
		else:
			_open_workshop()
		return
	if event.is_action_pressed(&"game_fullscreen"):
		_toggle_fullscreen()
		return
	if event.is_action_pressed(&"game_sound"):
		_toggle_sound_mute()
		_hud.show_message("ЗВУК: ВЫКЛ" if _sfx.is_muted() else "ЗВУК: ВКЛ")
		_refresh_menu_if_visible()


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
	_hud.workshop_requested.connect(_open_workshop)
	_hud.menu_requested.connect(_on_hud_menu_pressed)
	_hud.confirm_move_requested.connect(_confirm_pending_swap)
	_hud.cancel_move_requested.connect(_cancel_pending_swap)
	_death_screen.workshop_requested.connect(_open_workshop)
	_death_screen.daily_requested.connect(_on_daily_requested)
	_death_screen.continue_endless_requested.connect(_on_continue_endless_requested)
	_death_screen.menu_requested.connect(_on_death_menu_requested)
	_main_menu.new_run_requested.connect(_on_menu_new_run)
	_main_menu.continue_requested.connect(_on_menu_continue)
	_main_menu.daily_requested.connect(_on_menu_daily)
	_main_menu.puzzle_requested.connect(_open_puzzle_screen)
	_main_menu.leaderboard_requested.connect(_open_leaderboard)
	_main_menu.progress_requested.connect(_open_progress)
	_main_menu.workshop_requested.connect(_open_workshop)
	_main_menu.tutorial_requested.connect(_on_menu_tutorial)
	_main_menu.settings_requested.connect(_open_settings)
	_main_menu.ascension_changed.connect(_on_menu_ascension_changed)
	_main_menu.sound_toggled.connect(_on_menu_sound_toggled)
	_main_menu.quit_requested.connect(_on_menu_quit)
	_leaderboard_screen.closed.connect(_on_leaderboard_closed)
	_progress_screen.closed.connect(_on_progress_closed)
	_tutorial_screen.closed.connect(_on_tutorial_closed)
	_board_input.cell_clicked.connect(_on_cell_clicked)
	_board_input.swap_requested.connect(_on_swap_requested)
	_board_input.drag_started.connect(_on_drag_started)
	_board_input.drag_moved.connect(_on_drag_moved)
	_board_input.drag_cancelled.connect(_on_drag_cancelled)
	_board_input.hover_changed.connect(_on_hover_changed)
	_board_visual.drag_target_changed.connect(_on_drag_target_changed)
	_reward_screen.reward_chosen.connect(_on_reward_chosen)
	_route_screen.route_chosen.connect(_on_route_chosen)
	_upgrade_screen.card_chosen.connect(_on_upgrade_card_chosen)
	_puzzle_screen.puzzle_chosen.connect(_on_puzzle_chosen)
	_puzzle_screen.closed.connect(_on_puzzle_closed)
	_death_screen.restart_requested.connect(_on_restart_requested)
	_journal_screen.closed.connect(_on_journal_closed)
	_shop_screen.buy_requested.connect(_on_shop_buy_requested)
	_shop_screen.reroll_requested.connect(_on_shop_reroll_requested)
	_shop_screen.continue_requested.connect(_on_shop_continue_requested)
	_shop_screen.card_remove_requested.connect(_on_shop_card_remove_requested)
	_shop_screen.card_merge_requested.connect(_on_shop_card_merge_requested)
	_shop_screen.card_sell_requested.connect(_on_shop_card_sell_requested)
	_shop_screen.card_move_requested.connect(_on_shop_card_move_requested)
	_shop_screen.offer_pin_requested.connect(_on_shop_offer_pin_requested)
	_event_screen.event_choice.connect(_on_event_choice)


func _toggle_sound_mute() -> void:
	_sfx.set_muted(not _sfx.is_muted())
	if _music != null:
		_music.set_muted(_sfx.is_muted())


func _update_music_state() -> void:
	if _music == null:
		return
	if _menu_open or _death_screen == null or _death_screen.visible or _floor_data == null:
		_music.set_state("menu")
		return
	if _floor_data.floor_type == FloorData.FloorType.BOSS:
		_music.set_state("boss")
		return
	if _run_manager != null and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE \
			and _run_manager.get_turn_limit() - _run_manager.get_turns_used() <= 1:
		_music.set_state("tension")
		return
	_music.set_state("floor")


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _pack_grid_state(state: Dictionary) -> Dictionary:
	var rows: Array = []
	var raw_rows_value: Variant = state.get("rows", [])
	if raw_rows_value is Array:
		var raw_rows: Array = raw_rows_value
		for row_value in raw_rows:
			if row_value is PackedInt32Array:
				var packed_row: PackedInt32Array = row_value
				var row_values: Array[int] = []
				for value in packed_row:
					row_values.append(int(value))
				rows.append(row_values)
			elif row_value is Array:
				var plain_row: Array = row_value
				var row_values: Array[int] = []
				for value in plain_row:
					row_values.append(int(value))
				rows.append(row_values)
	var frozen: Array = _pack_status_cells(state.get("frozen", {}))
	var blocked: Array = _pack_status_cells(state.get("blocked", {}))
	var special_cells: Array = []
	var raw_specials: Variant = state.get("special_cells", {})
	if raw_specials is Dictionary:
		var special_data: Dictionary = raw_specials
		for cell_key in special_data.keys():
			if cell_key is Vector2i:
				var cell: Vector2i = cell_key
				special_cells.append([cell.x, cell.y, str(special_data[cell])])
	return {
		"rows": rows,
		"frozen": frozen,
		"blocked": blocked,
		"special_cells": special_cells,
	}


func _pack_status_cells(raw: Variant) -> Array:
	var cells: Array = []
	if raw is Dictionary:
		var status_cells: Dictionary = raw
		for cell_key in status_cells.keys():
			if cell_key is Vector2i:
				var cell: Vector2i = cell_key
				cells.append([cell.x, cell.y, int(status_cells[cell_key])])
	return cells


func _unpack_grid_state(saved: Dictionary) -> Dictionary:
	var rows: Array[PackedInt32Array] = []
	var raw_rows_value: Variant = saved.get("rows", [])
	if raw_rows_value is Array:
		var raw_rows: Array = raw_rows_value
		for row_value in raw_rows:
			var packed_row := PackedInt32Array()
			if row_value is Array:
				var raw_row: Array = row_value
				for value in raw_row:
					packed_row.append(int(value))
			rows.append(packed_row)
	var frozen: Dictionary = _unpack_status_cells(saved.get("frozen", []))
	var blocked: Dictionary = _unpack_status_cells(saved.get("blocked", []))
	var special_cells: Dictionary = {}
	var raw_specials: Variant = saved.get("special_cells", [])
	if raw_specials is Array:
		var special_list: Array = raw_specials
		for entry_value in special_list:
			if not entry_value is Array:
				continue
			var entry: Array = entry_value
			if entry.size() < 3:
				continue
			var cell := Vector2i(int(entry[0]), int(entry[1]))
			special_cells[cell] = StringName(str(entry[2]))
	return {
		"rows": rows,
		"frozen": frozen,
		"blocked": blocked,
		"special_cells": special_cells,
	}


func _unpack_status_cells(raw: Variant) -> Dictionary:
	var cells: Dictionary = {}
	if raw is Array:
		var raw_cells: Array = raw
		for entry_value in raw_cells:
			if not entry_value is Array:
				continue
			var entry: Array = entry_value
			if entry.size() < 3:
				continue
			var cell := Vector2i(int(entry[0]), int(entry[1]))
			cells[cell] = maxi(int(entry[2]), 1)
	return cells


func _shop_offers_to_dicts(offers: Array[RewardOffer]) -> Array:
	var result: Array = []
	for offer in offers:
		if offer != null:
			result.append(offer.to_dict())
	return result


func _shop_offers_from_variant(raw: Variant) -> Array[RewardOffer]:
	var result: Array[RewardOffer] = []
	if raw is Array:
		var raw_offers: Array = raw
		for entry in raw_offers:
			if entry is Dictionary:
				var offer_data: Dictionary = entry
				result.append(RewardOffer.from_dict(offer_data))
	return result


func _has_saved_run() -> bool:
	return _meta != null and bool(_meta.has_saved_run())


func _clear_saved_run() -> void:
	if _meta != null and bool(_meta.has_saved_run()):
		_meta.clear_saved_run()


func _save_active_run() -> void:
	if _preview_active or _menu_open or _meta == null or _run_manager == null:
		return
	if _run_state == null or _floor_data == null or _grid == null or _gravity == null:
		return
	if _run_manager.get_phase() == RunManagerScript.RunPhase.RUN_OVER:
		return
	var data: Dictionary = _run_manager.capture_snapshot()
	if data.is_empty():
		return
	data["grid"] = _pack_grid_state(_grid.capture_state())
	data["gravity_dir"] = int(_gravity.current_dir)
	data["gravity_charges"] = _gravity.charges
	data["gravity_max"] = _gravity.max_charges
	data["lever_uses_left"] = _lever_uses_left
	data["lever_uses_max"] = _lever_uses_max
	data["floor_cascade_bonus"] = _floor_cascade_bonus
	data["floor_banned_color"] = _floor_banned_color
	data["floor_min_group_size"] = _floor_min_group_size
	data["floor_weak_group_scale"] = _floor_weak_group_scale
	data["floor_boss_mechanic"] = String(_floor_boss_mechanic)
	data["floor_boss_param"] = _floor_boss_param
	data["floor_start_frozen_count"] = _floor_start_frozen_count
	data["floor_turn_damage"] = _floor_turn_damage
	data["color_goal_color"] = _color_goal_color
	data["color_goal_target"] = _color_goal_target
	data["color_goal_progress"] = _color_goal_progress
	data["color_goal_rewarded"] = _color_goal_rewarded
	data["undo_uses_left"] = _undo_uses_left
	data["table_yaw"] = _board_visual.get_table_yaw()
	if _shards != null:
		data["shards"] = _shards.snapshot_state()
	data["shop_offers"] = _shop_offers_to_dicts(_shop_offers)
	data["pinned_shop_offers"] = _shop_offers_to_dicts(_pinned_shop_offers)
	data["shop_reroll_count"] = _shop_reroll_count
	data["shop_free_rerolls_left"] = _shop_free_rerolls_left
	_meta.store_saved_run(data)


func _on_menu_continue() -> void:
	if not _has_active_run() and _has_saved_run():
		if _load_saved_run():
			_sfx.play(&"swap")
			return
	_dismiss_main_menu()
	_modal_open = false
	_update_input_state()
	_sfx.play(&"swap")
	if _run_manager.get_run_state() != null:
		if _floor_data != null and _floor_data.floor_number == 1 and not bool(_meta.tutorial_seen):
			_open_tutorial()


func _load_saved_run() -> bool:
	if _meta == null or not _has_saved_run():
		return false
	var data: Dictionary = _meta.get_saved_run()
	if not _run_manager.restore_saved_run(data):
		return false
	_preview_active = false
	_menu_open = false
	_modal_open = false
	_cancel_pending_swap(false)
	_run_state = _run_manager.get_run_state()
	_floor_data = _run_manager.get_current_floor()
	if _run_state == null or _floor_data == null:
		return false
	_close_all_modals_silent()
	_mutations = DeckMutationManager.new()
	_mutations.configure(_meta.get_discovered_mutations(), _meta.get_mutation_observations())
	_mutations.recompute_from_ids(_run_state.deck)
	_event_rng = EventRNG.new(_run_state.run_seed, _floor_data.floor_number)
	_logic = MatchThreeLogic.new(_event_rng.get_rng())
	_grid = _floor_data.create_grid()
	var grid_value: Variant = data.get("grid", {})
	if grid_value is Dictionary:
		var grid_state: Dictionary = grid_value
		_grid.restore_state(_unpack_grid_state(grid_state))
	_floor_cascade_bonus = int(data.get("floor_cascade_bonus", 0))
	_floor_banned_color = int(data.get("floor_banned_color", -1))
	_floor_min_group_size = int(data.get("floor_min_group_size", MatchThreeLogic.MIN_MATCH_LENGTH))
	_floor_weak_group_scale = float(data.get("floor_weak_group_scale", 0.0))
	var boss_mechanic_text := str(data.get("floor_boss_mechanic", ""))
	_floor_boss_mechanic = StringName(boss_mechanic_text) if not boss_mechanic_text.is_empty() else &""
	_floor_boss_param = maxi(int(data.get("floor_boss_param", 0)), 0)
	_floor_start_frozen_count = int(data.get("floor_start_frozen_count", 0))
	_floor_turn_damage = int(data.get("floor_turn_damage", 0))
	_color_goal_color = int(data.get("color_goal_color", -1))
	_color_goal_target = int(data.get("color_goal_target", 0))
	_color_goal_progress = int(data.get("color_goal_progress", 0))
	_color_goal_rewarded = bool(data.get("color_goal_rewarded", false))
	_run_state.pending_route_turns += maxi(int(data.get("pending_route_turns", 0)), 0)
	_run_state.pending_route_free_levers += maxi(int(data.get("pending_route_cascade", 0)), 0)
	_lever_uses_max = int(data.get("lever_uses_max", BASE_LEVER_USES_PER_FLOOR))
	_lever_uses_left = clampi(int(data.get("lever_uses_left", _lever_uses_max)), 0, _lever_uses_max)
	_gravity = GravityController.new(maxi(_run_state.max_gravity_charges, 1))
	_gravity.force_direction(_direction_from_value(int(data.get("gravity_dir", 0))))
	_gravity.max_charges = maxi(int(data.get("gravity_max", _run_state.max_gravity_charges)), 1)
	_gravity.charges = clampi(int(data.get("gravity_charges", _run_state.gravity_charges)), 0, _gravity.max_charges)
	_shards = RuleShardManager.new(_grid, _gravity, _run_state, _event_rng)
	for shard_id in _run_state.shard_ids:
		if _shard_catalog.has(shard_id):
			var shard: RuleShardResource = _shard_catalog[shard_id]
			_shards.add_shard(shard)
	var shards_value: Variant = data.get("shards", {})
	if shards_value is Dictionary:
		var shard_data: Dictionary = shards_value
		_shards.restore_state(shard_data)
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
	_deck.banned_color = _floor_banned_color
	_deck.min_group_size = _floor_min_group_size
	_deck.weak_group_score_scale = _floor_weak_group_scale
	_board_visual.bind(_grid)
	_board_visual.set_floor_visual_state(
		_floor_banned_color,
		_floor_min_group_size,
		_color_goal_color,
		_color_goal_target,
		_color_goal_progress
	)
	_board_visual.set_table_yaw(float(data.get("table_yaw", BoardVisual.table_yaw_for_gravity(_gravity.current_dir))))
	_board_visual.refresh_status_markers()
	_board_input.configure(_camera_rig.camera, Vector2i(_grid.width, _grid.height), _board_visual)
	_board_input.cancel_pointer()
	_selected_cell = INVALID_CELL
	_is_resolving = false
	_gravity.set_resolving(false)
	_can_undo = false
	_undo_uses_left = clampi(int(data.get("undo_uses_left", UNDO_USES_PER_RUN)), 0, UNDO_USES_PER_RUN)
	_undo_redo.clear_history()
	_hud.update_undo_enabled(false, _undo_uses_left)
	_shop_offers = _shop_offers_from_variant(data.get("shop_offers", []))
	_pinned_shop_offers = _shop_offers_from_variant(data.get("pinned_shop_offers", []))
	_shop_reroll_count = maxi(int(data.get("shop_reroll_count", 0)), 0)
	_shop_free_rerolls_left = maxi(int(data.get("shop_free_rerolls_left", 0)), 0)
	_refresh_all_hud()
	_hud.reset_score_numbers()
	if _hud != null:
		_hud.visible = true
	_update_music_state()
	if _run_manager.get_phase() == RunManagerScript.RunPhase.REWARD_PICK:
		_modal_open = true
		if _run_manager.is_reward_chosen():
			if _floor_data != null and (_floor_data.floor_type == FloorData.FloorType.BOSS or _is_pre_boss_shop_floor()):
				if _shop_offers.is_empty() and not data.has("shop_offers"):
					_shop_offers = _build_shop_offers_for_reroll(_shop_reroll_count)
				_update_input_state()
				_refresh_shop_screen()
			else:
				_update_input_state()
				_open_route_screen()
		else:
			_update_input_state()
			if _floor_data != null and _floor_data.floor_type == FloorData.FloorType.BOSS:
				_show_reward_screen()
			elif _floor_data != null and _floor_data.floor_type == FloorData.FloorType.ELITE:
				_show_reward_screen()
			elif DilemmaCatalog.should_offer(_run_state.run_seed, _floor_data.floor_number):
				_show_dilemma()
			elif _is_pre_boss_shop_floor():
				_run_manager.mark_reward_skipped()
				_open_shop()
			else:
				_run_manager.mark_reward_skipped()
				_open_route_screen()
	else:
		_modal_open = false
		_update_input_state()
		if _floor_data.floor_number == 1 and not bool(_meta.tutorial_seen):
			_open_tutorial()
	if _run_state.pending_route_upgrades > 0:
		_open_upgrade_picker()
	return true


func _start_new_run(seed_override: int = -1, is_daily: bool = false, daily_date: String = "") -> void:
	var loadout: Dictionary = _meta.get_starting_loadout()
	var chosen_seed := start_seed if seed_override < 0 else seed_override
	if is_daily:
		var date_key := daily_date if not daily_date.is_empty() else str(_meta.get_daily_date_key())
		loadout["is_daily"] = true
		loadout["daily_date"] = date_key
		loadout["daily_modifier"] = GameModes.daily_modifier_for_date(date_key)
	_run_manager.start_run(chosen_seed, loadout)


func _on_run_started(state: RunState) -> void:
	_cancel_pending_swap(false)
	_pinned_shop_offers.clear()
	_run_state = state
	_mutations = DeckMutationManager.new()
	_mutations.configure(_meta.get_discovered_mutations(), _meta.get_mutation_observations())
	_mutations.recompute_from_ids(state.deck)
	_undo_redo.clear_history()
	_can_undo = false
	_undo_uses_left = UNDO_USES_PER_RUN
	_close_all_modals_silent()
	_hud.update_undo_enabled(false, _undo_uses_left)


func _apply_floor_modifiers(data: FloorData) -> void:
	var floor_free_rotation := false
	var lever_blocked := false
	_floor_cascade_bonus = 0
	_floor_start_frozen_count = 0
	_floor_turn_damage = 0
	_floor_banned_color = -1
	_floor_min_group_size = MatchThreeLogic.MIN_MATCH_LENGTH
	_floor_weak_group_scale = 0.0
	_floor_boss_mechanic = &""
	_floor_boss_param = 0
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
			FloorModifier.EffectType.START_FROZEN:
				_floor_start_frozen_count += maxi(modifier.effect_value, 1)
			FloorModifier.EffectType.BANE_COLOR:
				_floor_banned_color = modifier.color
			FloorModifier.EffectType.MIN_GROUP_FOUR:
				_floor_min_group_size = 4
				_floor_weak_group_scale = 0.75
			FloorModifier.EffectType.BLOCK_LEVER:
				lever_blocked = true
	if data.floor_type == FloorData.FloorType.BOSS:
		_floor_boss_mechanic = data.boss_mechanic
		_floor_boss_param = data.boss_param
		match _floor_boss_mechanic:
			BossCatalog.MECHANIC_BAN_COLOR:
				if data.boss_color >= 0:
					_floor_banned_color = data.boss_color
			BossCatalog.MECHANIC_FREEZE_ROW:
				_apply_freeze_row(data.boss_param, 2)
			BossCatalog.MECHANIC_FREEZE_CELLS:
				_apply_start_frozen_cells(maxi(data.boss_param, 1))
			BossCatalog.MECHANIC_MIN_GROUP_FOUR:
				_floor_min_group_size = 4
				_floor_weak_group_scale = 0.5
			BossCatalog.MECHANIC_BLOCK_LEVER:
				lever_blocked = true
			_:
				pass
	if _floor_start_frozen_count > 0:
		_apply_start_frozen_cells(_floor_start_frozen_count)
	var has_free_rotation := RelicEffects.has_free_rotation(_run_state) or floor_free_rotation
	var pending_free_levers := _run_state.pending_route_free_levers
	_run_state.pending_route_free_levers = 0
	if lever_blocked:
		_lever_uses_max = 0
		_lever_uses_left = 0
		_run_state.free_rotations_remaining = 0
		return
	_lever_uses_max = mini(
		BASE_LEVER_USES_PER_FLOOR + (1 if has_free_rotation else 0) + mini(pending_free_levers, 1),
		MAX_LEVER_USES_PER_FLOOR
	)
	_lever_uses_left = _lever_uses_max
	var free_rotations := 0
	if has_free_rotation or pending_free_levers > 0:
		free_rotations = maxi(RelicEffects.free_rotations_per_floor(_run_state), _lever_uses_max)
	_run_state.free_rotations_remaining = free_rotations


func _apply_floor_special_cells(entries: Array[Dictionary]) -> void:
	if _grid == null:
		return
	for entry in entries:
		var cell := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
		_grid.set_special_cell(cell, StringName(str(entry.get("kind", ""))))


func _apply_relic_special_cells() -> void:
	if _grid == null or _run_state == null or _event_rng == null:
		return
	var extra := RelicEffects.special_cell_extra(_run_state)
	for extra_index in extra:
		var candidates: Array[Vector2i] = []
		for y in _grid.height:
			for x in _grid.width:
				var cell := Vector2i(x, y)
				if _grid.is_empty(cell) or _grid.is_immovable(cell):
					continue
				if _grid.has_special_cell(cell):
					continue
				candidates.append(cell)
		if candidates.is_empty():
			break
		var cell := candidates[_event_rng.pick_index(candidates.size())]
		var kind := GridManager.SPECIAL_KINDS[
			_event_rng.randi_range(0, GridManager.SPECIAL_KINDS.size() - 1)
		]
		_grid.set_special_cell(cell, kind)


func _apply_freeze_row(row: int, turns: int) -> void:
	if _grid == null or row < 0 or row >= _grid.height:
		return
	for x in _grid.width:
		var cell := Vector2i(x, row)
		if not _grid.is_empty(cell):
			_grid.freeze_cell(cell, turns)


func _apply_start_frozen_cells(count: int) -> void:
	if _grid == null or _event_rng == null or count <= 0:
		return
	var candidates: Array[Vector2i] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			if _grid.is_empty(cell) or _grid.is_immovable(cell):
				continue
			candidates.append(cell)
	var frozen := 0
	while frozen < count and not candidates.is_empty():
		var pick := _event_rng.pick_index(candidates.size())
		var cell := candidates[pick]
		candidates.remove_at(pick)
		if _grid.freeze_cell(cell, 2):
			frozen += 1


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
		var goal_floor := _floor_data.floor_number if _floor_data != null else 1
		var goal_bonus := FloorGenerator.color_goal_bonus(goal_floor)
		_run_manager.add_score(goal_bonus)
		if _sfx != null:
			_sfx.play_goal()
		_fx.show_banner("ЦЕЛЬ ВЫПОЛНЕНА! +%d" % goal_bonus, Color(0.66, 0.96, 0.7, 1.0))
		_hud.show_message("ЦВЕТОВАЯ ЦЕЛЬ ВЫПОЛНЕНА: +%d ОЧКОВ" % goal_bonus)
	if _board_visual != null:
		_board_visual.set_floor_visual_state(
			_floor_banned_color,
			_floor_min_group_size,
			_color_goal_color,
			_color_goal_target,
			_color_goal_progress
		)
	_refresh_floor_rules_hud()


func _on_floor_started(data: FloorData) -> void:
	_cancel_pending_swap(false)
	_floor_data = data
	_run_state = _run_manager.get_run_state()
	if _run_state == null:
		return
	_close_all_modals_silent()
	_shop_offers = []
	_event_rng = EventRNG.new(_run_state.run_seed, data.floor_number)
	_logic = MatchThreeLogic.new(_event_rng.get_rng())
	_grid = data.create_grid()
	_apply_floor_special_cells(data.special_cells)
	_apply_floor_modifiers(data)
	_apply_relic_special_cells()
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
	_deck.banned_color = _floor_banned_color
	_deck.min_group_size = _floor_min_group_size
	_deck.weak_group_score_scale = _floor_weak_group_scale
	_board_visual.bind(_grid)
	_board_visual.set_floor_visual_state(
		_floor_banned_color,
		_floor_min_group_size,
		_color_goal_color,
		_color_goal_target,
		_color_goal_progress
	)
	_board_visual.set_table_rotation_for_gravity(data.initial_gravity_direction)
	if PuzzleStateValidator.is_soft_locked(_grid):
		_ensure_playable_board()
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
	_hud.update_undo_enabled(false, _undo_uses_left)
	_gravity.set_resolving(false)
	_refresh_all_hud()
	_hud.reset_score_numbers()
	_hud.update_timer(_timer_remaining, true)
	var pending_route_turns := _run_state.pending_route_turns
	_run_state.pending_route_turns = 0
	var extra_moves := RelicEffects.extra_turns_per_floor(_run_state) + pending_route_turns
	if extra_moves > 0:
		_run_manager.grant_extra_turns(extra_moves)
	_play_transition_wipe(Color(1.0, 0.84, 0.42, 1.0), 0.26, 0.32)
	if _run_state != null and _run_state.is_puzzle:
		_fx.show_banner("ГОЛОВОЛОМКА: %s" % data.boss_name, Color(0.45, 0.86, 1.0, 1.0))
	elif data.floor_type == FloorData.FloorType.BOSS and not data.boss_name.is_empty():
		_fx.show_banner("БОСС: %s" % data.boss_name, Color(1.0, 0.52, 0.84, 1.0))
		if not data.boss_description.is_empty():
			_hud.show_message("БОСС %s: %s" % [data.boss_name, data.boss_description], 4.5)
	else:
		_fx.show_banner("ЭТАЖ %d" % data.floor_number, Color(1.0, 0.94, 0.16, 1.0))
	if _run_state != null:
		if not _run_state.daily_modifier_description.is_empty():
			_hud.show_message("ДЕЙЛИ: %s - %s" % [
				_run_state.daily_modifier_title,
				_run_state.daily_modifier_description,
			], 4.0)
		if _run_state.is_weekly:
			_hud.show_message("НЕДЕЛЯ: %s - %s" % [
				_run_state.weekly_title,
				_run_state.weekly_rule_text,
			], 4.0)
	if data.has_modifier(FloorModifier.EffectType.IMMOVABLE_COLOR):
		_hud.show_message("ИНЕЙ: КЛЕТКИ С ИНЕЕМ ДАЮТ +20 ОЧКОВ, КОГДА ГРУППА ИХ ОЧИЩАЕТ", 2.8)
	_sfx.play_floor_start(data.floor_type == FloorData.FloorType.BOSS)
	if data.floor_number == 1 and not bool(_meta.tutorial_seen) and not _menu_open:
		_open_tutorial()
	_update_input_state()
	_save_active_run()
	if _run_state.pending_route_upgrades > 0:
		_open_upgrade_picker()


func _on_floor_cleared(floor_number: int) -> void:
	_modal_open = true
	_clear_selection()
	if _run_state != null:
		var floor_type := _floor_data.floor_type if _floor_data != null else FloorData.FloorType.NORMAL
		var gold_gain := RelicEffects.boosted_gold(
			_run_state,
			FloorGenerator.clear_gold_base(floor_number, floor_type)
		)
		_run_state.add_gold(gold_gain)
	_refresh_all_hud()
	_sfx.play_floor_clear()
	_save_active_run()
	call_deferred("_show_post_floor_flow")


func _show_post_floor_flow() -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK or _floor_data == null:
		return
	_save_active_run()
	if _floor_data.floor_type == FloorData.FloorType.BOSS \
			or _floor_data.floor_type == FloorData.FloorType.ELITE:
		_show_reward_screen()
	elif _run_state != null \
			and DilemmaCatalog.should_offer(_run_state.run_seed, _floor_data.floor_number):
		_show_dilemma()
	elif _is_pre_boss_shop_floor():
		if _run_manager.get_phase() == RunManagerScript.RunPhase.REWARD_PICK:
			_run_manager.mark_reward_skipped()
		if _run_manager.get_phase() == RunManagerScript.RunPhase.REWARD_PICK:
			_open_shop()
	else:
		if _run_manager.get_phase() == RunManagerScript.RunPhase.REWARD_PICK:
			_run_manager.mark_reward_skipped()
		_open_route_screen()


func _show_reward_screen() -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK or _floor_data == null:
		return
	_cancel_pending_swap(false)
	_dilemma_active = false
	_modal_open = true
	_clear_selection()
	_update_input_state()
	var deck_ids: Array[StringName] = []
	if _run_state != null:
		deck_ids = _run_state.deck
	_play_transition_wipe(Color(1.0, 0.8, 0.42, 1.0), 0.24, 0.3)
	var reward_title := "БОСС ПОВЕРЖЕН: ВЫБЕРИ НАГРАДУ"
	if _floor_data.floor_type == FloorData.FloorType.ELITE:
		reward_title = "МИНИ-БОСС ПОВЕРЖЕН: ВЫБЕРИ НАГРАДУ"
	_run_manager.refresh_reward_availability()
	_reward_screen.show_offers(
		_floor_data.reward_options,
		reward_title,
		deck_ids
	)


func _show_dilemma() -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK \
			or _floor_data == null or _run_state == null:
		return
	_cancel_pending_swap(false)
	_modal_open = true
	_clear_selection()
	_update_input_state()
	var dilemma := DilemmaCatalog.generate(
		_run_state.run_seed,
		_floor_data.floor_number,
		_run_state
	)
	var choices_value: Variant = dilemma.get("choices", [])
	_dilemma_choices = []
	if choices_value is Array:
		var choices: Array = choices_value
		for choice_value in choices:
			if choice_value is Dictionary:
				var choice: Dictionary = choice_value
				_dilemma_choices.append(choice)
	_dilemma_active = not _dilemma_choices.is_empty()
	if not _dilemma_active:
		_run_manager.mark_reward_skipped()
		_open_route_screen()
		return
	_play_transition_wipe(Color(0.58, 0.86, 1.0, 1.0), 0.22, 0.26)
	_event_screen.show_dilemma(
		str(dilemma.get("title", "СДЕЛКА МЕЖДУ ЭТАЖАМИ")),
		str(dilemma.get("body", "")),
		_dilemma_choices
	)


func _on_reward_chosen(index: int) -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK:
		return
	var chosen: RewardOffer = _run_manager.choose_reward(index)
	if chosen == null:
		return
	_reward_screen.hide_screen()
	_run_state = _run_manager.get_run_state()
	if _run_state != null:
		_mutations.recompute_from_ids(_run_state.deck)
		_sync_gravity_from_state()
	_refresh_all_hud()
	var chosen_curse := str(chosen.payload.get("curse", ""))
	if not chosen_curse.is_empty():
		_hud.show_message("ЦЕНА СДЕЛКИ: СЛЕДУЮЩИЙ ЭТАЖ - %s" % RewardTable.curse_description(StringName(chosen_curse)), 3.0)
	_sfx.play_card_pick()
	_save_active_run()
	if _floor_data != null and (_floor_data.floor_type == FloorData.FloorType.BOSS or _is_pre_boss_shop_floor()):
		_open_shop()
	else:
		_open_route_screen()


func _build_shop_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for offer in _shop_offers:
		var price := _discounted_shop_price(offer)
		entries.append(_build_shop_offer_entry(offer, price))
	return entries


func _on_intermission_buy_requested(offer_index: int) -> void:
	if _run_state == null or _floor_data == null:
		return
	if offer_index < 0 or offer_index >= _shop_offers.size():
		return
	var offer := _shop_offers[offer_index]
	var price := _discounted_shop_price(offer)
	if not _run_state.spend_gold(price):
		_refresh_intermission_shop()
		return
	if not _run_manager.apply_reward(offer):
		_run_state.add_gold(price)
		_refresh_intermission_shop()
		return
	_shop_offers.remove_at(offer_index)
	_run_state = _run_manager.get_run_state()
	if _run_state != null:
		_mutations.recompute_from_ids(_run_state.deck)
		_sync_gravity_from_state()
	_refresh_all_hud()
	_refresh_intermission_shop()
	_save_active_run()
	_sfx.play_cash()


func _shop_reroll_cost() -> int:
	if _shop_free_rerolls_left > 0:
		return 0
	return ShopScreen.REROLL_COST + _shop_reroll_count * 2


func _on_intermission_reroll_requested() -> void:
	if _run_state == null or _floor_data == null:
		return
	var reroll_cost := _shop_reroll_cost()
	if not _run_state.spend_gold(reroll_cost):
		_refresh_intermission_shop()
		return
	_shop_reroll_count += 1
	_shop_offers = _build_shop_offers_for_reroll(_shop_reroll_count)
	_refresh_all_hud()
	_refresh_intermission_shop()
	_save_active_run()
	_sfx.play_reroll()


func _refresh_intermission_shop() -> void:
	if _run_state == null:
		return
	var reroll_cost := _shop_reroll_cost()
	_reward_screen.update_shop(
		_build_shop_entries(),
		_run_state.gold,
		_run_state.gold >= reroll_cost,
		_build_deck_summary_text(),
		reroll_cost
	)


func _on_intermission_continue_requested() -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK:
		return
	if _run_state == null or _floor_data == null:
		return
	_reward_screen.hide_screen()
	_open_route_screen()


func _open_route_screen() -> void:
	var options: Array[RouteOption] = _run_manager.get_route_options()
	if options.is_empty():
		_modal_open = false
		_run_manager.advance_floor()
		return
	_modal_open = true
	_clear_selection()
	_update_input_state()
	if options.size() == 1 and options[0].kind == RouteOption.Kind.BOSS:
		_on_route_chosen(options[0])
		return
	var act := (_floor_data.floor_number - 1) / 4 + 1
	_play_transition_wipe(Color(0.45, 0.8, 1.0, 1.0), 0.24, 0.28)
	_route_screen.show_options(
		options,
		act,
		_floor_data.floor_number,
		_run_manager.max_floors
	)


func _on_route_chosen(option: RouteOption) -> void:
	if option == null or _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK:
		return
	_route_screen.hide_screen()
	_modal_open = false
	_run_manager.advance_through_route(option)
	if option.kind == RouteOption.Kind.SKIP:
		_apply_route_tag(option)
	_sfx.play(&"lever")


func _apply_route_tag(option: RouteOption) -> void:
	if _run_state == null:
		return
	match option.tag_id:
		RouteOption.TAG_GOLD:
			_hud.show_message("ПРОПУСК: +%d ЗОЛОТА / СПЕШКА: СЛЕДУЮЩИЙ ЭТАЖ -1 ХОД" % option.value, 2.6)
		RouteOption.TAG_TURN:
			_hud.show_message("ПРОПУСК: +%d ХОДА И -1 ХОД СПЕШКИ" % option.value, 2.6)
		RouteOption.TAG_UPGRADE:
			if _run_state.pending_route_upgrades > 0:
				_hud.show_message("ПРОПУСК: ВЫБЕРИ КАРТУ ДЛЯ УЛУЧШЕНИЯ / СПЕШКА: -1 ХОД", 2.6)
			else:
				_hud.show_message("ВСЕ КАРТЫ УЛУЧШЕНЫ - ЗОЛОТО В КАЗНЕ / СПЕШКА: -1 ХОД", 2.6)
		RouteOption.TAG_CASCADE:
			_hud.show_message("ПРОПУСК: +%d БЕСПЛАТНЫЙ РЫЧАГ / СПЕШКА: -1 ХОД" % option.value, 2.6)
	_fx.show_banner("ПРОПУСК: %s" % option.tag_title, Color(0.66, 0.96, 0.7, 1.0))
	_refresh_all_hud()


func _upgrade_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _run_state == null:
		return entries
	var order: Array[StringName] = []
	var counts: Dictionary = {}
	for card_id in _run_state.deck:
		if not counts.has(card_id):
			order.append(card_id)
		counts[card_id] = int(counts.get(card_id, 0)) + 1
	for card_id in order:
		var upgraded_id := RewardTable.upgraded_card_id(card_id)
		if upgraded_id == &"":
			continue
		var from_card := CardCatalog.get_card(card_id)
		var to_card := CardCatalog.get_card(upgraded_id)
		if from_card == null or to_card == null:
			continue
		entries.append({
			"card_id": card_id,
			"color": from_card.color,
			"from_name": from_card.display_name,
			"to_name": to_card.display_name,
			"count": int(counts.get(card_id, 1)),
			"description": to_card.description,
		})
	return entries


func _open_upgrade_picker() -> void:
	if _upgrade_screen == null or _run_state == null:
		return
	if _run_state.pending_route_upgrades <= 0:
		return
	var entries := _upgrade_entries()
	if entries.is_empty():
		var fallback := _run_state.pending_route_upgrades * 30
		_run_state.add_gold(fallback)
		_run_state.pending_route_upgrades = 0
		_hud.show_message("ВСЕ КАРТЫ УЖЕ УЛУЧШЕНЫ - +%d ЗОЛОТА" % fallback)
		_refresh_all_hud()
		_save_active_run()
		return
	_modal_open = true
	_clear_selection()
	_upgrade_screen.show_choices(entries, _run_state.pending_route_upgrades)
	_update_input_state()


func _on_upgrade_card_chosen(card_id: StringName) -> void:
	if _run_state == null or _run_state.pending_route_upgrades <= 0:
		return
	var upgraded_id := RewardTable.upgraded_card_id(card_id)
	if upgraded_id == &"":
		return
	var replaced := _run_state.replace_card(card_id, upgraded_id)
	if not replaced:
		return
	_run_state.pending_route_upgrades -= 1
	_mutations.recompute_from_ids(_run_state.deck)
	_refresh_all_hud()
	_sfx.play_card_pick()
	_save_active_run()
	if _run_state.pending_route_upgrades > 0:
		var entries := _upgrade_entries()
		if not entries.is_empty():
			_upgrade_screen.show_choices(entries, _run_state.pending_route_upgrades)
			return
		var fallback := _run_state.pending_route_upgrades * 30
		_run_state.add_gold(fallback)
		_run_state.pending_route_upgrades = 0
		_hud.show_message("ВСЕ КАРТЫ УЖЕ УЛУЧШЕНЫ - +%d ЗОЛОТА" % fallback)
		_refresh_all_hud()
		_save_active_run()
	_upgrade_screen.hide_screen()
	_modal_open = false
	_update_input_state()


func _on_run_ended(result: RunResult) -> void:
	if result == null:
		return
	_cancel_pending_swap(false)
	if _mutations != null:
		result.discovered_mutations = _mutations.discovered_mutations.duplicate()
		result.mutation_observations = _mutations.discovery_counts.duplicate(true)
	_meta.apply_run_result(result)
	_reward_screen.hide_screen()
	_journal_screen.hide_screen()
	_shop_screen.hide_screen()
	_event_screen.hide_screen()
	if _route_screen != null:
		_route_screen.hide_screen()
	if _upgrade_screen != null:
		_upgrade_screen.hide_screen()
	if _puzzle_screen != null:
		_puzzle_screen.hide_screen()
	_tutorial_screen.hide_screen()
	_workshop_screen.hide_screen()
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	_modal_open = true
	_can_undo = false
	_is_resolving = false
	_gravity.set_resolving(false)
	_run_state = null
	_preview_active = false
	_menu_open = false
	_clear_saved_run()
	_board_input.set_enabled(false)
	_hud.update_undo_enabled(false)
	_death_screen.show_result(result)
	_update_music_state()
	_sfx.play_run_end(result.victory)


func _has_active_run() -> bool:
	return not _preview_active and _run_manager.get_run_state() != null


func _handle_escape() -> void:
	if _board_visual != null and _board_visual.is_dragging():
		_on_drag_cancelled()
		return
	if _pending_swap_active:
		_cancel_pending_swap()
		return
	if _tutorial_screen.is_open():
		_tutorial_screen.close()
		return
	if _leaderboard_screen.visible:
		_leaderboard_screen.hide_screen()
		_on_leaderboard_closed()
		return
	if _collection_screen != null and _collection_screen.visible:
		_on_collection_closed()
		return
	if _progress_screen.visible:
		_progress_screen.hide_screen()
		_on_progress_closed()
		return
	if _workshop_screen.visible:
		_on_workshop_closed()
		_workshop_screen.hide_screen()
		return
	if _settings_screen != null and _settings_screen.visible:
		_on_settings_closed()
		_settings_screen.hide_screen()
		return
	if _puzzle_screen != null and _puzzle_screen.visible:
		_on_puzzle_closed()
		return
	if _new_run_screen != null and _new_run_screen.visible:
		_on_new_run_back_requested()
		return
	if _main_menu.visible:
		if _has_active_run():
			_dismiss_main_menu()
			_modal_open = false
			_update_input_state()
			_sfx.play(&"swap")
		return
	if _death_screen.visible:
		_on_death_menu_requested()
		return
	if _modal_open or _is_resolving:
		return
	if _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE:
		_open_main_menu()


func _dismiss_main_menu() -> void:
	if _main_menu != null:
		_main_menu.hide_screen()
	_menu_open = false
	_preview_active = false
	if _leaderboard_screen != null:
		_leaderboard_screen.hide_screen()
	if _progress_screen != null:
		_progress_screen.hide_screen()
	if _workshop_screen != null:
		_workshop_screen.hide_screen()
	if _settings_screen != null:
		_settings_screen.hide_screen()
	if _collection_screen != null:
		_collection_screen.hide_screen()
	if _puzzle_screen != null:
		_puzzle_screen.hide_screen()
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	if _hud != null:
		_hud.visible = true
	_update_music_state()


func _open_main_menu() -> void:
	if _main_menu == null or _meta == null or _is_resolving:
		return
	_cancel_pending_swap(false)
	if _board_visual != null and _board_visual.is_dragging():
		_board_visual.cancel_drag()
	_menu_open = true
	_modal_open = true
	_clear_selection()
	if _board_input != null:
		_board_input.cancel_pointer()
	if _leaderboard_screen != null:
		_leaderboard_screen.hide_screen()
	if _progress_screen != null:
		_progress_screen.hide_screen()
	if _workshop_screen != null:
		_workshop_screen.hide_screen()
	if _settings_screen != null:
		_settings_screen.hide_screen()
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	if _hud != null:
		_hud.visible = false
	_update_music_state()
	_play_transition_wipe(Color(0.05, 0.04, 0.12, 1.0), 0.28, 0.5)
	_main_menu.show_menu(_meta, _sfx.is_muted(), _has_active_run() or _has_saved_run())
	_update_input_state()


func _refresh_menu_if_visible() -> void:
	if _main_menu != null and _main_menu.visible:
		_main_menu.show_menu(_meta, _sfx.is_muted(), _has_active_run() or _has_saved_run())


func _on_menu_new_run() -> void:
	if _new_run_screen == null or _meta == null:
		return
	if _main_menu != null:
		_main_menu.hide_screen()
	_menu_open = true
	_modal_open = true
	_new_run_screen.show_setup(_meta, int(_meta.ascension_level))
	_update_input_state()


func _on_new_run_back_requested() -> void:
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	if _main_menu != null:
		_main_menu.show_menu(_meta, _sfx.is_muted(), _has_active_run() or _has_saved_run())
	_menu_open = true
	_modal_open = true
	_update_input_state()


func _on_new_run_daily_requested() -> void:
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	if _main_menu != null:
		_main_menu.hide_screen()
	_menu_open = false
	_preview_active = false
	_modal_open = false
	_clear_saved_run()
	_start_new_run(_meta.get_daily_seed(), true, str(_meta.get_daily_date_key()))
	_hud.show_message("ЕЖЕДНЕВНЫЙ ЗАБЕГ ЗАПУЩЕН")


func _on_new_run_weekly_requested() -> void:
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	if _main_menu != null:
		_main_menu.hide_screen()
	_menu_open = false
	_preview_active = false
	_modal_open = false
	_clear_saved_run()
	var loadout: Dictionary = _meta.get_starting_loadout()
	var week_key := GameModes.current_weekly_key()
	var challenge := GameModes.weekly_challenge(week_key)
	loadout["is_weekly"] = true
	loadout["weekly_key"] = week_key
	loadout["weekly_title"] = str(challenge.get("title", ""))
	loadout["weekly_rule_text"] = str(challenge.get("description", ""))
	loadout["deck_id"] = StringName(str(challenge.get("deck_id", "base")))
	if challenge.has("target_percent"):
		loadout["bonus_target_percent"] = int(challenge.get("target_percent", 0))
	if challenge.has("turn_modifier"):
		loadout["bonus_turn_modifier"] = int(challenge.get("turn_modifier", 0))
	if challenge.has("bonus_gold"):
		loadout["bonus_gold"] = int(challenge.get("bonus_gold", 0))
	if challenge.has("free_lever_interval"):
		loadout["bonus_free_lever_interval"] = int(challenge.get("free_lever_interval", 0))
	if challenge.has("combo_multiplier"):
		loadout["bonus_combo_multiplier"] = int(challenge.get("combo_multiplier", 1))
	_run_manager.start_run(int(challenge.get("seed", -1)), loadout)
	_hud.show_message("НЕДЕЛЯ: %s - %s" % [
		str(challenge.get("title", "")),
		str(challenge.get("description", "")),
	], 4.0)
	_sfx.play(&"swap")


func _on_new_run_started(config: Dictionary) -> void:
	_play_transition_wipe(Color(0.58, 0.86, 1.0, 1.0), 0.3, 0.4)
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	if _main_menu != null:
		_main_menu.hide_screen()
	_menu_open = false
	_preview_active = false
	_modal_open = false
	var loadout: Dictionary = _meta.get_starting_loadout()
	var cards_value: Variant = config.get("cards", [])
	if cards_value is Array:
		var cards: Array = cards_value
		var deck_ids: Array[StringName] = []
		for card_value in cards:
			var card_id := StringName(str(card_value))
			if card_id != &"":
				deck_ids.append(card_id)
		if not deck_ids.is_empty():
			loadout["deck"] = deck_ids
	var deck_id_text := str(config.get("deck_id", "base"))
	loadout["deck_id"] = StringName(deck_id_text) if not deck_id_text.is_empty() else &"base"
	loadout["ascension"] = clampi(
		int(config.get("ascension", 0)),
		0,
		RunSetupCatalog.max_stake_level()
	)
	if _meta != null and bool(_meta.ascension_unlocked()):
		_meta.set_ascension_level(int(loadout["ascension"]))
	loadout["is_daily"] = bool(config.get("is_daily", false))
	loadout["daily_date"] = str(config.get("daily_date", ""))
	loadout["endless"] = bool(config.get("endless", false))
	var seed_value := int(config.get("seed", -1))
	if seed_value < 0 and start_seed >= 0:
		seed_value = start_seed
	_clear_saved_run()
	_run_manager.start_run(seed_value, loadout)
	_sfx.play(&"swap")


func _on_menu_daily() -> void:
	_dismiss_main_menu()
	_modal_open = false
	_clear_saved_run()
	_start_new_run(_meta.get_daily_seed(), true, str(_meta.get_daily_date_key()))
	_hud.show_message("ЕЖЕДНЕВНЫЙ ЗАБЕГ ЗАПУЩЕН")
	_sfx.play(&"swap")


func _on_menu_tutorial() -> void:
	if _main_menu != null and _main_menu.visible:
		_open_tutorial()


func _on_menu_ascension_changed(level: int) -> void:
	if _meta == null:
		return
	if _meta.set_ascension_level(level):
		_sfx.play(&"swap")
	_refresh_menu_if_visible()


func _on_menu_sound_toggled() -> void:
	_toggle_sound_mute()
	_refresh_menu_if_visible()


func _on_menu_quit() -> void:
	get_tree().quit()


func _play_transition_wipe(color: Color, duration: float = 0.26, peak_alpha: float = 0.35) -> void:
	if _transition_fx != null:
		_transition_fx.play_wipe(color, duration, peak_alpha)


func _on_hud_menu_pressed() -> void:
	if _is_resolving or _modal_open:
		return
	if _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE:
		_open_main_menu()


func _on_death_menu_requested() -> void:
	_death_screen.hide_screen()
	_preview_active = false
	_open_main_menu()


func _open_leaderboard() -> void:
	if _leaderboard_screen == null or _meta == null or _is_resolving:
		return
	_modal_open = true
	_clear_selection()
	_leaderboard_screen.show_leaderboard(_meta)
	_update_input_state()


func _on_leaderboard_closed() -> void:
	_leaderboard_screen.hide_screen()
	_modal_open = _main_menu.visible or _death_screen.visible
	_refresh_menu_if_visible()
	_update_input_state()


func _open_progress() -> void:
	if _progress_screen == null or _meta == null or _is_resolving:
		return
	_modal_open = true
	_clear_selection()
	_progress_screen.show_progress(_meta)
	_update_input_state()


func _on_progress_closed() -> void:
	_progress_screen.hide_screen()
	_modal_open = _main_menu.visible or _death_screen.visible
	_refresh_menu_if_visible()
	_update_input_state()


func _open_collection() -> void:
	if _collection_screen == null or _meta == null:
		return
	_collection_screen.show_collection(_meta)


func _on_collection_closed() -> void:
	_collection_screen.hide_screen()
	_modal_open = _main_menu.visible or _death_screen.visible or _progress_screen.visible
	_update_input_state()


func _on_restart_requested() -> void:
	_death_screen.hide_screen()
	_workshop_screen.hide_screen()
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	_menu_open = false
	_preview_active = false
	_modal_open = false
	_clear_saved_run()
	_start_new_run()


func _on_continue_endless_requested() -> void:
	if _run_manager == null or not _run_manager.can_continue_endless():
		return
	_death_screen.hide_screen()
	_death_screen.visible = false
	_menu_open = false
	_preview_active = false
	_modal_open = false
	_clear_saved_run()
	var next_floor: FloorData = _run_manager.continue_endless_after_victory()
	if next_floor == null:
		return
	_hud.show_message("БЕСКОНЕЧНЫЙ РЕЖИМ ПРОДОЛЖЕН", 2.6)
	_sfx.play(&"swap")


func _on_daily_requested() -> void:
	_death_screen.hide_screen()
	_workshop_screen.hide_screen()
	if _new_run_screen != null:
		_new_run_screen.hide_screen()
	_menu_open = false
	_preview_active = false
	_modal_open = false
	_clear_saved_run()
	_start_new_run(_meta.get_daily_seed(), true, str(_meta.get_daily_date_key()))
	_hud.show_message("ЕЖЕДНЕВНЫЙ ЗАБЕГ ЗАПУЩЕН")


func _open_puzzle_screen() -> void:
	if _puzzle_screen == null or _meta == null or _is_resolving:
		return
	_menu_open = true
	_modal_open = true
	if _main_menu != null:
		_main_menu.hide_screen()
	_clear_selection()
	_puzzle_screen.show_puzzles(PuzzleCatalog.all_puzzles(), _meta.get_puzzle_stats())
	_update_input_state()


func _on_puzzle_closed() -> void:
	if _puzzle_screen != null:
		_puzzle_screen.hide_screen()
	_menu_open = true
	_modal_open = true
	if _main_menu != null and _meta != null:
		_main_menu.show_menu(_meta, _sfx.is_muted(), _has_active_run() or _has_saved_run())
	_update_input_state()


func _on_puzzle_chosen(puzzle_id: StringName) -> void:
	if _run_manager == null or _puzzle_screen == null:
		return
	_puzzle_screen.hide_screen()
	_menu_open = false
	_preview_active = false
	_modal_open = false
	_clear_saved_run()
	if _run_manager.start_puzzle(puzzle_id) == null:
		_open_main_menu()
		return
	_sfx.play(&"swap")


func _open_workshop() -> void:
	if _is_resolving or _workshop_screen == null or _meta == null:
		return
	if _modal_open and not _death_screen.visible and not _main_menu.visible and not _workshop_screen.visible:
		return
	_modal_open = true
	_clear_selection()
	_workshop_screen.show_workshop(_meta, _sfx.is_muted())
	_update_input_state()


func _on_workshop_closed() -> void:
	_workshop_screen.hide_screen()
	if _main_menu.visible:
		_modal_open = true
		_refresh_menu_if_visible()
	elif not _death_screen.visible:
		_modal_open = false
	_update_input_state()


func _on_workshop_buy_requested(upgrade_id: String) -> void:
	if _meta == null:
		return
	if _meta.buy_upgrade(upgrade_id):
		_sfx.play_cash()
	_workshop_screen.show_workshop(_meta, _sfx.is_muted())
	_refresh_menu_if_visible()


func _on_workshop_cosmetic_buy_requested(category: String, item_id: String) -> void:
	if _meta == null or _workshop_screen == null:
		return
	if _meta.buy_cosmetic(category, item_id):
		_apply_cosmetics()
		_sfx.play_cash()
	_workshop_screen.show_workshop(_meta, _sfx.is_muted())
	_refresh_menu_if_visible()


func _on_workshop_cosmetic_equip_requested(category: String, item_id: String) -> void:
	if _meta == null or _workshop_screen == null:
		return
	if _meta.equip_cosmetic(category, item_id):
		_apply_cosmetics()
		_sfx.play(&"swap")
	_workshop_screen.show_workshop(_meta, _sfx.is_muted())
	_refresh_menu_if_visible()


func _on_workshop_ascension_changed(level: int) -> void:
	if _meta == null:
		return
	if _meta.set_ascension_level(level):
		_sfx.play(&"swap")
	_workshop_screen.show_workshop(_meta, _sfx.is_muted())
	_refresh_menu_if_visible()


func _on_workshop_sound_toggled() -> void:
	_toggle_sound_mute()
	_workshop_screen.show_workshop(_meta, _sfx.is_muted())
	_refresh_menu_if_visible()


func _apply_settings() -> void:
	if _meta == null:
		return
	if _sfx != null:
		_sfx.set_volumes(int(_meta.get_setting("master_volume")), int(_meta.get_setting("sfx_volume")))
	if _music != null:
		_music.set_volumes(
			int(_meta.get_setting("master_volume")),
			int(_meta.get_setting("music_volume"))
		)
	if _camera_rig != null:
		_camera_rig.set_shake_scale(float(_meta.get_setting("screen_shake")) / 100.0)
	var fx_scale := float(_meta.get_setting("fx_intensity")) / 100.0
	if _screen_fx != null:
		_screen_fx.set_intensity(fx_scale)
	if _fx != null:
		_fx.set_intensity(fx_scale)
	if _hud != null:
		_hud.set_effect_intensity(fx_scale)


func _apply_cosmetics() -> void:
	if _meta == null:
		return
	var palette_id := str(_meta.get_equipped_cosmetic("palette"))
	PieceVisual.set_palette(palette_id)
	if _board_visual != null:
		_board_visual.set_board_skin(StringName(str(_meta.get_equipped_cosmetic("board"))))
		_board_visual.refresh_cosmetics()
	_apply_theme_to_sky(str(_meta.get_equipped_cosmetic("theme")))
	if _music != null:
		_music.set_track_variant(StringName(str(_meta.get_equipped_cosmetic("music"))))


func _apply_theme_to_sky(theme_id: String) -> void:
	if _sky_material == null:
		return
	var colors := CosmeticCatalog.theme_colors(theme_id)
	for key in colors.keys():
		var value: Variant = colors[key]
		if value is Color:
			var color_value: Color = value
			_sky_material.set_shader_parameter(StringName(str(key)), color_value)
		elif value is float or value is int:
			_sky_material.set_shader_parameter(StringName(str(key)), float(value))


func _open_settings() -> void:
	if _is_resolving or _settings_screen == null or _meta == null:
		return
	if _modal_open and not _death_screen.visible and not _main_menu.visible and not _settings_screen.visible:
		return
	_modal_open = true
	_clear_selection()
	_settings_screen.show_settings(_meta, _sfx.is_muted())
	_update_input_state()


func _on_settings_closed() -> void:
	_settings_screen.hide_screen()
	if _main_menu.visible:
		_modal_open = true
		_refresh_menu_if_visible()
	elif not _death_screen.visible:
		_modal_open = false
	_update_input_state()


func _on_setting_changed(key: String, value: int) -> void:
	if _meta == null:
		return
	if _meta.set_setting(key, value):
		_apply_settings()


func _on_settings_sound_toggled() -> void:
	_toggle_sound_mute()
	_settings_screen.show_settings(_meta, _sfx.is_muted())
	_refresh_menu_if_visible()


func _on_settings_fullscreen_toggled() -> void:
	_toggle_fullscreen()
	_settings_screen.show_settings(_meta, _sfx.is_muted())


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


func _on_hover_changed(cell: Vector2i) -> void:
	if _board_visual == null:
		return
	if cell == INVALID_CELL or not _can_player_act() or _grid == null \
			or _grid.is_empty(cell):
		_board_visual.set_hover_cell(INVALID_CELL)
		_hud.hide_status_info()
		return
	if _grid.is_immovable(cell):
		_board_visual.set_hover_cell(INVALID_CELL)
		_hud.hide_status_info()
		return
	if _grid.has_special_cell(cell):
		var kind := _grid.get_special_cell_kind(cell)
		var color := PieceVisual.special_color_for(kind)
		_hud.show_status_info(_special_cell_hint(cell), color)
	elif _grid.is_frozen(cell):
		_hud.show_status_info(_frozen_hint_text(cell), Color(0.55, 0.9, 1.0, 1.0))
	else:
		_hud.hide_status_info()
	if _board_visual.get_hover_cell() == cell:
		return
	_board_visual.set_hover_cell(cell)
	var color := PieceVisual.color_for(_grid.get_piece(cell))
	var world := _board_visual.cell_to_world_global(cell) + Vector3.UP * 0.25
	_fx.spawn_sparkle(world, color, 2)


func _on_drag_started(cell: Vector2i) -> void:
	if not _can_player_act():
		return

	if _pending_swap_active:
		_cancel_pending_swap(false)
	_hud.hide_status_info()
	_hud.hide_score_preview()
	_board_visual.clear_match_preview()
	_board_visual.begin_drag(cell)
	if not _board_visual.is_dragging():
		return
	if _grid == null or _grid.is_empty(cell):
		return
	var color := PieceVisual.color_for(_grid.get_piece(cell))
	var world := _board_visual.cell_to_world_global(cell)
	_sfx.play(&"pickup")
	_fx.spawn_ring(world + Vector3.UP * 0.05, color, 0.55, 0.22)
	_fx.spawn_burst(world + Vector3.UP * 0.2, color, 0.3)
	_fx.spawn_sparkle(world + Vector3.UP * 0.2, Color(1.0, 1.0, 1.0, 1.0), 4)


func _on_drag_moved(world_position: Vector3) -> void:
	if not _can_player_act():
		return
	_board_visual.update_drag(world_position)
	if not _board_visual.is_dragging():
		return
	var now := Time.get_ticks_msec()
	if now - _last_drag_trail_ms < 36:
		return
	_last_drag_trail_ms = now
	var color := PieceVisual.color_for(_board_visual.get_dragged_piece_type())
	_fx.spawn_sparkle(
		_board_visual.get_dragged_world_position() + Vector3.DOWN * 0.25,
		color,
		2
	)


func _on_drag_cancelled() -> void:
	_hud.hide_score_preview()
	if _board_visual != null:
		_board_visual.clear_match_preview()
		var was_dragging := _board_visual.is_dragging()
		_board_visual.cancel_drag()
		if was_dragging and _can_player_act():
			_sfx.play(&"invalid")


func _on_drag_target_changed(from_cell: Vector2i, target_cell: Vector2i) -> void:
	if not _can_player_act() or not _is_valid_swap(from_cell, target_cell):
		_hud.hide_score_preview()
		if _board_visual != null:
			_board_visual.clear_match_preview()
		return
	if target_cell != INVALID_CELL and _grid != null and not _grid.is_empty(target_cell):
		_sfx.play(&"slot")
		var target_color := PieceVisual.color_for(_grid.get_piece(target_cell))
		_fx.spawn_sparkle(
			_board_visual.cell_to_world_global(target_cell) + Vector3.UP * 0.2,
			target_color,
			2
		)
	var preview := _preview_swap_score(from_cell, target_cell)
	if preview.is_empty():
		_hud.hide_score_preview()
		if _board_visual != null:
			_board_visual.clear_match_preview()
		return
	_hud.show_score_preview(int(preview["score"]))
	if _board_visual != null:
		_board_visual.show_match_preview(_preview_match_cells(preview))


func _preview_swap_score(from_cell: Vector2i, target_cell: Vector2i) -> Dictionary:
	if _grid == null:
		return {}
	var probe := _grid.copy()
	probe.swap(from_cell, target_cell)
	if not MatchThreeLogic.has_match_at(probe, from_cell) \
			and not MatchThreeLogic.has_match_at(probe, target_cell):
		return {}
	var matches := MatchThreeLogic.find_matches(probe)
	var total_score := 0
	var groups: Array[Dictionary] = []
	var matched_cells: Array[Vector2i] = []
	# Use isolated scoring state, including the bank's real clear notifications.
	var preview_state := RunState.from_dict(_run_state.to_dict())
	preview_state.begin_engine_turn()
	var preview_rng := EventRNG.new(preview_state.run_seed, preview_state.floor_number)
	preview_rng.get_rng().state = _event_rng.get_rng().state
	var preview_deck := DeckManager.new(probe, null, preview_state, preview_rng)
	preview_deck.banned_color = _deck.banned_color
	preview_deck.min_group_size = _deck.min_group_size
	preview_deck.weak_group_score_scale = _deck.weak_group_score_scale
	var specials: Array[Dictionary] = []
	for group in matches:
		specials.append(preview_deck._special_counts_for_group(group))
	MatchThreeLogic.clear_matches(probe, matches)
	for index in matches.size():
		var match_group := matches[index]
		matched_cells.append_array(match_group.cells)
		var group_score := 0
		var details: Dictionary = {}
		for entry in preview_deck.resolve_match_group(match_group, 1, false, specials[index]):
			if entry.get("event", "") == "score_calculated":
				details = entry
				group_score = int(entry.get("score", 0))
		total_score += group_score
		groups.append({
			"color": match_group.piece_type,
			"color_name": RewardScreen._color_name(match_group.piece_type),
			"cells": match_group.cells.size(), "score": group_score,
			"banned": details.get("banned", false), "blocked": details.get("blocked", false),
		})
	var current_score: int = _run_manager.get_floor_score() if _run_manager != null else 0
	var target_score: int = _run_manager.get_target_score() if _run_manager != null else 0
	return {
		"score": total_score,
		"groups": groups,
		"matched_cells": matched_cells,
		"current_score": current_score,
		"target_score": target_score,
		"total_after": current_score + total_score,
	}


func _preview_match_cells(preview: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var cells_value: Variant = preview.get("matched_cells", [])
	if cells_value is Array:
		var raw_cells: Array = cells_value
		for cell_value in raw_cells:
			if cell_value is Vector2i:
				var cell: Vector2i = cell_value
				cells.append(cell)
	return cells


func _on_cell_clicked(cell: Vector2i) -> void:
	_hud.hide_score_preview()

	if _board_visual != null:
		_board_visual.clear_match_preview()
	if _pending_swap_active:
		_cancel_pending_swap()
	if _board_visual.is_dragging():
		_board_visual.cancel_drag()
	if not _can_player_act() or _grid == null or _grid.is_empty(cell):
		return
	if _grid.is_immovable(cell):
		return
	if _selected_cell == INVALID_CELL:
		_select_cell(cell)
	elif _selected_cell == cell:
		_clear_selection()
	elif _are_adjacent(_selected_cell, cell):
		var from := _selected_cell
		_clear_selection()
		_try_begin_swap_preview(from, cell)
	else:
		_select_cell(cell)


func _on_swap_requested(from: Vector2i, to: Vector2i) -> void:
	_hud.hide_score_preview()

	_board_visual.clear_match_preview()
	if not _can_player_act():
		_board_visual.cancel_drag()
		return
	if _pending_swap_active:
		_cancel_pending_swap(false)
	if not _is_valid_swap(from, to):
		_board_visual.cancel_drag()
		return
	_clear_selection()
	if _board_visual.is_dragging():
		_board_visual.cancel_drag()
	_try_begin_swap_preview(from, to)


func _try_begin_swap_preview(from: Vector2i, to: Vector2i) -> void:
	if not _can_player_act() or not _is_valid_swap(from, to):
		return
	var preview := _preview_swap_score(from, to)
	if preview.is_empty():
		_attempt_swap(from, to)
		return
	_begin_swap_preview(from, to, preview)


func _begin_swap_preview(from: Vector2i, to: Vector2i, preview: Dictionary) -> void:

	_pending_swap_active = true
	_pending_swap_from = from
	_pending_swap_to = to
	_pending_preview = preview
	_swap_confirm_block_code = _held_confirm_code()
	_hud.hide_score_preview()
	_hud.hide_status_info()
	_board_visual.show_swap_preview(from, to)
	_board_visual.show_match_preview(_preview_match_cells(preview))
	_hud.show_aim_preview(preview)
	_camera_rig.set_aim_mode(true)
	_hud.show_status_info("ХОД ГОТОВ: ПОДТВЕРДИ ИЛИ ОТМЕНИ", Color(1.0, 0.81, 0.46, 1.0))
	_sfx.play(&"slot")
	var target_color := PieceVisual.color_for(_grid.get_piece(to))
	_fx.spawn_sparkle(
		_board_visual.cell_to_world_global(to) + Vector3.UP * 0.25,
		target_color,
		3
	)


func _cancel_pending_swap(play_sound: bool = true) -> void:
	if not _pending_swap_active:
		return
	_pending_swap_active = false
	_pending_swap_from = INVALID_CELL
	_pending_swap_to = INVALID_CELL
	_pending_preview = {}
	_swap_confirm_block_code = 0
	if _board_visual != null:
		_board_visual.clear_swap_preview()
		_board_visual.clear_match_preview()
	if _hud != null:
		_hud.hide_aim_preview()
		_hud.hide_status_info()
		_hud.hide_score_preview()
	_camera_rig.set_aim_mode(false)
	if play_sound:
		_sfx.play(&"invalid")


func _confirm_pending_swap() -> void:
	if not _pending_swap_active or not _can_player_act():
		return
	var from := _pending_swap_from
	var to := _pending_swap_to
	_pending_swap_active = false
	_pending_swap_from = INVALID_CELL
	_pending_swap_to = INVALID_CELL
	_pending_preview = {}
	_swap_confirm_block_code = 0
	if _board_visual != null:
		_board_visual.clear_swap_preview()
		_board_visual.clear_match_preview()
	if _hud != null:
		_hud.hide_aim_preview()
		_hud.hide_status_info()
	_camera_rig.set_aim_mode(false)
	_attempt_swap(from, to)


func _frozen_hint_text(cell: Vector2i) -> String:
	if _grid == null:
		return ""
	var turns := _grid.get_frozen_turns(cell)
	if turns >= 100:
		return "ИНЕЙ: +20 ОЧКОВ, КОГДА ГРУППА ОЧИЩАЕТ ЭТУ КЛЕТКУ"
	return "ИНЕЙ: +20 ОЧКОВ ПРИ СБОРЕ / ДЕЙСТВУЕТ ХОДОВ: %d" % maxi(turns, 1)


func _special_cell_hint(cell: Vector2i) -> String:
	if _grid == null:
		return ""
	var kind := _grid.get_special_cell_kind(cell)
	match kind:
		&"gold":
			var gold_value := 3
			if _run_state != null:
				gold_value += RelicEffects.gold_cell_bonus(_run_state)
			return "ЗОЛОТАЯ КЛЕТКА: +%d ЗОЛОТА ПРИ ОЧИСТКЕ" % gold_value
		&"bomb":
			return "БОМБА: ВЗРЫВ 3x3 ПРИ ОЧИСТКЕ / +40 ОЧКОВ"
		&"rainbow":
			var bonus := 1
			if _run_state != null:
				bonus += RelicEffects.rainbow_cell_bonus(_run_state)
			return "РАДУЖНАЯ КЛЕТКА: +%d К МНОЖИТЕЛЮ В МАТЧЕ" % bonus
		&"glass":
			return "СТЕКЛЯННАЯ КЛЕТКА: x2 ОЧКОВ, ЛОМАЕТСЯ ПОСЛЕ МАТЧА"
	return ""


func _show_frozen_feedback(cell: Vector2i) -> void:
	if _grid == null or not _grid.is_frozen(cell):
		return
	var world := _board_visual.cell_to_world_global(cell)
	_fx.float_text_at_world(world + Vector3.UP * 1.05, "ИНЕЙ +20", Color(0.62, 0.94, 1.0, 1.0), 24, 0.7, 48.0)
	_fx.spawn_ring(world + Vector3.UP * 0.08, Color(0.55, 0.92, 1.0, 1.0), 0.85, 0.26)
	_sfx.play(&"freeze")
	_hud.show_message(_frozen_hint_text(cell), 1.6)
	_hud.show_status_info(_frozen_hint_text(cell), Color(0.55, 0.9, 1.0, 1.0))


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
	_reset_turn_combo()
	var before_snapshot := _capture_undo_snapshot()
	var from_color := _grid.get_piece(from)
	var to_color := _grid.get_piece(to)
	_set_resolving(true)
	_grid.swap(from, to)
	var has_match := not MatchThreeLogic.find_matches(_grid).is_empty()
	_play_swap_fx(from, to, from_color, to_color)
	_sfx.play(&"swap")
	await _board_visual.animate_swap(from, to)
	if not has_match:
		_grid.swap(from, to)
		await _board_visual.animate_swap(from, to)
		_play_miss_fx(from, to)
		_sfx.play(&"invalid")
		_screen_fx.pulse_flash(Color(1.0, 0.35, 0.45, 1.0), 0.07, 0.16)
		_set_resolving(false)
		return
	_sfx.play(&"drop")
	await _resolve_board_cascades(true)
	_ensure_playable_board()
	await _finish_turn_effects(before_snapshot)


func _play_swap_fx(from: Vector2i, to: Vector2i, from_type: int, to_type: int) -> void:
	if _board_visual == null:
		return
	var from_world := _board_visual.cell_to_world_global(from)
	var to_world := _board_visual.cell_to_world_global(to)
	var from_color := PieceVisual.color_for(from_type)
	var to_color := PieceVisual.color_for(to_type)
	_fx.spawn_sparkle(from_world + Vector3.UP * 0.25, from_color, 3)
	_fx.spawn_sparkle(to_world + Vector3.UP * 0.25, to_color, 3)
	_fx.spawn_burst(from_world + Vector3.UP * 0.2, from_color, 0.32)
	_fx.spawn_burst(to_world + Vector3.UP * 0.2, to_color, 0.32)
	var center := (from_world + to_world) * 0.5 + Vector3.UP * 0.25
	_fx.spawn_ring(center, Color(1.0, 0.95, 0.8, 1.0), 0.7, 0.24)
	_camera_rig.shake(0.05, 0.12)


func _on_rotate_gravity_requested() -> void:
	if not _can_player_act():
		return

	var state: RunState = _run_manager.get_run_state()
	if _lever_uses_left <= 0:
		return
	_reset_turn_combo()
	var before_snapshot := _capture_undo_snapshot()
	var before_direction := _gravity.current_dir
	var free_rotation := state.free_rotations_remaining > 0
	if not _gravity.rotate_gravity(0, free_rotation):
		return
	if free_rotation:
		state.free_rotations_remaining = maxi(state.free_rotations_remaining - 1, 0)
	_lever_uses_left = maxi(_lever_uses_left - 1, 0)
	_sync_state_from_gravity()
	state.discharge_condenser()
	_hud.update_engines(state)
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
	_record_turn_score()
	if _run_state != null:
		_run_state.begin_engine_turn()
	if _grid != null:
		_grid.tick_cell_statuses()
	_board_visual.refresh_status_markers()
	_sync_gravity_from_state()
	_refresh_all_hud()
	_run_manager.finish_turn()
	_run_state = _run_manager.get_run_state()
	if _run_state != null and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE:
		await _apply_boss_turn_effect()
		if _run_manager.get_turns_used() >= _run_manager.get_turn_limit():
			_handle_floor_failure()
		if _run_state != null and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE:
			_push_undo(before_snapshot)
	_set_resolving(false)
	_save_active_run()


func _apply_boss_turn_effect() -> void:
	if _run_state == null or _gravity == null:
		return
	match _floor_boss_mechanic:
		BossCatalog.MECHANIC_CHARGE_DRAIN:
			var drained := _gravity.drain_charges(maxi(_floor_boss_param, 1))
			if drained > 0:
				_sync_state_from_gravity()
				_hud.show_message("ПЕПЕЛЬНЫЙ МАГ СЖЁГ %d ЗАРЯД РЫЧАГА" % drained)
		BossCatalog.MECHANIC_GRAVITY_SHIFT:
			var period := maxi(_floor_boss_param, 1)
			if _run_manager.get_turns_used() % period != 0:
				return
			var next_dir: GravityController.Direction = _direction_from_value(
				posmod(int(_gravity.current_dir) + 1, 4)
			)
			_gravity.force_direction(next_dir)
			_sync_state_from_gravity()
			_refresh_gravity_hud()
			_sfx.play(&"lever")
			_fx.show_banner("КОРОЛЬ БАЛАГАНА МЕНЯЕТ СТОЛ!", Color(0.72, 0.66, 1.0, 1.0), 34.0, 1.15, 44.0)
			_hud.show_message("КОРОЛЬ БАЛАГАНА ПОВЕРНУЛ ГРАВИТАЦИЮ!")
			_fx.spawn_ring(Vector3(0.0, 0.6, 0.0), Color(0.72, 0.66, 1.0, 1.0), 2.4, 0.5)
			_fx.spawn_burst(Vector3(0.0, 0.7, 0.0), Color(1.0, 0.8, 0.45, 1.0), 1.2)
			_screen_fx.pulse_flash(Color(0.72, 0.66, 1.0, 1.0), 0.2, 0.28)
			_screen_fx.pulse_warp(0.8, 0.55)
			_camera_rig.shake(0.22, 0.32)
			var gravity_tween: Tween = _board_visual.animate_to_gravity(next_dir, 1.1)
			if gravity_tween != null:
				await gravity_tween.finished
			_camera_rig.play_gravity_tilt(next_dir)
			_board_visual.refresh_status_markers()
			await get_tree().create_timer(0.12).timeout
		_:
			pass


func _handle_floor_failure() -> void:
	if _run_state == null:
		return
	if RelicEffects.try_cheat_death(_run_state):
		_run_manager.grant_extra_turns(1)
		_hud.show_message("ВТОРОЕ ДЫХАНИЕ: +1 ХОД")
		_fx.show_banner("ВТОРОЕ ДЫХАНИЕ!", Color(0.66, 0.96, 0.7, 1.0))
		_refresh_all_hud()
		return
	_run_manager.apply_damage(9999)
	_run_state = _run_manager.get_run_state()


func _detonate_bombs(initial_centers: Array[Vector2i], initial_gold: int) -> Dictionary:
	var pending: Array[Vector2i] = initial_centers.duplicate()
	var processed: Dictionary = {}
	var extra_cells: Array[Vector2i] = []
	var gold_cells := initial_gold
	var bombs := 0
	while not pending.is_empty():
		var center: Vector2i = pending.pop_back()
		if processed.has(center):
			continue
		processed[center] = true
		bombs += 1
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var cell := center + Vector2i(dx, dy)
				if not _grid.is_valid_position(cell) or _grid.is_empty(cell):
					continue
				if _grid.is_bomb_cell(cell):
					pending.append(cell)
				if _grid.is_gold_cell(cell):
					gold_cells += 1
				_grid.set_piece(cell, GridManager.EMPTY)
				extra_cells.append(cell)
	return {"extra_cells": extra_cells, "gold_cells": gold_cells, "bombs": bombs}


func _cascade_speed(cascade_depth: int) -> float:
	var depth := maxi(cascade_depth - 1, 0)
	return minf(1.0 + float(depth) * 0.035, 1.3)


func _resolve_board_cascades(_trigger_side_effects: bool = true) -> void:
	var cascade_depth := 0
	while cascade_depth < MAX_CASCADE_STEPS:
		var matches := MatchThreeLogic.find_matches(_grid)
		if matches.is_empty():
			break
		cascade_depth += 1
		_turn_cascade_depth = cascade_depth
		var step_colors: Dictionary = {}
		for match_group in matches:
			step_colors[match_group.piece_type] = true
			_turn_combo_colors[match_group.piece_type] = true
		_turn_combo_hits += matches.size()
		var distinct_colors := _turn_combo_colors.size()
		var multi_color_step := step_colors.size() >= 2
		var frozen_cleared := 0
		var match_specials: Array[Dictionary] = []
		var matched_gold_cells := 0
		var bomb_centers: Array[Vector2i] = []
		for match_group in matches:
			var group_special := {"rainbow": 0, "glass": 0}
			for cell in match_group.cells:
				if _grid.is_frozen(cell) and _grid.get_piece(cell) == match_group.piece_type:
					frozen_cleared += 1
				if _grid.is_rainbow_cell(cell):
					group_special["rainbow"] = int(group_special["rainbow"]) + 1
				if _grid.is_glass_cell(cell):
					group_special["glass"] = int(group_special["glass"]) + 1
				if _grid.is_gold_cell(cell):
					matched_gold_cells += 1
				if _grid.is_bomb_cell(cell):
					bomb_centers.append(cell)
			match_specials.append(group_special)
		_update_color_goal_progress(matches)
		var cleared_cells := MatchThreeLogic.clear_matches(_grid, matches)
		if cleared_cells.is_empty():
			break
		var pre_effect_rows := _grid.to_rows()
		var bomb_result := _detonate_bombs(bomb_centers, matched_gold_cells)
		var gold_cells_cleared := int(bomb_result.get("gold_cells", 0))
		var bombs_triggered := int(bomb_result.get("bombs", 0))
		if gold_cells_cleared > 0 and _run_state != null:
			var gold_per_cell := 3 + RelicEffects.gold_cell_bonus(_run_state)
			var gold_gain := gold_cells_cleared * gold_per_cell
			_run_state.add_gold(gold_gain)
			_hud.show_message("ЗОЛОТЫЕ КЛЕТКИ: +%d ЗОЛОТА" % gold_gain)
			_refresh_run_hud()
		if bombs_triggered > 0 and _run_state != null:
			var bomb_score := bombs_triggered * (40 + RelicEffects.bomb_score_bonus(_run_state))
			_run_manager.add_score(bomb_score)
			_fx.show_banner("ВЗРЫВ x%d!" % bombs_triggered, Color(1.0, 0.52, 0.18, 1.0))
			_hud.show_message("БОМБЫ: +%d ОЧКОВ" % bomb_score)
		_play_combo_fx(
			matches,
			cascade_depth,
			distinct_colors,
			multi_color_step,
			matches.size(),
			step_colors.size()
		)
		var group_entries: Array[Dictionary] = []
		for match_index in matches.size():
			var match_group := matches[match_index]
			var specials: Dictionary = match_specials[match_index] \
				if match_index < match_specials.size() else {}
			var group_logs := _deck.resolve_match_group(match_group, cascade_depth, false, specials)
			group_entries.append({"logs": group_logs, "match_group": match_group})
			for entry in group_logs:
				if entry.get("event", "") == "score_calculated":
					_turn_score_groups.append({"color": match_group.piece_type, "depth": cascade_depth, "chips": entry.get("chips", 0), "mult": entry.get("mult", 1), "engine_scale": entry.get("engine_scale", 1.0), "score": entry.get("score", 0), "scale": entry.get("cascade_scale", 1.0), "banned": entry.get("banned", false), "weak_group_scale": entry.get("group_scale", 1.0), "glass_scale": entry.get("glass_scale", 1)})
		_run_state = _run_manager.get_run_state()
		_hud.update_engines(_run_state)
		var diff := _diff_grid_since(pre_effect_rows)
		_apply_visual_diff(diff)
		var extra_cleared: Array[Vector2i] = diff["cleared_cells"]
		if not extra_cleared.is_empty():
			_play_extra_clear_fx(diff)
		var cascade_speed := _cascade_speed(cascade_depth)
		# Keep resolution atomic, but present each colour separately before gravity.
		var shown_colors: Dictionary = {}
		for match_group in matches:
			if shown_colors.has(match_group.piece_type):
				continue
			shown_colors[match_group.piece_type] = true
			var color_groups: Array[MatchThreeLogic.MatchGroup] = []
			var color_cells: Array[Vector2i] = []
			for color_group in matches:
				if color_group.piece_type == match_group.piece_type:
					color_groups.append(color_group)
					for cell in color_group.cells:
						if cleared_cells.has(cell) and not color_cells.has(cell):
							color_cells.append(cell)
			_play_match_clear_fx(color_groups, cascade_depth)
			_sfx.play_match(_turn_combo_hits, distinct_colors, match_group.piece_type, cascade_depth)
			_hud.set_combo_heat(cascade_depth, _turn_combo_hits)
			await _board_visual.animate_clear(color_cells, cascade_speed)
			for group_entry in group_entries:
				if group_entry["match_group"].piece_type != match_group.piece_type:
					continue
				var logs_value: Variant = group_entry.get("logs", [])
				var match_value: Variant = group_entry.get("match_group", null)
				if logs_value is Array and match_value is MatchThreeLogic.MatchGroup:
					var logs: Array = logs_value
					var typed_logs: Array[Dictionary] = []
					for log_entry in logs:
						if log_entry is Dictionary:
							var typed_log: Dictionary = log_entry
							typed_logs.append(typed_log)
					var scored_group: MatchThreeLogic.MatchGroup = match_value
					await _animate_group_score_logs(typed_logs, scored_group, cascade_depth, cascade_speed)
			await _wait_scoring_delay(0.18, cascade_speed)
		if not extra_cleared.is_empty():
			await _board_visual.animate_clear(extra_cleared, cascade_speed)
		var combo_bonus := floori(
			float(_combo_score_bonus(matches.size(), step_colors.size())) * DeckManager.cascade_score_scale(cascade_depth)
		)
		var ice_bonus_value := 20
		if _run_state != null:
			ice_bonus_value += _run_state.ice_break_bonus_extra
		var frozen_bonus := frozen_cleared * ice_bonus_value
		if combo_bonus > 0:
			_run_manager.add_score(combo_bonus)
		if cascade_depth >= 2 and _run_state != null and _run_state.cascade_score_bonus > 0:
			_run_manager.add_score(_run_state.cascade_score_bonus)
		if frozen_bonus > 0:
			_run_manager.add_score(frozen_bonus)
			_fx.float_text_at_world(
				Vector3(0.0, 1.55, 0.0),
				"ИНЕЙ +%d" % frozen_bonus,
				Color(0.62, 0.94, 1.0, 1.0),
				24,
				0.85,
				58.0
			)
		_run_state = _run_manager.get_run_state()
		var pre_spawned: Array[Vector2i] = diff["spawned_cells"]
		if not pre_spawned.is_empty():
			await _board_visual.animate_spawn(pre_spawned, _grid, cascade_speed)
		_board_visual.refresh_status_markers()
		var gravity_vector := _gravity.get_gravity_vector()
		var moves := GravityController.compact_grid(_grid, gravity_vector)
		await _board_visual.animate_gravity(moves, cascade_speed)
		var refill_cells := _logic.refill(_grid)
		await _board_visual.animate_spawn(refill_cells, _grid, cascade_speed)
		await _wait_scoring_delay(0.06, cascade_speed)
		if cascade_depth >= 2:
			_apply_cascade_bonuses(cascade_depth)
	if cascade_depth >= MAX_CASCADE_STEPS:
		push_error("Cascade resolution did not stabilize within %d steps." % MAX_CASCADE_STEPS)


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
	var relic_bonus := RelicEffects.cascade_charge_bonus(_run_state)
	var total_bonus := relic_bonus + _floor_cascade_bonus + _run_state.cascade_charge_perk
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


func _animate_group_score_logs(
	logs: Array[Dictionary],
	match_group: MatchThreeLogic.MatchGroup,
	cascade_depth: int,
	speed: float = 1.0
) -> void:
	if logs.is_empty():
		return
	var score_data: Dictionary = {}
	for entry in logs:
		if str(entry.get("event", "")) == "score_calculated":
			score_data = entry
	if score_data.is_empty():
		return
	var center := Vector3(0.0, 1.5, 0.0)
	if _grid != null and match_group != null and not match_group.cells.is_empty():
		center = Vector3.ZERO
		for cell in match_group.cells:
			center += _board_visual.cell_to_world_global(cell)
		center /= float(match_group.cells.size())
		center.y += 0.9
	if bool(score_data.get("blocked", false)):
		_fx.float_text_at_world(center, "СЛАБО: 0", Color(1.0, 0.55, 0.35, 1.0), 30, 0.9, 70.0)
		_hud.show_formula(0, 0, 0, 0)
		await _wait_scoring_delay(0.12, speed)
		return
	var base_chips := int(score_data.get("base_chips", 0))
	var base_mult := int(score_data.get("base_mult", 1))
	var running_chips := base_chips
	var running_mult := float(base_mult)
	var score := int(score_data.get("score", 0))
	var card_count := int(score_data.get("card_count", 0))
	_hud.set_score_numbers(running_chips, running_mult)
	_sfx.play_score_tick(false, 0)
	await _wait_scoring_delay(0.07, speed)
	var step_index := 0
	for entry in logs:
		var event_name := str(entry.get("event", ""))
		if event_name == "card_triggered":
			var card_id := StringName(str(entry.get("card_id", "")))
			var card_chips := int(entry.get("chips", 0))
			var card_mult := int(entry.get("mult", 0))
			var entry_color := int(entry.get("color", -1))
			var card_color := Color(1.0, 0.81, 0.46, 1.0)
			if entry_color >= 0:
				card_color = PieceVisual.color_for(entry_color)
			running_chips += card_chips
			running_mult += card_mult
			_hud.set_score_numbers(running_chips, running_mult)
			var pulse_ids: Array[StringName] = [card_id]
			_hud.pulse_cards(pulse_ids)
			var parts: Array[String] = []
			if card_chips > 0:
				parts.append("+%d СИЛЫ" % card_chips)
			if card_mult > 0:
				parts.append("+%d К МНОЖИТЕЛЮ" % card_mult)
			if parts.is_empty():
				parts.append("ЭФФЕКТ")
			var popup_offset := Vector3(
				float((step_index % 2) * 2 - 1) * 0.45,
				0.3 + 0.12 * float(step_index % 3),
				0.2
			)
			_fx.float_text_at_world(
				center + popup_offset,
				"%s %s" % [str(entry.get("display_name", "")).to_upper(), " ".join(parts)],
				card_color,
				20,
				0.75,
				48.0
			)
			_sfx.play_score_tick(card_mult > 0 and card_chips == 0, step_index)
			step_index += 1
			await _wait_scoring_delay(0.11, speed)
		elif event_name == "color_set_bonus":
			var bonus_chips := int(entry.get("chips", 0))
			var bonus_mult := int(entry.get("mult", 0))
			running_chips += bonus_chips
			running_mult += bonus_mult
			_hud.set_score_numbers(running_chips, running_mult)
			var bonus_color_value := int(entry.get("color", -1))
			var bonus_color := Color(1.0, 0.81, 0.46, 1.0)
			if bonus_color_value >= 0:
				bonus_color = PieceVisual.color_for(bonus_color_value)
			var bonus_parts: Array[String] = []
			if bonus_chips > 0:
				bonus_parts.append("+%d СИЛЫ" % bonus_chips)
			if bonus_mult > 0:
				bonus_parts.append("+%d МНОЖ" % bonus_mult)
			_fx.float_text_at_world(
				center + Vector3(0.0, 0.95, 0.0),
				"ЦВЕТОВАЯ СИНЕРГИЯ x%d %s" % [int(entry.get("count", 0)), " ".join(bonus_parts)],
				bonus_color,
				22,
				0.82,
				54.0
			)
			_sfx.play_score_tick(bonus_mult > 0 and bonus_chips == 0, step_index)
			await _wait_scoring_delay(0.1, speed)
		elif event_name == "alternation_bonus":
			var rhythm_chips := int(entry.get("chips", 0))
			var rhythm_mult := int(entry.get("mult", 0))
			running_chips += rhythm_chips
			running_mult += rhythm_mult
			_hud.set_score_numbers(running_chips, running_mult)
			var rhythm_parts: Array[String] = []
			if rhythm_chips > 0:
				rhythm_parts.append("+%d СИЛЫ" % rhythm_chips)
			if rhythm_mult > 0:
				rhythm_parts.append("+%d МНОЖ" % rhythm_mult)
			_fx.float_text_at_world(
				center + Vector3(0.0, 1.2, 0.0),
				"РИТМ x%d %s" % [int(entry.get("alternations", 0)), " ".join(rhythm_parts)],
				Color(1.0, 0.62, 0.96, 1.0),
				22,
				0.82,
				54.0
			)
			_sfx.play_score_tick(rhythm_mult > 0 and rhythm_chips == 0, step_index)
			await _wait_scoring_delay(0.1, speed)
		elif event_name == "engine_multiplier":
			running_mult = float(entry.get("mult", running_mult))
			_hud.set_score_numbers(running_chips, running_mult)
			var engine_ids: Array[StringName] = []
			if bool(entry.get("thermal", false)): engine_ids.append(&"thermal_reactor")
			if float(entry.get("discharge", 1.0)) > 1.0: engine_ids.append(&"condenser")
			_hud.pulse_cards(engine_ids)
			_fx.float_text_at_world(center + Vector3.UP, "ДВИГАТЕЛЬ ×%.2f" % float(entry.get("factor", 1.0)), Color(1.0, 0.7, 0.32), 26, 0.85, 60.0)
			_sfx.play_score_tick(true, step_index)
			await _wait_scoring_delay(0.14, speed)
		elif event_name == "card_effect":
			var status_value: Variant = entry.get("status_cells", [])
			if status_value is Array:
				var status_cells: Array = status_value
				if not status_cells.is_empty():
					_play_freeze_applied_fx(status_cells)
					await _wait_scoring_delay(0.1, speed)
			var special_kind_text := str(entry.get("special_kind", ""))
			if not special_kind_text.is_empty():
				var marked_value: Variant = entry.get("affected_cells", [])
				if marked_value is Array:
					var marked_cells: Array = marked_value
					var special_color := PieceVisual.special_color_for(StringName(special_kind_text))
					for marked_value_cell in marked_cells:
						if marked_value_cell is Vector2i:
							var marked_cell: Vector2i = marked_value_cell
							_fx.spawn_ring(
								_board_visual.cell_to_world_global(marked_cell) + Vector3.UP * 0.08,
								special_color,
								0.75,
								0.24
							)
	_hud.set_score_numbers(running_chips, running_mult)
	_hud.show_formula(running_chips, running_mult, score, card_count)
	var cascade_scale := float(score_data.get("cascade_scale", 1.0))
	var center_color := Color(1.0, 0.86, 0.5, 1.0)
	if score >= 300:
		center_color = Color(0.66, 0.96, 0.7, 1.0)
	var formula_text := "%d × %s → +%d" % [running_chips, UiStyle.format_multiplier(running_mult), score]
	var score_notes: Array[String] = []
	if bool(score_data.get("banned", false)):
		score_notes.append("ТАБУ ×0.5")
	if bool(score_data.get("weak_group", false)):
		score_notes.append("МАЛАЯ ГРУППА ×%.2f" % float(score_data.get("group_scale", 1.0)))
	if int(score_data.get("glass_scale", 1)) > 1:
		score_notes.append("СТЕКЛО ×2")
	if cascade_scale > 1.0:
		score_notes.append("РАЗГОН ×%.2f" % cascade_scale)
	elif cascade_scale < 1.0:
		score_notes.append("ОСТЫВАНИЕ ×%.2f" % cascade_scale)
	if not score_notes.is_empty():
		formula_text += "\n" + " · ".join(score_notes)
	_fx.float_text_at_world(center, formula_text, center_color, 30, 0.98, 92.0)
	if score > 0:
		_fx.spawn_ring(center, center_color, 0.85 if score < 300 else 1.25, 0.26)
		_fx.spawn_sparkle(center, center_color, 3)
	_sfx.play_score_total(cascade_depth, score)
	if score >= 300:
		_screen_fx.pulse_flash(center_color, 0.1, 0.2)
	if score >= 500:
		_fx.show_banner("МЕГА-ХОД!", Color(0.66, 0.96, 0.7, 1.0))
		_fx.spawn_ring(center, Color(1.0, 0.95, 0.5, 1.0), 1.9, 0.36)
		_fx.spawn_burst(center, Color(1.0, 0.9, 0.35, 1.0), 1.35)
		_screen_fx.pulse_flash(Color(0.66, 0.96, 0.7, 1.0), 0.16, 0.24)
		_screen_fx.pulse_warp(0.35, 0.32)
		_camera_rig.shake(0.12, 0.18)
	if score > 0:
		_run_manager.add_score(score)
	await _wait_scoring_delay(0.14, speed)


func _wait_scoring_delay(seconds: float, speed: float = 1.0) -> void:
	if seconds <= 0.0:
		return
	var duration := seconds / maxf(speed, 0.2)
	if _fast_resolving:
		duration *= 0.3
	if DisplayServer.get_name() == "headless":
		duration = minf(duration, 0.005)
	if duration <= 0.0:
		return
	await get_tree().create_timer(duration).timeout


func _play_card_logs_fx(logs: Array[Dictionary], match_group: MatchThreeLogic.MatchGroup) -> void:
	var triggered_ids: Array[StringName] = []
	var triggered: Dictionary = {}
	var score_data: Dictionary = {}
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
						"chips": 0,
						"mult": 0,
					}
					triggered_ids.append(card_id)
				var item: Dictionary = triggered[card_id]
				item["count"] = int(item["count"]) + 1
				item["chips"] = int(item["chips"]) + int(entry.get("chips", 0))
				item["mult"] = int(item["mult"]) + int(entry.get("mult", 0))
			"score_calculated":
				score_data = entry
			"card_effect":
				var status_value: Variant = entry.get("status_cells", [])
				if status_value is Array:
					var status_cells: Array = status_value
					if not status_cells.is_empty():
						_play_freeze_applied_fx(status_cells)
				var special_kind_text := str(entry.get("special_kind", ""))
				if not special_kind_text.is_empty():
					var marked_value: Variant = entry.get("affected_cells", [])
					if marked_value is Array:
						var marked_cells: Array = marked_value
						var special_color := PieceVisual.special_color_for(StringName(special_kind_text))
						for marked_value_cell in marked_cells:
							if marked_value_cell is Vector2i:
								var marked_cell: Vector2i = marked_value_cell
								_fx.spawn_burst(
									_board_visual.cell_to_world_global(marked_cell) + Vector3.UP * 0.2,
									special_color,
									0.28
								)
	if not triggered_ids.is_empty():
		_hud.pulse_cards(triggered_ids)
	var center := Vector3.ZERO
	if _grid != null and match_group != null and not match_group.cells.is_empty():
		for cell in match_group.cells:
			center += _board_visual.cell_to_world_global(cell)
		center /= float(match_group.cells.size())
		center.y += 0.9
	else:
		center = Vector3(0.0, 1.5, 0.0)
	if bool(score_data.get("blocked", false)):
		_fx.float_text_at_world(center, "СЛАБО: 0", Color(1.0, 0.55, 0.35, 1.0), 30, 0.9, 70.0)
		_hud.show_formula(0, 0, 0, 0)
		return
	if score_data.is_empty():
		return
	var chips := int(score_data.get("chips", 0))
	var mult := int(score_data.get("mult", 0))
	var score := int(score_data.get("score", 0))
	var card_count := int(score_data.get("card_count", 0))
	_hud.show_formula(chips, mult, score, card_count)
	var cascade_scale := float(score_data.get("cascade_scale", 1.0))
	var center_color := Color(1.0, 0.86, 0.5, 1.0)
	if score >= 300:
		center_color = Color(0.66, 0.96, 0.7, 1.0)
	var formula_text := "СИЛА %d × МНОЖ %d → +%d" % [chips, mult, score]
	if bool(score_data.get("banned", false)):
		formula_text += " (ТАБУ -50%)"
	if cascade_scale > 1:
		formula_text = "СИЛА %d x МНОЖИТЕЛЬ %d / КАСКАД %d = %d" % [
			chips,
			mult,
			cascade_scale,
			score,
		]
		if bool(score_data.get("banned", false)):
			formula_text += " (ТАБУ -50%)"
	elif cascade_scale < 1:
		formula_text = "СИЛА %d x МНОЖИТЕЛЬ %d x ОСТЫВАНИЕ %.2f = %d" % [
			chips,
			mult,
			cascade_scale,
			score,
		]
	_fx.float_text_at_world(center, formula_text, center_color, 30, 0.98, 92.0)
	if score > 0:
		_fx.spawn_ring(center, center_color, 0.85 if score < 300 else 1.25, 0.26)
		_fx.spawn_sparkle(center, center_color, 3)
	if score >= 300:
		_screen_fx.pulse_flash(center_color, 0.1, 0.2)
	if score >= 500:
		_fx.show_banner("МЕГА-ХОД!", Color(0.66, 0.96, 0.7, 1.0))
		_fx.spawn_ring(center, Color(1.0, 0.95, 0.5, 1.0), 1.9, 0.36)
		_fx.spawn_burst(center, Color(1.0, 0.9, 0.35, 1.0), 1.35)
		_screen_fx.pulse_flash(Color(0.66, 0.96, 0.7, 1.0), 0.16, 0.24)
		_screen_fx.pulse_warp(0.35, 0.32)
		_camera_rig.shake(0.12, 0.18)
	var popup_index := 0
	for card_id in triggered_ids:
		if popup_index >= 4:
			break
		var item: Dictionary = triggered[card_id]
		var card_count_value := int(item["count"])
		var parts: Array[String] = []
		var chips_value := int(item["chips"])
		var mult_value := int(item["mult"])
		if chips_value > 0:
			parts.append("+%d СИЛЫ" % chips_value)
		if mult_value > 0:
			parts.append("+%d К МНОЖИТЕЛЮ" % mult_value)
		if parts.is_empty():
			continue
		var card_name := str(item["name"]).to_upper()
		if card_count_value > 1:
			card_name += " x%d" % card_count_value
		var entry_color := int(item["color"])
		var card_color := Color(1.0, 0.81, 0.46, 1.0)
		if entry_color >= 0:
			card_color = PieceVisual.color_for(entry_color)
		var popup_position := Vector3(
			-2.1 + float(popup_index % 2) * 2.4,
			1.6,
			2.2 - float(popup_index / 2) * 0.8
		)
		_fx.float_text_at_world(
			popup_position,
			"%s %s" % [card_name, " ".join(parts)],
			card_color,
			19,
			0.9,
			55.0
		)
		popup_index += 1


func _reset_turn_combo() -> void:
	if _run_state != null:
		_run_state.begin_engine_turn()
	_hud.set_combo_heat(0, 0)
	_turn_combo_hits = 0
	_turn_combo_colors = {}
	_turn_cascade_depth = 0
	_turn_score_groups.clear()
	_turn_score_before = _run_state.run_score if _run_state != null else 0


func _play_freeze_applied_fx(cells: Array) -> void:
	var frozen_count := 0
	for cell_value in cells:
		if not cell_value is Vector2i:
			continue
		var cell: Vector2i = cell_value
		var world := _board_visual.cell_to_world_global(cell)
		_fx.spawn_burst(world + Vector3.UP * 0.55, Color(0.55, 0.92, 1.0, 1.0), 0.85)
		_fx.spawn_ring(world + Vector3.UP * 0.08, Color(0.55, 0.92, 1.0, 1.0), 1.15, 0.34)
		_fx.float_text_at_world(
			world + Vector3.UP * 1.15,
			"ПОКРЫТО ИНЕЕМ!",
			Color(0.72, 0.96, 1.0, 1.0),
			22,
			0.82,
			50.0
		)
		frozen_count += 1
	if frozen_count <= 0:
		return
	var piece_word := "ФИШЕК"
	if frozen_count == 1:
		piece_word = "ФИШКА"
	elif frozen_count <= 4:
		piece_word = "ФИШКИ"
	var verb := "ПОКРЫТА" if frozen_count == 1 else "ПОКРЫТЫ"
	_screen_fx.pulse_flash(Color(0.55, 0.9, 1.0, 1.0), 0.12, 0.22)
	_sfx.play(&"freeze")
	_hud.show_message(
		"ИНЕЙ: %d %s %s НА %d ХОДА - +20 ОЧКОВ ПРИ СБОРЕ" % [
			frozen_count,
			piece_word,
			verb,
			DeckManager.FREEZE_TURNS,
		],
		2.4
	)


func _play_combo_fx(
	matches: Array[MatchThreeLogic.MatchGroup],
	cascade_depth: int,
	distinct_colors: int,
	multi_color_step: bool,
	step_groups: int,
	step_distinct_colors: int
) -> void:
	var combo_level := maxi(_turn_combo_hits, cascade_depth)
	if combo_level < 2 and multi_color_step:
		combo_level = 2
	if combo_level < 2:
		return
	var depth_extra := maxi(cascade_depth - 1, 0)
	var cascade_color := _cascade_effect_color(cascade_depth)
	var banner_color := cascade_color
	if distinct_colors >= 3:
		banner_color = Color(1.0, 0.86, 0.35, 1.0)
	elif distinct_colors >= 2:
		banner_color = Color(1.0, 0.62, 0.96, 1.0)
	var banner_size := 36 + mini(combo_level, 8) * 4 + mini(depth_extra, 6) * 3
	var combo_bonus := _combo_score_bonus(step_groups, step_distinct_colors)
	_fx.show_banner(
		_combo_banner_text(combo_level, distinct_colors, cascade_depth),
		banner_color,
		banner_size,
		1.05 + 0.04 * float(mini(combo_level, 8)),
		42.0 + 4.0 * float(mini(depth_extra, 6))
	)
	var center := Vector3(0.0, 0.55, 0.0)
	if cascade_depth >= 2:
		_fx.float_text_at_world(
			center + Vector3(0.0, 1.65, 0.0),
			"ГЛУБИНА КАСКАДА x%d" % cascade_depth,
			cascade_color,
			24 + mini(depth_extra, 6) * 4,
			0.9,
			58.0 + 6.0 * float(mini(depth_extra, 5))
		)
	if combo_bonus > 0:
		_fx.float_text_at_world(
			Vector3(0.0, 1.8, 0.0),
			"КОМБО +%d" % combo_bonus,
			banner_color,
			26,
			0.95,
			66.0
		)
	var strength := float(mini(combo_level, 10)) + float(mini(depth_extra, 6)) * 0.5
	if distinct_colors >= 2 or cascade_depth >= 2:
		for match_group in matches:
			var group_color := PieceVisual.color_for(match_group.piece_type)
			var group_center := Vector3.ZERO
			for cell in match_group.cells:
				group_center += _board_visual.cell_to_world_global(cell)
			group_center /= float(match_group.cells.size())
			group_center.y += 0.55
			_fx.spawn_ring(group_center, group_color, 1.5 + 0.22 * strength, 0.44)
			_fx.spawn_burst(group_center, group_color, 1.0 + 0.16 * strength)
			if cascade_depth >= 2:
				_fx.spawn_ring(
					group_center,
					cascade_color,
					2.1 + 0.28 * strength,
					0.5
				)
				_fx.spawn_sparkle(group_center, Color(1.0, 1.0, 1.0, 1.0), 5 + mini(depth_extra, 5), 1.3)
	if cascade_depth >= 2:
		_fx.spawn_cascade_wave(Vector3(center.x, 0.1, center.z), cascade_depth, cascade_color)
		_fx.spawn_ring_burst(center, cascade_color, mini(2 + depth_extra, 6), 2.0 + 0.3 * float(depth_extra))
	_fx.spawn_ring(center, banner_color, 2.2 + 0.35 * strength, 0.46 + 0.03 * strength)
	_fx.spawn_burst(center, banner_color, 0.9 + 0.22 * strength)
	_fx.spawn_burst(center, Color(1.0, 0.96, 0.72, 1.0), 0.7 + 0.16 * strength)
	_camera_rig.shake(0.16 + 0.04 * strength, 0.24 + 0.025 * strength)
	_camera_rig.play_zoom_punch(0.22 + 0.065 * strength, 0.3 + 0.028 * strength)
	_screen_fx.pulse_aberration(0.005 + 0.0024 * strength, 0.28 + 0.04 * strength)
	_screen_fx.pulse_flash(banner_color, 0.11 + 0.035 * strength, 0.24 + 0.02 * strength)
	_screen_fx.pulse_warp(0.34 + 0.14 * strength, 0.36 + 0.04 * strength)
	if cascade_depth >= 3:
		var deep_color := _cascade_effect_color(cascade_depth)
		_fx.spawn_ring(center, deep_color, 3.6 + 0.35 * float(depth_extra), 0.6)
		_fx.spawn_ring(center, Color(1.0, 1.0, 1.0, 0.88), 4.6 + 0.42 * float(depth_extra), 0.48)
		_fx.spawn_burst(center + Vector3.UP * 0.15, deep_color, 1.45 + 0.2 * float(depth_extra))
		_screen_fx.pulse_flash(Color(1.0, 0.95, 0.86, 1.0), 0.2 + 0.035 * float(depth_extra), 0.3)
		_screen_fx.pulse_warp(0.9 + 0.12 * float(depth_extra), 0.48 + 0.04 * float(depth_extra))
	if distinct_colors >= 3:
		_fx.spawn_ring(center, Color(1.0, 1.0, 1.0, 0.95), 3.2, 0.58)
		_fx.spawn_burst(center, Color(1.0, 0.45, 0.95, 1.0), 1.4)
		_screen_fx.pulse_flash(Color(1.0, 0.95, 1.0, 1.0), 0.22, 0.32)
		_screen_fx.pulse_warp(0.95, 0.52)


func _combo_banner_text(combo_level: int, distinct_colors: int, cascade_depth: int) -> String:
	if distinct_colors >= 3:
		return "РАДУЖНОЕ КОМБО x%d!" % combo_level
	if distinct_colors >= 2:
		return "ЦВЕТНОЕ КОМБО x%d!" % combo_level
	if cascade_depth >= 2:
		return "КАСКАД x%d!" % cascade_depth
	if combo_level >= 4:
		return "БЕЗУМНОЕ КОМБО x%d!" % combo_level
	return "КОМБО x%d!" % combo_level


func _combo_score_bonus(step_groups: int, distinct_colors: int) -> int:
	if step_groups < 2 and distinct_colors < 2:
		return 0
	if _run_state != null:
		return _run_state.combo_score_bonus(step_groups, distinct_colors)
	return 15 * maxi(step_groups - 1, 0) + 25 * maxi(distinct_colors - 1, 0)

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
	_hud.show_message("ЧТО-ТО ЩЁЛКНУЛО В ЖУРНАЛЕ")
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
	if _is_resolving or _run_state == null:
		return
	if _modal_open and not _main_menu.visible:
		return
	if _tutorial_screen.is_open():
		return
	_modal_open = true
	_clear_selection()
	_tutorial_screen.show_tutorial(_tutorial_pages())
	_update_input_state()


func _on_tutorial_closed() -> void:
	if _main_menu.visible:
		_modal_open = true
		_refresh_menu_if_visible()
	else:
		_modal_open = false
	var was_first_tutorial := _meta != null and not bool(_meta.tutorial_seen)
	if _meta != null and not bool(_meta.tutorial_seen):
		_meta.mark_tutorial_seen()
	_update_input_state()
	if was_first_tutorial and not _main_menu.visible and _floor_data != null \
			and _floor_data.floor_number == 1 and _can_player_act():
		_refresh_all_hud()




func _tutorial_pages() -> Array[Dictionary]:
	var pages: Array[Dictionary] = [
		{
			"title": "ЦЕЛЬ ЗАБЕГА",
			"body": "ПЕРЕД СТАРТОМ ВЫБИРАЕШЬ КОЛОДУ И СТАВКУ; В ЗАБЕГЕ 12 ЭТАЖЕЙ, БОССЫ НА 4-М, 8-М И 12-М; НА КАЖДОМ ЭТАЖЕ НУЖНО НАБРАТЬ ЦЕЛЬ ПО ОЧКАМ ЗА ОТВЕДЁННЫЕ ХОДЫ; НЕ ДОБРАЛ ЦЕЛЬ - ЗАБЕГ ЗАВЕРШЁН; НА ЭТАЖАХ 2, 6 И 10 ТЕБЯ ЖДЁТ ДИЛЕММА, А ПОСЛЕ БОССА ИЛИ МИНИ-БОССА - НАГРАДА, ПОСЛЕ БОССА ЕЩЁ И МАГАЗИН; ЗАТЕМ ВЫБИРАЕШЬ ДВЕРЬ: ОБЫЧНЫЙ ЭТАЖ, МИНИ-БОССА ИЛИ ПРОПУСК С ТЕГОМ",
			"hint": "ВВЕРХУ: АКТ, ЭТАЖ, ЗОЛОТО, ТОЧКИ ХОДОВ, ОЧКИ И ПРАВИЛА ЭТАЖА",
		},
		{
			"title": "КАК СОБИРАТЬ ОЧКИ",
			"body": "МЕНЯЙ МЕСТАМИ ДВЕ СОСЕДНИЕ ФИШКИ: КЛИКНИ ПО ОДНОЙ, ПОТОМ ПО ДРУГОЙ ИЛИ ПОТЯНИ ФИШКУ МЫШКОЙ; ХОД НЕ СОВЕРШАЕТСЯ СРАЗУ: ПОЯВЛЯЕТСЯ ПРЕДПРОСМОТР С КАРТАМИ И ИТОГОМ, ЕГО НУЖНО ПОДТВЕРДИТЬ КНОПКОЙ ИЛИ SPACE, А ESC ИЛИ ПРАВАЯ КНОПКА МЫШИ ОТМЕНЯЮТ; ГРУППА 3+ ФИШЕК ДАЁТ СИЛУ: 3 = 30, 4 = 60, 5+ = 100; ОЧКИ = СИЛА x МНОЖИТЕЛЬ; КАРТЫ ДОБАВЛЯЮТ СИЛУ ИЛИ МНОЖИТЕЛЬ ПО ОЧЕРЕДИ",
			"hint": "ВЫБЕРИ ОБМЕН, ИЗУЧИ ПРОГНОЗ И ТОЛЬКО ПОТОМ ПОДТВЕРДИ ХОД",
		},
		{
			"title": "КОЛОДА - ТВОЯ СБОРКА",
			"body": "СПИСОК КАРТ И РЕЛИКВИЙ ВСЕГДА ВИДЕН СЛЕВА; КОЛОДА ВМЕЩАЕТ ШЕСТЬ КАРТ, ПОЭТОМУ КАЖДЫЙ ВЫБОР ВАЖЕН; КРАСНЫЕ КАРТЫ ДОБАВЛЯЮТ МНОЖИТЕЛЬ, ЖЁЛТЫЕ - СИЛУ, СИНИЕ ДАЮТ СИЛУ И МНОЖИТЕЛЬ ЗА ИНЕЙ, ЗЕЛЁНЫЕ ДАЮТ СИЛУ И БОНУСЫ ЗА КАСКАДЫ, ФИОЛЕТОВЫЕ ДАЮТ ЗАРЯД РЫЧАГА, ОРАНЖЕВЫЕ УБИРАЮТ СЛУЧАЙНЫЕ ФИШКИ; ТРИ КАРТЫ ОДНОГО ЦВЕТА ДАЮТ СИНЕРГИЮ, А ЧЕРЕДОВАНИЕ КАРТ СИЛЫ И МНОЖИТЕЛЯ В ПОРЯДКЕ КОЛОДЫ ДАЁТ БОНУС РИТМА; КОПИИ ОДНОЙ КАРТЫ СРАБАТЫВАЮТ НЕ БОЛЬШЕ ДВУХ РАЗ, ЛИШНИЕ ДУБЛИКАТЫ СЛИВАЙ В МАГАЗИНЕ; В НАГРАДЕ И МАГАЗИНЕ ПИШЕТСЯ, СКОЛЬКО ОЧКОВ ДАСТ СОВПАДЕНИЕ НУЖНОГО РАЗМЕРА",
			"hint": "СОБИРАЙ ОДИН-ДВА ЦВЕТА КАРТ, ЧТОБЫ СИЛА И МНОЖИТЕЛЬ РОСЛИ ВМЕСТЕ",
		},
		{
			"title": "КОЛОДЫ, СТАВКИ И НАГРАДЫ",
			"body": "У КАЖДОЙ СТАРТОВОЙ КОЛОДЫ СВОЯ ОСОБЕННОСТЬ И СВОИ ШТРАФЫ СТАВОК; СЛЕДУЮЩАЯ КОЛОДА ОТКРЫВАЕТСЯ ПОСЛЕ ПОБЕДЫ НА ПРЕДЫДУЩЕЙ, А СЛЕДУЮЩАЯ СТАВКА - ПОСЛЕ ПОБЕДЫ НА ПРЕДЫДУЩЕЙ СТАВКЕ ЭТОЙ ЖЕ КОЛОДЫ; НА ВЫСОКИХ СТАВКАХ РАСТЁТ ЦЕЛЬ И ДОБАВЛЯЮТСЯ ШТРАФЫ ПО ХОДАМ, ЗАРЯДАМ ИЛИ ЗОЛОТУ - У КАЖДОЙ КОЛОДЫ ПО-РАЗНОМУ; МИНИ-БОССЫ НЕСУТ ПРОКЛЯТИЕ, А НА ЭТАЖАХ ВСТРЕЧАЮТСЯ БЛАГОСЛОВЕНИЯ И ПРОКЛЯТИЯ",
			"hint": "ЗА НОВЫЕ ПРОЙДЕННЫЕ СТАВКИ ДАЮТ ВАЛЮТУ МАСТЕРСКОЙ И ТИТУЛЫ В ПРОФИЛЬ",
		},
		{
			"title": "РЫЧАГ, ПРАВИЛА, БОССЫ",
			"body": "РЫЧАГ СБОКУ СПРАВА ОТ АППАРАТА ПОВОРАЧИВАЕТ СТОЛ НА 90 ГРАДУСОВ, СДУВАЕТ КРАЙНЮЮ ЛИНИЮ, ПЕРЕСЫПАЕТ ФИШКИ К НОВОМУ КРАЮ И ЗАПОЛНЯЕТ ОСВОБОДИВШИЕСЯ КЛЕТКИ; ЭТО ХОД И 1 ЗАРЯД, ОБЫЧНО 1 РАЗ ЗА ЭТАЖ; ПРАВИЛА ЭТАЖА ПОКАЗАНЫ КОРОТКИМИ ПЛАШКАМИ ВВЕРХУ - НАВЕДИ НА ПЛАШКУ, ЧТОБЫ ПРОЧИТАТЬ ПРАВИЛО; БОССЫ МОГУТ ЗАПРЕТИТЬ ЦВЕТ (КРАСНЫЕ КОЛЬЦА НА ФИШКАХ), ПОКРЫТЬ ФИШКИ ИНЕЕМ, ВКЛЮЧИТЬ ГНИЛЬ ИЛИ ДОБАВИТЬ ПРОКЛЯТИЕ; Z - ОТМЕНА, ДВЕ ЗА ЗАБЕГ; ESC - МЕНЮ И ВОЗВРАТ ИЗ НЕГО",
			"hint": "ПРОБУЙ РАЗНЫЕ ЦВЕТА КАРТ - КАЖДЫЙ ЗАБЕГ СОБИРАЕТСЯ ПО-НОВОМУ",
		},
		{
			"title": "ИНЕЙ И КОМБО",
			"body": "ИНЕЙ НЕ МЕШАЕТ ДВИЖЕНИЮ И ПАДЕНИЮ ФИШЕК; ЕСЛИ ГРУППА ОЧИЩАЕТ КЛЕТКУ С ИНЕЕМ, ТЫ ПОЛУЧАЕШЬ +20 ОЧКОВ; СИНИЕ КАРТЫ ПОКРЫВАЮТ ИНЕЕМ СЛУЧАЙНЫЕ КЛЕТКИ НА 2 ХОДА; ЕСЛИ ЗА ОДИН ХОД СОБИРАЮТСЯ ГРУППЫ РАЗНЫХ ЦВЕТОВ ИЛИ ИДЁТ КАСКАД - РАСТЁТ КОМБО И ДАЁТ БОНУСНЫЕ ОЧКИ, А ЗВУК И ЭФФЕКТЫ СТАНОВЯТСЯ ЯРЧЕ",
			"hint": "НАВЕДИ НА КЛЕТКУ С ИНЕЕМ - УВИДИШЬ, СКОЛЬКО ХОДОВ ОН ДЕЙСТВУЕТ",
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


func _is_pre_boss_shop_floor() -> bool:
	if _floor_data == null or _run_manager == null:
		return false
	if _floor_data.floor_type == FloorData.FloorType.BOSS:
		return false
	var next_floor := _floor_data.floor_number + 1
	if next_floor > _run_manager.max_floors:
		return false
	return next_floor % FloorGenerator.BOSS_FLOOR_INTERVAL == 0


func _open_shop() -> void:
	if _run_state == null or _floor_data == null:
		return
	_modal_open = true
	_shop_reroll_count = 0
	_shop_free_rerolls_left = _run_state.free_shop_rerolls_per_shop
	_prune_pinned_shop_offers()
	_shop_offers = _build_shop_offers_for_reroll(_shop_reroll_count)
	_clear_selection()
	_update_input_state()
	_refresh_shop_screen()
	_save_active_run()


func _generate_shop_offers(reroll_index: int) -> Array[RewardOffer]:
	var shop_rng := RandomNumberGenerator.new()
	shop_rng.seed = hash([
		_run_state.run_seed,
		_floor_data.floor_number,
		"shop",
		reroll_index,
	])
	return _reward_table.generate_shop_options(
		shop_rng,
		_floor_data.floor_number,
		_run_state
	)


func _build_shop_offers_for_reroll(reroll_index: int) -> Array[RewardOffer]:
	var generated := _generate_shop_offers(reroll_index)
	var offers: Array[RewardOffer] = []
	for pinned in _pinned_shop_offers:
		if offers.size() >= RewardTable.REWARD_OPTION_COUNT:
			break
		if _find_offer_by_key(offers, _offer_key(pinned)) < 0:
			offers.append(RewardOffer.from_dict(pinned.to_dict()))
	for offer in generated:
		if offers.size() >= RewardTable.REWARD_OPTION_COUNT:
			break
		if _find_offer_by_key(offers, _offer_key(offer)) >= 0:
			continue
		offers.append(offer)
	return offers


func _offer_key(offer: RewardOffer) -> String:
	return "%d|%s|%s" % [int(offer.type), String(offer.id), str(offer.payload)]


func _find_offer_by_key(offers: Array[RewardOffer], key: String) -> int:
	for index in offers.size():
		if _offer_key(offers[index]) == key:
			return index
	return -1


func _is_offer_pinned(offer: RewardOffer) -> bool:
	return _find_offer_by_key(_pinned_shop_offers, _offer_key(offer)) >= 0


func _prune_pinned_shop_offers() -> void:
	if _run_state == null:
		_pinned_shop_offers.clear()
		return
	var remaining: Array[RewardOffer] = []
	for offer in _pinned_shop_offers:
		match offer.type:
			RewardOffer.Type.RELIC:
				if _run_state.relic_ids.has(offer.id) or _run_state.is_relic_full():
					continue
			RewardOffer.Type.UPGRADE:
				var from_id := StringName(str(offer.payload.get("from", "")))
				if from_id == &"" or not _run_state.deck.has(from_id):
					continue
			_:
				pass
		remaining.append(offer)
	_pinned_shop_offers = remaining


func _refresh_shop_screen() -> void:
	if _run_state == null or _floor_data == null:
		return
	var entries: Array[Dictionary] = []
	for offer in _shop_offers:
		var price := _discounted_shop_price(offer)
		entries.append(_build_shop_offer_entry(offer, price, _is_offer_pinned(offer)))
	var reroll_cost := _shop_reroll_cost()
	var header_title := "МАГАЗИН ПЕРЕД БОССОМ" if _is_pre_boss_shop_floor() else "МАГАЗИН"
	var continue_text := "К БОССУ" if _is_pre_boss_shop_floor() else "СЛЕДУЮЩИЙ ЭТАЖ"
	_shop_screen.show_shop(
		entries,
		_run_state.gold,
		reroll_cost == 0 or _run_state.gold >= reroll_cost,
		_build_deck_summary_text(),
		reroll_cost,
		_build_cleanup_entries(),
		_build_deck_entries(),
		RunState.MAX_DECK_SIZE,
		header_title,
		continue_text
	)


func _cleanup_price(base_price: int) -> int:
	if _run_state == null or _floor_data == null:
		return base_price
	var price := base_price + maxi(_floor_data.floor_number - 1, 0) * 2
	var discounted := floori(float(price) * RelicEffects.shop_discount_multiplier(_run_state))
	return maxi(discounted, 1)


func _build_cleanup_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _run_state == null or _floor_data == null:
		return entries
	var order: Array[StringName] = []
	var counts: Dictionary = {}
	for card_id in _run_state.deck:
		if not counts.has(card_id):
			order.append(card_id)
		counts[card_id] = int(counts.get(card_id, 0)) + 1
	var remove_price := _cleanup_price(CLEANUP_REMOVE_BASE_PRICE)
	var merge_price := _cleanup_price(CLEANUP_MERGE_BASE_PRICE)
	for card_id in order:
		var card := CardCatalog.get_card(card_id)
		if card == null:
			continue
		var count := int(counts[card_id])
		var upgraded_id := RewardTable.upgraded_card_id(card_id)
		var mergeable := count >= 2 and (upgraded_id != &"" or _run_state.has_merge_pair(card_id))
		entries.append({
			"card_id": card_id,
			"name": card.display_name,
			"color": card.color,
			"count": count,
			"remove_price": remove_price,
			"can_remove": _run_state.deck.size() > 1 and _run_state.gold >= remove_price,
			"merge_price": merge_price,
			"mergeable": mergeable,
			"can_merge": mergeable and _run_state.gold >= merge_price,
		})
	return entries


func _build_deck_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _run_state == null or _floor_data == null:
		return entries
	var floor_number := _floor_data.floor_number
	var deck_size := _run_state.deck.size()
	for index in deck_size:
		var card_id := _run_state.deck[index]
		var card := CardCatalog.get_card(card_id)
		if card == null:
			continue
		var progress: Dictionary = _run_state.card_progress[index] \
			if index < _run_state.card_progress.size() else {}
		var merge_level := int(progress.get("merge_level", 0))
		var accent := UiStyle.card_accent(card.color, Color(0.66, 0.62, 0.86, 1.0)).lightened(0.04)
		var name_color := accent.lightened(0.18)
		entries.append({
			"index": index,
			"card_id": card.id,
			"name": card.display_name,
			"color": card.color,
			"accent": accent,
			"name_color": name_color,
			"badges": Hud._card_badges(card, merge_level),
			"description": DeckManager.card_description_with_progress(card, progress),
			"sell_price": RewardTable.card_sell_price(card_id, floor_number),
			"can_sell": deck_size > 1,
			"can_move_left": index > 0,
			"can_move_right": index < deck_size - 1,
		})
	return entries


func _on_shop_card_sell_requested(card_index: int) -> void:
	if _run_state == null or _floor_data == null or _run_state.deck.size() <= 1:
		return
	if card_index < 0 or card_index >= _run_state.deck.size():
		return
	var card_id := _run_state.deck[card_index]
	var sell_price := RewardTable.card_sell_price(card_id, _floor_data.floor_number)
	var removed_id := _run_state.remove_card_at(card_index)
	if removed_id == &"":
		return
	var card := CardCatalog.get_card(removed_id)
	var card_name := card.display_name.to_upper() if card != null else str(removed_id).to_upper()
	_run_state.add_gold(sell_price)
	_hud.show_message("%s ПРОДАНА: +%d ЗОЛОТА" % [card_name, sell_price])
	_after_cleanup_change()


func _on_shop_card_move_requested(from_index: int, to_index: int) -> void:
	if _run_state == null or _floor_data == null:
		return
	if not _run_state.move_card(from_index, to_index):
		return
	_run_state = _run_manager.get_run_state()
	_refresh_shop_screen()
	_save_active_run()
	_sfx.play(&"slot")


func _on_shop_card_remove_requested(card_id: StringName) -> void:
	if _run_state == null or _floor_data == null or _run_state.deck.size() <= 1:
		return
	if not _run_state.remove_card(card_id):
		_refresh_shop_screen()
		return
	_after_cleanup_change()


func _on_shop_card_merge_requested(card_id: StringName) -> void:
	if _run_state == null or _floor_data == null:
		return
	var upgraded_id := RewardTable.upgraded_card_id(card_id)
	if upgraded_id == &"" and not _run_state.has_merge_pair(card_id):
		_refresh_shop_screen()
		return
	var price := _cleanup_price(CLEANUP_MERGE_BASE_PRICE)
	if not _run_state.spend_gold(price):
		_refresh_shop_screen()
		return
	if not _run_state.merge_cards(card_id, upgraded_id):
		_run_state.add_gold(price)
		_refresh_shop_screen()
		return
	_after_cleanup_change()


func _after_cleanup_change() -> void:
	_run_state = _run_manager.get_run_state()
	if _run_state != null:
		_mutations.recompute_from_ids(_run_state.deck)
		_sync_gravity_from_state()
	_refresh_all_hud()
	_refresh_shop_screen()
	_save_active_run()
	_sfx.play_cash()


func _discounted_shop_price(offer: RewardOffer) -> int:
	if _run_state == null or _floor_data == null:
		return RewardTable.offer_price(offer, 1)
	var base_price := RewardTable.offer_price(offer, _floor_data.floor_number, _run_state)
	var discounted := floori(float(base_price) * RelicEffects.shop_discount_multiplier(_run_state))
	return maxi(discounted, 1)


func _build_shop_offer_entry(offer: RewardOffer, price: int, pinned: bool = false) -> Dictionary:
	var accent := Color(1.0, 0.81, 0.46, 1.0)
	var kind := "НАГРАДА"
	var badges := ""
	var synergy := ""
	var icon_color := -1
	var card_id: StringName = offer.id
	var tier := 0
	var effect_type: StringName = &"spawn_gold_cells"
	var name_color := UiStyle.COLOR_WHITE
	var deck_ids: Array[StringName] = []
	if _run_state != null:
		deck_ids = _run_state.deck
	if offer.type == RewardOffer.Type.CARD:
		kind = "КАРТА"
		var card := CardCatalog.get_card(offer.id)
		if card != null:
			icon_color = card.color
			tier = card.tier
			effect_type = card.effect_type
			accent = UiStyle.card_accent(card.color, Color(0.66, 0.62, 0.86, 1.0))
			name_color = accent.lightened(0.1)
			badges = Hud._card_badges(card)
	elif offer.type == RewardOffer.Type.RELIC:
		kind = "РЕЛИКВИЯ"
		var relic := RelicEffects.get_relic(offer.id)
		accent = UiStyle.relic_accent(relic, Color(0.58, 0.86, 1.0, 1.0))
		name_color = accent.lightened(0.24)
		tier = 1
		effect_type = &"spawn_gold_cells"
	elif offer.type == RewardOffer.Type.UPGRADE:
		kind = "УЛУЧШЕНИЕ КАРТЫ"
		var target_color := RewardScreen.offer_target_color(offer)
		accent = UiStyle.card_accent(target_color, Color(1.0, 0.86, 0.5, 1.0))
		name_color = accent.lightened(0.2)
		tier = 1
		effect_type = &"spawn_rainbow_cells"
		var from_id := StringName(str(offer.payload.get("from", "")))
		var from_card := CardCatalog.get_card(from_id)
		if from_card != null:
			icon_color = from_card.color
	synergy = RewardScreen.offer_synergy_text(offer, deck_ids)
	var deck_full := _run_state.is_deck_full()
	var blocked_by_deck := offer.type == RewardOffer.Type.CARD and deck_full
	var blocked_by_relics := offer.type == RewardOffer.Type.RELIC and _run_state.is_relic_full()
	var blocked := blocked_by_deck or blocked_by_relics
	var buy_text := "КУПИТЬ %d" % price
	if blocked_by_deck:
		buy_text = "НЕТ МЕСТА"
	elif blocked_by_relics:
		buy_text = "ЛИМИТ РЕЛИКВИЙ"
	elif _run_state.gold < price and offer.type == RewardOffer.Type.CARD:
		buy_text = "КУПИТЬ %d" % price
	var pin_text := "ОТКРЕПИТЬ" if pinned else "ЗАКРЕПИТЬ"
	if not pinned and _pinned_shop_offers.size() >= MAX_PINNED_SHOP_OFFERS:
		pin_text = "ЛИМИТ ЗАКРЕПА"
	return {
		"kind": kind,
		"name": offer.display_name,
		"card_id": card_id,
		"art_id": offer.id,
		"tier": tier,
		"effect_type": String(effect_type),
		"name_color": name_color,
		"description": offer.description,
		"badges": badges,
		"synergy": synergy,
		"impact": RewardScreen.impact_text(offer, deck_ids),
		"accent": accent,
		"icon_color": icon_color,
		"price": price,
		"foil": offer.rarity == RewardOffer.Rarity.RARE,
		"can_buy": _run_state.gold >= price and not blocked,
		"buy_text": buy_text,
		"pinned": pinned,
		"pin_text": pin_text,
		"can_pin": pinned or _pinned_shop_offers.size() < MAX_PINNED_SHOP_OFFERS,
	}


func _build_deck_summary_text() -> String:
	if _run_state == null or _run_state.deck.is_empty():
		return "ТВОЯ КОЛОДА ПУСТА"
	var analysis := RewardScreen.deck_color_summary(_run_state.deck)
	var counts: Dictionary = analysis.get("counts", {})
	var parts: Array[String] = []
	for piece_type in GridManager.PIECE_TYPES:
		if counts.has(piece_type):
			parts.append("%s %d" % [RewardScreen._color_name(piece_type), int(counts[piece_type])])
	var main_color := int(analysis.get("color", -1))
	var summary := "ЦВЕТА: " + " · ".join(parts)
	if main_color >= 0:
		summary = "ОСНОВНОЙ ЦВЕТ: %s (%d)\n%s" % [
			str(analysis.get("name", "")),
			int(analysis.get("count", 0)),
			summary,
		]
	var warning := str(analysis.get("warning", ""))
	if not warning.is_empty():
		summary += "\n" + warning
	return summary


func _on_shop_buy_requested(offer_index: int) -> void:
	if _run_state == null or _floor_data == null:
		return
	if offer_index < 0 or offer_index >= _shop_offers.size():
		return
	var offer := _shop_offers[offer_index]
	var price := _discounted_shop_price(offer)
	if not _run_state.spend_gold(price):
		return
	if not _run_manager.apply_reward(offer):
		_run_state.add_gold(price)
		return
	_shop_offers.remove_at(offer_index)
	var pinned_index := _find_offer_by_key(_pinned_shop_offers, _offer_key(offer))
	if pinned_index >= 0:
		_pinned_shop_offers.remove_at(pinned_index)
	_run_state = _run_manager.get_run_state()
	if _run_state != null:
		_mutations.recompute_from_ids(_run_state.deck)
		_sync_gravity_from_state()
	_refresh_all_hud()
	_refresh_shop_screen()
	_save_active_run()
	_sfx.play_cash()


func _on_shop_reroll_requested() -> void:
	if _run_state == null or _floor_data == null:
		return
	var reroll_cost := _shop_reroll_cost()
	if _shop_free_rerolls_left > 0:
		_shop_free_rerolls_left -= 1
	elif not _run_state.spend_gold(reroll_cost):
		_refresh_shop_screen()
		return
	_shop_reroll_count += 1
	_shop_offers = _build_shop_offers_for_reroll(_shop_reroll_count)
	_refresh_all_hud()
	_refresh_shop_screen()
	_save_active_run()
	_sfx.play_reroll()


func _on_shop_offer_pin_requested(offer_index: int) -> void:
	if _run_state == null or _floor_data == null:
		return
	if offer_index < 0 or offer_index >= _shop_offers.size():
		return
	var offer := _shop_offers[offer_index]
	var key := _offer_key(offer)
	var pinned_index := _find_offer_by_key(_pinned_shop_offers, key)
	if pinned_index >= 0:
		_pinned_shop_offers.remove_at(pinned_index)
		_hud.show_message("ЗАКРЕП СНЯТ")
	else:
		if _pinned_shop_offers.size() >= MAX_PINNED_SHOP_OFFERS:
			_hud.show_message("МОЖНО ЗАКРЕПИТЬ НЕ БОЛЬШЕ %d ТОВАРОВ" % MAX_PINNED_SHOP_OFFERS)
			return
		_pinned_shop_offers.append(RewardOffer.from_dict(offer.to_dict()))
		_hud.show_message("ТОВАР ЗАКРЕПЛЁН НА СЛЕДУЮЩИЙ МАГАЗИН")
	_refresh_shop_screen()
	_save_active_run()
	_sfx.play(&"slot")


func _on_shop_continue_requested() -> void:
	if _run_manager.get_phase() != RunManagerScript.RunPhase.REWARD_PICK:
		return
	if _floor_data == null:
		return
	_shop_screen.hide_screen()
	_open_route_screen()


func _open_event() -> void:
	_modal_open = true
	_clear_selection()
	_update_input_state()
	_event_screen.show_event(
		"СЛУЧАЙ НА ПОМОЙКЕ",
		"НА ПОМОЙКЕ ЧТО-ТО БЛЕСТИТ; МОЖЕТ, ЭТО ЗОЛОТО? А МОЖЕТ, НЕ ОЧЕНЬ; РЕШАЙ БЫСТРО!",
		["ВЗЯТЬ 15 ЗОЛОТА", "ВОССТАНОВИТЬ 6 HP", "ВЗЯТЬ СЛУЧАЙНЫЙ ОСКОЛОК"]
	)


func _on_event_choice(choice_index: int) -> void:
	if _dilemma_active:
		if choice_index < 0 or choice_index >= _dilemma_choices.size():
			return
		var choice: Dictionary = _dilemma_choices[choice_index]
		if not bool(choice.get("enabled", true)):
			return
		_dilemma_active = false
		_event_screen.hide_screen()
		DilemmaCatalog.apply_choice(choice, _run_state)
		_run_state = _run_manager.get_run_state()
		if _run_state != null and _mutations != null:
			_mutations.recompute_from_ids(_run_state.deck)
		_sync_gravity_from_state()
		if _run_manager.get_phase() == RunManagerScript.RunPhase.REWARD_PICK:
			_run_manager.mark_reward_skipped()
		_modal_open = false
		_refresh_all_hud()
		_save_active_run()
		_sfx.play(&"slot")
		_open_route_screen()
		return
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
	_can_undo = _undo_redo.has_undo() and _undo_uses_left > 0
	_hud.update_undo_enabled(_can_undo, _undo_uses_left)








func _request_undo() -> void:
	if not _can_player_act() or not _can_undo or _undo_uses_left <= 0:
		return
	if not _undo_redo.has_undo():
		return

	_undo_redo.undo()
	_undo_uses_left = maxi(_undo_uses_left - 1, 0)
	_can_undo = _undo_redo.has_undo() and _undo_uses_left > 0
	_hud.update_undo_enabled(_can_undo, _undo_uses_left)
	_save_active_run()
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
	_dilemma_active = false
	_dilemma_choices.clear()
	if _reward_screen != null:
		_reward_screen.hide_screen()
	if _death_screen != null:
		_death_screen.hide_screen()
	if _journal_screen != null:
		_journal_screen.hide_screen()
	if _shop_screen != null:
		_shop_screen.hide_screen()
	if _route_screen != null:
		_route_screen.hide_screen()
	if _upgrade_screen != null:
		_upgrade_screen.hide_screen()
	if _puzzle_screen != null:
		_puzzle_screen.hide_screen()
	if _event_screen != null:
		_event_screen.hide_screen()
	if _tutorial_screen != null:
		_tutorial_screen.hide_screen()
	if _main_menu != null:
		_main_menu.hide_screen()
	if _leaderboard_screen != null:
		_leaderboard_screen.hide_screen()
	if _progress_screen != null:
		_progress_screen.hide_screen()
	if _workshop_screen != null:
		_workshop_screen.hide_screen()
	if _settings_screen != null:
		_settings_screen.hide_screen()
	if _collection_screen != null:
		_collection_screen.hide_screen()
	if _new_run_screen != null:
		_new_run_screen.hide_screen()


func _can_player_act() -> bool:
	if _grid == null or _gravity == null:
		return false
	if _is_resolving or _modal_open or _menu_open:
		return false
	return _run_manager.get_run_state() != null and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE


func _can_use_shards() -> bool:
	return _can_player_act() and _shards != null


func _can_time_tick() -> bool:
	if _is_resolving or _modal_open or _menu_open:
		return false
	if _run_manager.get_run_state() == null:
		return false
	return _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE


func _set_resolving(value: bool) -> void:
	_is_resolving = value
	if not value:
		_fast_resolving = false
	if value and _hud != null:
		_hud.hide_score_preview()
	if _gravity != null:
		_gravity.set_resolving(value)
	if value:
		_clear_selection()
	_refresh_gravity_hud()
	_refresh_shards_hud()
	_update_input_state()


func _update_input_state() -> void:
	for node_name in ["Board3D", "ArcadeCabinet", "GravityLever"]:
		var world_node := get_node_or_null(NodePath(node_name))
		if world_node is Node3D:
			world_node.visible = not _menu_open
	if _fx != null:
		_fx.visible = not _menu_open
	var can_act := _can_player_act()
	if _board_input != null:
		_board_input.set_enabled(can_act)
	if _hud != null:
		_hud.visible = not _menu_open
		var can_undo_now: bool = _can_undo and _undo_uses_left > 0 \
				and not _is_resolving and not _modal_open \
				and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE
		_hud.update_undo_enabled(can_undo_now, _undo_uses_left)
	_sync_lever_enabled()
	_refresh_shards_hud()


func _sync_lever_enabled() -> void:
	if _gravity_lever == null:
		return
	var can_pull := _can_player_act()
	if can_pull and _gravity != null:
		var state: RunState = _run_manager.get_run_state()
		var free_rotations := 0
		if state != null:
			free_rotations = maxi(state.free_rotations_remaining, 0)
		can_pull = _lever_uses_left > 0 and (_gravity.charges > 0 or free_rotations > 0)
	_gravity_lever.call("set_enabled", can_pull)


func _select_cell(cell: Vector2i) -> void:

	_selected_cell = cell
	_board_visual.set_selected_cell(cell, true)
	if _grid != null and _grid.is_valid_position(cell) and not _grid.is_empty(cell):
		_sfx.play(&"slot")
		var color := PieceVisual.color_for(_grid.get_piece(cell))
		var world := _board_visual.cell_to_world_global(cell)
		_fx.spawn_ring(world, color, 0.45, 0.2)
		_fx.spawn_sparkle(world + Vector3.UP * 0.2, color, 2)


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
		var can_undo_now: bool = _can_undo and _undo_uses_left > 0 \
				and not _is_resolving and not _modal_open \
				and _run_manager.get_phase() == RunManagerScript.RunPhase.FLOOR_ACTIVE
		_hud.update_undo_enabled(can_undo_now, _undo_uses_left)


func _refresh_run_hud() -> void:
	if _run_state == null or _floor_data == null:
		return
	var type_label := _floor_type_label(_floor_data.floor_type)
	if _floor_data.floor_type == FloorData.FloorType.BOSS and not _floor_data.boss_name.is_empty():
		type_label = "БОСС: %s" % _floor_data.boss_name
	_hud.update_run(
		_run_state,
		_floor_data.floor_number,
		_run_manager.max_floors,
		type_label,
		_run_state.endless
	)
	_hud.update_score(_run_manager.get_floor_score(), _run_manager.get_target_score())
	_hud.update_turns(_run_manager.get_turns_used(), _run_manager.get_turn_limit())
	_refresh_floor_rules_hud()
	_update_music_state()


func _refresh_gravity_hud() -> void:
	if _gravity == null:
		return
	var state: RunState = _run_manager.get_run_state()
	if state == null:
		return
	_sync_gravity_from_state()
	var free_rotations := maxi(state.free_rotations_remaining, 0)
	_hud.update_gravity(
		_gravity.current_dir,
		_gravity.charges,
		state.max_gravity_charges,
		_is_resolving,
		free_rotations,
		_lever_uses_left,
		_lever_uses_max
	)
	_sync_lever_enabled()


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
	_hud.update_deck(_run_state.deck, _run_state.relic_ids, _run_state.card_progress)
	_hud.update_engines(_run_state)


func _refresh_floor_rules_hud() -> void:
	if _floor_data == null:
		return
	var act: int = (_floor_data.floor_number - 1) / 4 + 1
	var max_acts: int = (int(_run_manager.max_floors) + 3) / 4
	var boss_rule := ""
	if _floor_data.floor_type == FloorData.FloorType.BOSS and not _floor_data.boss_description.is_empty():
		boss_rule = "БОСС %s: %s" % [_floor_data.boss_name, _floor_data.boss_description]
	_hud.update_floor_rules(
		_floor_data.modifiers,
		_color_goal_progress,
		_color_goal_target,
		act,
		max_acts,
		boss_rule
	)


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
	var repair := PuzzleStateValidator.find_repair_change(_grid)
	if repair.is_empty():
		return
	var cell_value: Variant = repair.get("cell", INVALID_CELL)
	var type_value: Variant = repair.get("piece_type", GridManager.EMPTY)
	if not cell_value is Vector2i or not type_value is int:
		return
	var cell: Vector2i = cell_value
	var piece_type: int = type_value
	_grid.set_piece(cell, piece_type)
	if _board_visual != null:
		_board_visual.update_piece_type(cell, piece_type)
		_board_visual.refresh_status_markers()
		var world := _board_visual.cell_to_world_global(cell)
		_fx.spawn_ring(world + Vector3.UP * 0.06, PieceVisual.color_for(piece_type), 0.7, 0.24)
		_fx.spawn_sparkle(world + Vector3.UP * 0.2, Color(1.0, 1.0, 1.0, 1.0), 3)
	if _sfx != null:
		_sfx.play(&"slot")
	_hud.show_message("НЕТ ХОДОВ ПО ПОЛЮ - ФИШКА ПОДСКАЗАЛА ХОД")
	_fx.show_banner("НОВЫЙ ХОД!", Color(0.35, 1.0, 0.45, 1.0))


func _play_lever_fx() -> void:
	var yellow := Color(1.0, 0.93, 0.16, 1.0)
	var pink := Color(1.0, 0.16, 0.9, 1.0)
	_fx.show_banner("РЫЧАГ!", yellow)
	_fx.float_text_at_world(Vector3(-1.8, 0.9, 2.4), "КРУТИ!", pink, 24, 0.75, 60.0)
	_fx.float_text_at_world(Vector3(1.8, 0.9, 2.4), "ДАВАЙ!", yellow, 24, 0.75, 60.0)
	_fx.spawn_ring(Vector3(0.0, 0.6, 0.0), yellow, 2.6, 0.46)
	_fx.spawn_burst(Vector3(0.0, 0.7, 0.0), yellow, 1.15)
	_fx.spawn_sparkle(Vector3(0.0, 0.7, 0.0), pink, 4, 1.2)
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
		_fx.spawn_burst(world_position + Vector3.UP * 0.2, color, 0.9)
		_fx.spawn_sparkle(world_position + Vector3.UP * 0.2, Color(1.0, 0.94, 0.55, 1.0), 2)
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
	_fx.float_text_at_world(midpoint, "МИМО!", Color(1.0, 0.94, 0.9, 1.0), 26, 0.66, 42.0)
	_fx.spawn_sparkle(midpoint, Color(1.0, 0.45, 0.5, 1.0), 4)
	_camera_rig.shake(0.09, 0.14)


func _cascade_effect_color(cascade_depth: int) -> Color:
	match cascade_depth:
		2:
			return Color(1.0, 0.45, 0.9, 1.0)
		3:
			return Color(0.45, 0.86, 1.0, 1.0)
		4:
			return Color(1.0, 0.88, 0.35, 1.0)
		5:
			return Color(0.62, 1.0, 0.66, 1.0)
		6:
			return Color(1.0, 0.56, 0.24, 1.0)
	if cascade_depth >= 7:
		return Color(0.96, 0.96, 1.0, 1.0)
	return Color(1.0, 0.45, 0.9, 1.0)


func _play_match_clear_fx(
	matches: Array[MatchThreeLogic.MatchGroup],
	cascade_depth: int
) -> void:
	var total_cells := 0
	var rare_cleared := false
	var depth_extra := clampi(cascade_depth - 1, 0, 8)
	var depth_factor := float(mini(cascade_depth, 9))
	var cascade_color := _cascade_effect_color(cascade_depth)
	for match_group in matches:
		total_cells += match_group.cells.size()
		var color := PieceVisual.color_for(match_group.piece_type)
		var center := Vector3.ZERO
		for cell in match_group.cells:
			center += _board_visual.cell_to_world_global(cell)
		center /= float(match_group.cells.size())
		center.y += 0.85
		_fx.fly_chips(center, color, 5 + mini(depth_extra, 5) * 2)
		var font_size := 34 + mini(depth_extra, 5) * 2
		if match_group.tier != MatchThreeLogic.Tier.BASE:
			font_size = 42 + mini(depth_extra, 5) * 3
		_fx.float_text_at_world(center, _match_popup_text(match_group), color, font_size, 0.86, 92.0)
		var ring_scale := 1.0 + 0.14 * float(depth_extra)
		if match_group.tier == MatchThreeLogic.Tier.ENHANCED:
			ring_scale = 1.35 + 0.16 * float(depth_extra)
		elif match_group.tier == MatchThreeLogic.Tier.RARE:
			ring_scale = 1.75 + 0.18 * float(depth_extra)
			rare_cleared = true
		_fx.spawn_ring(center, color, ring_scale, 0.34)
		_fx.spawn_ring(center, Color(1.0, 1.0, 1.0, 0.95), ring_scale * 1.5, 0.24)
		_fx.spawn_sparkle(center, color, 4 + mini(depth_extra, 4), 1.2 + 0.08 * float(depth_extra))
		_fx.spawn_burst(center, Color(1.0, 0.92, 0.35, 1.0), 0.85 + 0.1 * float(depth_extra))
		if cascade_depth >= 2:
			_fx.spawn_ring(center, cascade_color, 0.75 + 0.22 * float(depth_extra), 0.42)
			_fx.spawn_burst(center, cascade_color, 0.65 + 0.16 * float(depth_extra))
		for cell in match_group.cells:
			var burst_center := _board_visual.cell_to_world_global(cell)
			burst_center.y += 0.2
			_fx.spawn_burst(burst_center, color, 0.85 + 0.05 * float(depth_extra))
			_fx.spawn_sparkle(burst_center, Color(1.0, 1.0, 1.0, 1.0), 2 + mini(depth_extra, 3))
			if cascade_depth >= 2:
				_fx.spawn_burst(burst_center, cascade_color, 0.5 + 0.08 * float(depth_extra))
	_camera_rig.shake(
		0.16 + 0.08 * depth_factor + 0.015 * float(total_cells),
		0.22 + 0.035 * depth_factor
	)
	_camera_rig.play_zoom_punch(0.2 + 0.065 * depth_factor, 0.24 + 0.025 * depth_factor)
	_screen_fx.pulse_aberration(0.0045 + 0.0028 * depth_factor, 0.26 + 0.03 * depth_factor)
	_screen_fx.pulse_flash(
		cascade_color if cascade_depth >= 2 else Color(1.0, 0.92, 0.3, 1.0),
		0.09 + 0.035 * depth_factor,
		0.2 + 0.025 * depth_factor
	)
	if rare_cleared:
		_screen_fx.pulse_flash(Color(1.0, 0.25, 0.9, 1.0), 0.26, 0.3)
		_screen_fx.pulse_warp(0.65, 0.46)
	if cascade_depth >= 2:
		var board_center := Vector3(0.0, 0.55, 0.0)
		_fx.spawn_ring(board_center, cascade_color, 2.8 + 0.35 * float(depth_extra), 0.42)
		_fx.spawn_ring(board_center, Color(1.0, 1.0, 1.0, 0.9), 3.7 + 0.42 * float(depth_extra), 0.34)
		_fx.spawn_burst(board_center + Vector3.UP * 0.1, cascade_color, 1.05 + 0.18 * float(depth_extra))
		_screen_fx.pulse_flash(cascade_color, 0.16 + 0.04 * depth_factor, 0.24 + 0.02 * depth_factor)
		_screen_fx.pulse_warp(0.58 + 0.12 * depth_factor, 0.38 + 0.03 * depth_factor)
	if cascade_depth >= 4:
		var corner_color := _cascade_effect_color(cascade_depth)
		var corners: Array[Vector3] = [
			Vector3(-2.8, 0.5, -2.8),
			Vector3(2.8, 0.5, -2.8),
			Vector3(-2.8, 0.5, 2.8),
			Vector3(2.8, 0.5, 2.8),
		]
		for corner in corners:
			_fx.spawn_ring(corner, corner_color, 1.1 + 0.12 * float(depth_extra), 0.32)
			_fx.spawn_burst(corner, corner_color, 0.7 + 0.08 * float(depth_extra))


func _play_extra_clear_fx(diff: Dictionary) -> void:
	var cleared: Array[Vector2i] = diff["cleared_cells"]
	var cleared_types: Array[int] = diff["cleared_types"]
	for index in cleared.size():
		var cell := cleared[index]
		var color := PieceVisual.color_for(cleared_types[index])
		var center := _board_visual.cell_to_world_global(cell)
		center.y += 0.25
		_fx.spawn_burst(center, color, 0.95)
		_fx.spawn_sparkle(center, Color(1.0, 0.96, 0.8, 1.0), 3)


func _match_popup_text(match_group: MatchThreeLogic.MatchGroup) -> String:
	match match_group.tier:
		MatchThreeLogic.Tier.ENHANCED:
			return "ЖИРНО!"
		MatchThreeLogic.Tier.RARE:
			return "ЛЕГЕНДА!"
	return "ЧПОК!"


func _record_turn_score() -> void:
	if _run_state == null:
		return
	var points := maxi(_run_state.run_score - _turn_score_before, 0)
	_hud.show_turn_summary(points, _turn_cascade_depth, _turn_combo_hits)
	# A bounded local journal makes future "huge combo, tiny score" reports reproducible.
	if DisplayServer.get_name() == "headless":
		return
	var path := "user://turn_scores.jsonl"
	if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size() > 524288:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path("user://turn_scores.previous.jsonl"))
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line(JSON.stringify({"version": "0.32", "seed": _run_state.run_seed, "floor": _run_state.floor_number, "turn": _run_manager.get_turns_used() + 1, "points": points, "waves": _turn_cascade_depth, "groups": _turn_score_groups, "deck": _run_state.deck, "relics": _run_state.relic_ids}))
