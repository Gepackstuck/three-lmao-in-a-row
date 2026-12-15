class_name SfxDirector
extends Node

const SAMPLE_RATE := 44100
const PLAYER_VOLUME_DB := -7.0
const PLAYER_COUNT := 10
const TIMBRE_BELL := 0
const TIMBRE_PLUCK := 1
const TIMBRE_FLUTE := 2
const TIMBRE_PAD := 3
const TIMBRE_WOOD := 4
const TIMBRE_CHIP := 5
const TIMBRE_MARIMBA := 6
const TIMBRE_BRASS := 7
const TIMBRE_GLASS := 8
const TIMBRE_SUB := 9

const F_D4 := 293.66
const F_E4 := 329.63
const F_FS4 := 369.99
const F_G4 := 392.0
const F_A4 := 440.0
const F_B4 := 493.88
const F_CS5 := 554.37
const F_D5 := 587.33
const F_E5 := 659.25
const F_FS5 := 739.99
const F_G5 := 783.99
const F_A5 := 880.0
const F_B5 := 987.77
const F_CS6 := 1108.73
const F_D6 := 1174.66
const F_E6 := 1318.51
const F_FS6 := 1479.98
const F_G6 := 1567.98
const F_A6 := 1760.0
const F_B6 := 1975.53
const F_D7 := 2349.32

const PENTATONIC_SEMITONES: Array[int] = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24, 26, 28, 31, 33, 36]
const COLOR_SEMITONES: Array[int] = [0, 2, -2, 4, -4, 3]

var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _sounds: Dictionary = {}
var _variants: Dictionary = {}
var _last_variant: Dictionary = {}
var _muted := false
var _master_volume := 1.0
var _sfx_volume := 1.0
var _last_hover_ms := -1000
var _last_piece_hover_ms := -1000
var _last_click_ms := -1000
var _preload_thread: Thread
var _preload_worker: SfxDirector


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for player_index in PLAYER_COUNT:
		var player := AudioStreamPlayer.new()
		player.volume_db = PLAYER_VOLUME_DB
		add_child(player)
		_players.append(player)
	_build_quick_sounds()
	_start_background_sounds()
	_warmup_audio()


func _process(_delta: float) -> void:
	if _preload_thread == null:
		return
	if _preload_thread.is_alive():
		return
	_preload_thread.wait_to_finish()
	_preload_thread = null
	if _preload_worker != null:
		for key in _preload_worker._sounds.keys():
			_sounds[key] = _preload_worker._sounds[key]
		for key in _preload_worker._variants.keys():
			_variants[key] = _preload_worker._variants[key]
		_preload_worker.free()
		_preload_worker = null


func _build_quick_sounds() -> void:
	_sounds = {}
	_variants = {}
	_build_ui_sounds()
	_build_piece_sounds()


func _start_background_sounds() -> void:
	_preload_worker = SfxDirector.new()
	_preload_worker._sounds = {}
	_preload_worker._variants = {}
	_preload_thread = Thread.new()
	_preload_thread.start(_preload_worker_build)


func _preload_worker_build() -> void:
	if _preload_worker == null:
		return
	_preload_worker._build_score_sounds()
	_preload_worker._build_event_sounds()


func _warmup_audio() -> void:
	if _sounds.is_empty() or not _sounds.has(&"ui_click"):
		return
	var warmup_player := AudioStreamPlayer.new()
	warmup_player.stream = _sounds[&"ui_click"]
	warmup_player.volume_db = -80.0
	add_child(warmup_player)
	warmup_player.play()
	get_tree().create_timer(0.25).timeout.connect(warmup_player.queue_free)


func _exit_tree() -> void:
	if _preload_thread != null:
		if _preload_thread.is_alive():
			_preload_thread.wait_to_finish()
		_preload_thread = null
	if _preload_worker != null:
		_preload_worker.free()
		_preload_worker = null
	for player in _players:
		player.stop()
		player.stream = null


func play(sound_name: StringName) -> void:
	_play_event(sound_name, 1.0, PLAYER_VOLUME_DB, 0.03)


func _play_event(base_name: StringName, pitch: float, volume_db: float, jitter: float = 0.0) -> void:
	if _muted or _players.is_empty():
		return
	var key := _pick_variant(base_name)
	if key == &"":
		return
	var tuned_pitch := pitch
	if jitter > 0.0:
		tuned_pitch *= 1.0 + randf_range(-jitter, jitter)
	_play_sound(key, tuned_pitch, volume_db)


func _pick_variant(base_name: StringName) -> StringName:
	if _variants.has(base_name):
		var pool_value: Variant = _variants[base_name]
		if pool_value is Array:
			var pool: Array = pool_value
			if pool.is_empty():
				return &""
			var pick_index := randi_range(0, pool.size() - 1)
			if pool.size() > 1 and _last_variant.get(base_name, -1) == pick_index:
				pick_index = (pick_index + 1 + randi_range(0, pool.size() - 2)) % pool.size()
			_last_variant[base_name] = pick_index
			return StringName(str(pool[pick_index]))
	if _sounds.has(base_name):
		return base_name
	return &""


func _play_sound(sound_name: StringName, pitch: float, volume_db: float) -> void:
	var volume_scale := _master_volume * _sfx_volume
	if _muted or volume_scale <= 0.0 or _players.is_empty() or not _sounds.has(sound_name):
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _sounds[sound_name]
	player.pitch_scale = pitch
	player.volume_db = volume_db + linear_to_db(clampf(volume_scale, 0.0001, 1.0))
	player.play()


func set_volumes(master_percent: int, sfx_percent: int) -> void:
	_master_volume = clampf(float(master_percent) / 100.0, 0.0, 1.0)
	_sfx_volume = clampf(float(sfx_percent) / 100.0, 0.0, 1.0)
	if _master_volume * _sfx_volume <= 0.0:
		for player in _players:
			player.stop()


func play_hover() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hover_ms < 42:
		return
	_last_hover_ms = now
	var pitch := randf_range(0.97, 1.05)
	_play_event(&"hover", pitch, PLAYER_VOLUME_DB - 4.0)


func play_piece_hover() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_piece_hover_ms < 70:
		return
	_last_piece_hover_ms = now
	var pitch := randf_range(0.95, 1.04)
	_play_event(&"piece_hover", pitch, PLAYER_VOLUME_DB - 5.0)


func play_ui_click() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_click_ms < 32:
		return
	_last_click_ms = now
	_play_event(&"ui_click", randf_range(0.97, 1.03), PLAYER_VOLUME_DB - 2.0)


func play_score_tick(is_mult: bool, step: int) -> void:
	var semitones := PENTATONIC_SEMITONES[clampi(step, 0, PENTATONIC_SEMITONES.size() - 1)]
	var pitch := pow(2.0, float(semitones) / 12.0)
	if is_mult:
		_play_event(&"score_mult", pitch, PLAYER_VOLUME_DB + 1.0)
	else:
		_play_event(&"score_chip", pitch, PLAYER_VOLUME_DB + 0.5)


func play_score_total(combo_level: int = 1, score: int = 0) -> void:
	var semitones := maxi(combo_level - 1, 0) * 2
	var pitch := pow(2.0, float(mini(semitones, 10)) / 12.0)
	if score >= 500:
		_play_event(&"jackpot", pitch, PLAYER_VOLUME_DB + 2.0)
	else:
		_play_event(&"score_total", pitch, PLAYER_VOLUME_DB + 1.0)


func play_match(
	combo_level: int,
	distinct_colors: int = 1,
	color: int = -1,
	cascade_depth: int = 1
) -> void:
	var base_name: StringName = &"match"
	var volume_bonus := 0.0
	if combo_level > 1:
		base_name = &"combo_2"
		volume_bonus = 1.0
		if distinct_colors >= 3 or combo_level >= 4:
			base_name = &"combo_4"
			volume_bonus = 2.5
		elif distinct_colors >= 2:
			base_name = &"rainbow_combo"
			volume_bonus = 2.0
		elif combo_level >= 3:
			base_name = &"combo_3"
			volume_bonus = 1.8
	var semitones := 0
	if color >= 0 and color < COLOR_SEMITONES.size():
		semitones += COLOR_SEMITONES[color]
	if cascade_depth >= 2:
		semitones += mini((cascade_depth - 2) * 2, 6)
		volume_bonus += minf(float(cascade_depth - 2) * 0.5, 3.0)
	var pitch := clampf(pow(2.0, float(semitones) / 12.0), 0.76, 1.55)
	_play_event(base_name, pitch, PLAYER_VOLUME_DB + volume_bonus)


func play_floor_start(is_boss: bool = false) -> void:
	if is_boss:
		_play_event(&"boss_intro", 1.0, PLAYER_VOLUME_DB + 1.5)
	else:
		_play_event(&"floor_start", 1.0, PLAYER_VOLUME_DB + 0.5)


func play_floor_clear() -> void:
	_play_event(&"floor_clear", 1.0, PLAYER_VOLUME_DB + 1.0)


func play_card_pick() -> void:
	_play_event(&"card_pick", 1.0, PLAYER_VOLUME_DB)


func play_cash() -> void:
	_play_event(&"cash", 1.0, PLAYER_VOLUME_DB)


func play_run_end(victory: bool) -> void:
	if victory:
		_play_event(&"victory", 1.0, PLAYER_VOLUME_DB + 1.5)
	else:
		_play_event(&"defeat", 1.0, PLAYER_VOLUME_DB)
		_play_event(&"damage", 1.0, PLAYER_VOLUME_DB)


func play_shuffle() -> void:
	_play_event(&"shuffle", 1.0, PLAYER_VOLUME_DB)


func play_reroll() -> void:
	_play_event(&"reroll", 1.0, PLAYER_VOLUME_DB + 0.5)


func play_goal() -> void:
	_play_event(&"goal", 1.0, PLAYER_VOLUME_DB + 1.0)


func set_muted(value: bool) -> void:
	_muted = value
	if value:
		for player in _players:
			player.stop()


func is_muted() -> bool:
	return _muted


func _register(base_name: StringName, streams: Array) -> void:
	var keys: Array = []
	for index in streams.size():
		var key: StringName = base_name if index == 0 else StringName("%s_v%d" % [String(base_name), index])
		_sounds[key] = streams[index]
		keys.append(key)
	_variants[base_name] = keys


func _register_keys(base_name: StringName, keys: Array, streams: Array) -> void:
	var pool: Array = []
	for index in streams.size():
		var key: StringName = StringName(str(keys[index]))
		_sounds[key] = streams[index]
		pool.append(key)
	_variants[base_name] = pool


func _build_sounds() -> void:
	_sounds = {}
	_variants = {}
	_build_ui_sounds()
	_build_piece_sounds()
	_build_score_sounds()
	_build_event_sounds()


func _build_ui_sounds() -> void:
	var hover_specs: Array[Dictionary] = [
		{"freq": F_D5, "timbre": TIMBRE_MARIMBA, "amp": 0.2, "dur": 0.12},
		{"freq": F_E5, "timbre": TIMBRE_WOOD, "amp": 0.19, "dur": 0.12},
		{"freq": F_FS5, "timbre": TIMBRE_GLASS, "amp": 0.17, "dur": 0.12},
		{"freq": F_A5, "timbre": TIMBRE_PLUCK, "amp": 0.18, "dur": 0.12},
		{"freq": F_B5, "timbre": TIMBRE_MARIMBA, "amp": 0.18, "dur": 0.12},
		{"freq": F_D6, "timbre": TIMBRE_BELL, "amp": 0.16, "dur": 0.12},
	]
	var hover_streams: Array = []
	var hover_keys: Array = []
	for index in hover_specs.size():
		var spec: Dictionary = hover_specs[index]
		var key := StringName("hover_%d" % index)
		hover_keys.append(key)
		hover_streams.append(_make_sound(
			0.13,
			_notes([float(spec["freq"])], 0.0, 0.0, 0.11, float(spec["amp"]), int(spec["timbre"]), 0.002, 0.05),
			[_noise(0.0, 0.035, 0.035, 0.55, 101 + index, 0.55, 0.8)],
			0.68
		))
	_register_keys(&"hover", hover_keys, hover_streams)

	var click0: Array[Dictionary] = []
	click0.append_array(_notes([F_A5, F_D6], 0.0, 0.028, 0.1, 0.24, TIMBRE_WOOD, 0.002, 0.05))
	click0.append(_note(0.0, F_D5, 0.08, 0.12, TIMBRE_PLUCK, 0.002, 0.04))
	var click1: Array[Dictionary] = []
	click1.append_array(_notes([F_D6], 0.0, 0.0, 0.11, 0.26, TIMBRE_CHIP, 0.001, 0.04))
	click1.append(_note(0.015, F_A5, 0.09, 0.16, TIMBRE_GLASS, 0.002, 0.04))
	var click2: Array[Dictionary] = []
	click2.append_array(_notes([F_FS5, F_CS6], 0.0, 0.03, 0.1, 0.22, TIMBRE_MARIMBA, 0.002, 0.05))
	_register(&"ui_click", [
		_make_sound(0.14, click0, [_noise(0.0, 0.04, 0.06, 0.62, 111, 0.62, 0.85)], 0.68),
		_make_sound(0.14, click1, [_noise(0.0, 0.035, 0.07, 0.7, 112, 0.7, 0.85)], 0.7),
		_make_sound(0.14, click2, [_noise(0.0, 0.03, 0.045, 0.55, 113, 0.55, 0.8)], 0.68),
	])

	var ph0: Array[Dictionary] = []
	ph0.append(_note(0.0, 196.0, 0.17, 0.16, TIMBRE_PAD, 0.02, 0.08))
	ph0.append(_note(0.015, F_D4, 0.14, 0.12, TIMBRE_FLUTE, 0.022, 0.07))
	ph0.append(_note(0.03, F_G4, 0.11, 0.07, TIMBRE_PLUCK, 0.012, 0.06))
	var ph1: Array[Dictionary] = []
	ph1.append(_note(0.0, F_D4, 0.16, 0.15, TIMBRE_WOOD, 0.004, 0.07))
	ph1.append(_note(0.025, F_A4, 0.12, 0.1, TIMBRE_MARIMBA, 0.006, 0.06))
	var ph2: Array[Dictionary] = []
	ph2.append(_note(0.0, F_G4, 0.17, 0.13, TIMBRE_FLUTE, 0.02, 0.08))
	ph2.append(_note(0.02, F_D5, 0.13, 0.08, TIMBRE_GLASS, 0.008, 0.06))
	_register(&"piece_hover", [
		_make_sound(0.22, ph0, [], 0.42),
		_make_sound(0.2, ph1, [_noise(0.0, 0.04, 0.025, 0.5, 131, 0.5, 0.8)], 0.48),
		_make_sound(0.22, ph2, [], 0.45),
	])


func _build_piece_sounds() -> void:
	var pickup0: Array[Dictionary] = []
	pickup0.append(_note(0.0, F_G4, 0.11, 0.3, TIMBRE_PLUCK, 0.006))
	pickup0.append(_note(0.045, F_D5, 0.13, 0.25, TIMBRE_PLUCK, 0.006))
	pickup0.append(_note(0.08, F_G5, 0.11, 0.16, TIMBRE_BELL, 0.004))
	var pickup1: Array[Dictionary] = []
	pickup1.append(_note(0.0, F_A4, 0.12, 0.28, TIMBRE_WOOD, 0.003, 0.06))
	pickup1.append(_note(0.04, F_E5, 0.12, 0.22, TIMBRE_MARIMBA, 0.003, 0.06))
	pickup1.append(_note(0.075, F_A5, 0.12, 0.16, TIMBRE_WOOD, 0.003, 0.06))
	var pickup2: Array[Dictionary] = []
	pickup2.append(_note(0.0, F_D5, 0.13, 0.24, TIMBRE_GLASS, 0.003, 0.07))
	pickup2.append(_note(0.05, F_A5, 0.15, 0.18, TIMBRE_GLASS, 0.003, 0.08))
	_register(&"pickup", [
		_make_sound(0.2, pickup0, [_noise(0.0, 0.05, 0.035, 0.25, 17, 0.4, 0.4)], 0.62),
		_make_sound(0.2, pickup1, [_noise(0.0, 0.04, 0.05, 0.62, 18, 0.62, 0.85)], 0.66),
		_make_sound(0.22, pickup2, [_noise(0.01, 0.07, 0.035, 0.5, 19, 0.65, 0.8)], 0.58),
	])

	var slot0: Array[Dictionary] = []
	slot0.append(_note(0.0, F_FS5, 0.06, 0.2, TIMBRE_PLUCK, 0.004))
	slot0.append(_note(0.03, F_A5, 0.08, 0.16, TIMBRE_PLUCK, 0.004))
	var slot1: Array[Dictionary] = []
	slot1.append(_note(0.0, F_A5, 0.09, 0.2, TIMBRE_WOOD, 0.002, 0.04))
	slot1.append(_note(0.035, F_D6, 0.1, 0.15, TIMBRE_CHIP, 0.001, 0.04))
	var slot2: Array[Dictionary] = []
	slot2.append(_note(0.0, F_E5, 0.09, 0.18, TIMBRE_MARIMBA, 0.003, 0.05))
	slot2.append(_note(0.03, F_B5, 0.1, 0.14, TIMBRE_GLASS, 0.003, 0.05))
	_register(&"slot", [
		_make_sound(0.14, slot0, [], 0.64),
		_make_sound(0.14, slot1, [_noise(0.0, 0.03, 0.04, 0.65, 21, 0.65, 0.85)], 0.68),
		_make_sound(0.15, slot2, [], 0.6),
	])

	var drop0: Array[Dictionary] = []
	drop0.append(_note(0.0, 130.81, 0.15, 0.34, TIMBRE_PAD, 0.004, 0.07))
	drop0.append(_note(0.0, 523.25, 0.09, 0.2, TIMBRE_PLUCK, 0.004))
	drop0.append(_note(0.035, F_G4, 0.11, 0.16, TIMBRE_PLUCK, 0.006))
	var drop1: Array[Dictionary] = []
	drop1.append(_note(0.0, 110.0, 0.16, 0.36, TIMBRE_SUB, 0.003, 0.07, 0.85))
	drop1.append(_note(0.01, F_A4, 0.1, 0.2, TIMBRE_WOOD, 0.002, 0.05))
	var drop2: Array[Dictionary] = []
	drop2.append(_note(0.0, 146.83, 0.14, 0.3, TIMBRE_PAD, 0.004, 0.07))
	drop2.append(_note(0.02, F_D5, 0.12, 0.18, TIMBRE_MARIMBA, 0.003, 0.06))
	_register(&"drop", [
		_make_sound(0.22, drop0, [_noise(0.0, 0.08, 0.08, 0.12, 23, 0.08, 0.2)], 0.55),
		_make_sound(0.22, drop1, [_noise(0.0, 0.06, 0.1, 0.06, 24, 0.05, 0.15)], 0.5),
		_make_sound(0.22, drop2, [_noise(0.0, 0.05, 0.05, 0.4, 25, 0.25, 0.5)], 0.58),
	])

	var invalid0: Array[Dictionary] = []
	invalid0.append(_note(0.0, 233.08, 0.12, 0.28, TIMBRE_PLUCK, 0.006, 0.07, 0.78))
	invalid0.append(_note(0.07, 185.0, 0.15, 0.24, TIMBRE_PLUCK, 0.008, 0.08, 0.8))
	var invalid1: Array[Dictionary] = []
	invalid1.append(_note(0.0, F_FS4, 0.12, 0.26, TIMBRE_WOOD, 0.003, 0.06, 0.86))
	invalid1.append(_note(0.065, F_D4, 0.15, 0.22, TIMBRE_WOOD, 0.004, 0.07, 0.82))
	var invalid2: Array[Dictionary] = []
	invalid2.append(_note(0.0, 207.65, 0.14, 0.25, TIMBRE_BRASS, 0.006, 0.07, 0.78))
	invalid2.append(_note(0.065, 155.56, 0.16, 0.2, TIMBRE_SUB, 0.004, 0.07, 0.82))
	_register(&"invalid", [
		_make_sound(0.26, invalid0, [_noise(0.0, 0.1, 0.05, 0.08, 27, 0.08, 0.1)], 0.52),
		_make_sound(0.26, invalid1, [_noise(0.0, 0.05, 0.04, 0.4, 28, 0.2, 0.5)], 0.58),
		_make_sound(0.26, invalid2, [_noise(0.0, 0.09, 0.06, 0.09, 29, 0.06, 0.15)], 0.5),
	])

	var swap0: Array[Dictionary] = []
	swap0.append(_note(0.0, F_D5, 0.09, 0.36, TIMBRE_PLUCK))
	swap0.append(_note(0.05, F_FS5, 0.11, 0.32, TIMBRE_PLUCK))
	swap0.append(_note(0.1, F_A5, 0.09, 0.18, TIMBRE_BELL, 0.004))
	var swap1: Array[Dictionary] = []
	swap1.append(_note(0.0, F_E5, 0.1, 0.3, TIMBRE_MARIMBA, 0.003, 0.06))
	swap1.append(_note(0.055, F_B5, 0.11, 0.24, TIMBRE_GLASS, 0.003, 0.07))
	var swap2: Array[Dictionary] = []
	swap2.append(_note(0.0, F_A4, 0.11, 0.32, TIMBRE_WOOD, 0.003, 0.06))
	swap2.append(_note(0.05, F_E5, 0.11, 0.24, TIMBRE_WOOD, 0.003, 0.06))
	_register(&"swap", [
		_make_sound(0.2, swap0, [_noise(0.0, 0.13, 0.09, 0.25, 31, 0.75, 0.6)], 0.62),
		_make_sound(0.2, swap1, [_noise(0.0, 0.12, 0.08, 0.7, 32, 0.3, 0.6)], 0.64),
		_make_sound(0.2, swap2, [_noise(0.0, 0.11, 0.075, 0.4, 33, 0.65, 0.65)], 0.62),
	])

	var clear0: Array[Dictionary] = []
	clear0.append(_note(0.0, F_A5, 0.13, 0.24, TIMBRE_BELL))
	clear0.append(_note(0.045, F_E6, 0.14, 0.18, TIMBRE_BELL))
	var clear1: Array[Dictionary] = []
	clear1.append_array(_notes([F_D5, F_A5, F_D6], 0.0, 0.04, 0.12, 0.19, TIMBRE_GLASS, 0.002, 0.06))
	var clear2: Array[Dictionary] = []
	clear2.append(_note(0.0, F_E5, 0.12, 0.22, TIMBRE_MARIMBA, 0.002, 0.06))
	clear2.append(_note(0.045, F_B5, 0.14, 0.18, TIMBRE_MARIMBA, 0.002, 0.07))
	_register(&"clear", [
		_make_sound(0.24, clear0, [_noise(0.0, 0.1, 0.05, 0.55, 35, 0.7, 0.8)], 0.64),
		_make_sound(0.26, clear1, [_noise(0.02, 0.12, 0.045, 0.6, 36, 0.75, 0.8)], 0.6),
		_make_sound(0.24, clear2, [_noise(0.0, 0.07, 0.035, 0.5, 37, 0.65, 0.75)], 0.64),
	])

	var freeze0: Array[Dictionary] = []
	freeze0.append(_note(0.0, F_E6, 0.12, 0.22, TIMBRE_BELL, 0.002))
	freeze0.append(_note(0.035, F_B5, 0.14, 0.2, TIMBRE_BELL, 0.002))
	freeze0.append(_note(0.07, F_FS5, 0.16, 0.17, TIMBRE_BELL, 0.002, 0.09, 0.86))
	freeze0.append(_note(0.1, F_D4, 0.32, 0.16, TIMBRE_PAD, 0.03))
	var freeze1: Array[Dictionary] = []
	freeze1.append(_note(0.0, F_D6, 0.14, 0.2, TIMBRE_GLASS, 0.002, 0.08))
	freeze1.append(_note(0.05, F_A5, 0.15, 0.17, TIMBRE_GLASS, 0.002, 0.09, 0.88))
	freeze1.append(_note(0.1, F_D5, 0.22, 0.14, TIMBRE_PAD, 0.02))
	_register(&"freeze", [
		_make_sound(0.44, freeze0, [_noise(0.0, 0.22, 0.06, 0.7, 39, 0.35, 0.85)], 0.6),
		_make_sound(0.42, freeze1, [_noise(0.0, 0.2, 0.055, 0.35, 40, 0.7, 0.8)], 0.58),
	])


func _build_score_sounds() -> void:
	var match0: Array[Dictionary] = []
	match0.append(_note(0.0, F_D5, 0.2, 0.3, TIMBRE_MARIMBA, 0.003, 0.08))
	match0.append(_note(0.05, F_FS5, 0.2, 0.27, TIMBRE_MARIMBA, 0.003, 0.08))
	match0.append(_note(0.1, F_A5, 0.24, 0.24, TIMBRE_BELL, 0.003, 0.09))
	match0.append(_note(0.16, F_D6, 0.28, 0.18, TIMBRE_FLUTE, 0.004))
	var match1: Array[Dictionary] = []
	match1.append(_note(0.0, F_E5, 0.18, 0.28, TIMBRE_WOOD, 0.002, 0.07))
	match1.append(_note(0.055, F_A5, 0.2, 0.24, TIMBRE_WOOD, 0.002, 0.08))
	match1.append(_note(0.11, F_B5, 0.24, 0.2, TIMBRE_GLASS, 0.003, 0.09))
	var match2: Array[Dictionary] = []
	match2.append(_note(0.0, F_G5, 0.18, 0.26, TIMBRE_PLUCK, 0.004))
	match2.append(_note(0.05, F_D6, 0.22, 0.22, TIMBRE_PLUCK, 0.004))
	match2.append(_note(0.1, F_E6, 0.26, 0.17, TIMBRE_BELL, 0.004))
	var match3: Array[Dictionary] = []
	match3.append(_note(0.0, F_CS5, 0.18, 0.27, TIMBRE_BRASS, 0.004, 0.08))
	match3.append(_note(0.055, F_FS5, 0.2, 0.23, TIMBRE_BRASS, 0.004, 0.08))
	match3.append(_note(0.11, F_CS6, 0.24, 0.17, TIMBRE_BELL, 0.003, 0.09))
	_register(&"match", [
		_make_sound(0.56, match0, [_noise(0.2, 0.14, 0.04, 0.45, 51, 0.6, 0.65)], 0.62),
		_make_sound(0.54, match1, [_noise(0.16, 0.12, 0.04, 0.55, 52, 0.7, 0.75)], 0.64),
		_make_sound(0.56, match2, [_noise(0.18, 0.15, 0.045, 0.35, 53, 0.65, 0.7)], 0.62),
		_make_sound(0.58, match3, [_noise(0.18, 0.15, 0.045, 0.4, 54, 0.55, 0.6)], 0.6),
	])

	var legacy_combo: Array[Dictionary] = []
	legacy_combo.append(_note(0.0, 146.83, 0.62, 0.22, TIMBRE_PAD, 0.008, 0.09))
	legacy_combo.append(_note(0.0, F_D4, 0.54, 0.17, TIMBRE_PAD, 0.03))
	legacy_combo.append_array(_notes([F_D5, F_FS5, F_A5, F_D6, F_E6], 0.0, 0.05, 0.2, 0.24, TIMBRE_BELL))
	_register(&"combo", [_make_sound(0.76, legacy_combo, [_noise(0.15, 0.3, 0.04, 0.35, 61, 0.35, 0.3)], 0.6)])

	var combo2_a: Array[Dictionary] = []
	combo2_a.append(_note(0.0, 146.83, 0.7, 0.24, TIMBRE_PAD, 0.008, 0.09))
	combo2_a.append(_note(0.0, F_D4, 0.58, 0.18, TIMBRE_PAD, 0.03))
	combo2_a.append_array(_notes([F_D5, F_FS5, F_A5, F_D6, F_FS6], 0.0, 0.06, 0.24, 0.25, TIMBRE_BELL))
	var combo2_b: Array[Dictionary] = []
	combo2_b.append(_note(0.0, 130.81, 0.68, 0.22, TIMBRE_PAD, 0.008, 0.09))
	combo2_b.append_array(_notes([F_E5, F_A5, F_B5, F_E6, F_A6], 0.0, 0.055, 0.22, 0.23, TIMBRE_MARIMBA))
	combo2_b.append(_note(0.26, F_B6, 0.34, 0.14, TIMBRE_FLUTE, 0.02))
	var combo2_c: Array[Dictionary] = []
	combo2_c.append(_note(0.0, 164.81, 0.68, 0.22, TIMBRE_PAD, 0.008, 0.09))
	combo2_c.append_array(_notes([F_G5, F_B5, F_D6, F_G6, F_B6], 0.0, 0.06, 0.22, 0.22, TIMBRE_GLASS, 0.002, 0.08))
	_register(&"combo_2", [
		_make_sound(0.86, combo2_a, [_noise(0.16, 0.32, 0.045, 0.34, 63, 0.45, 0.35)], 0.6),
		_make_sound(0.86, combo2_b, [_noise(0.12, 0.3, 0.04, 0.45, 64, 0.3, 0.45)], 0.62),
		_make_sound(0.84, combo2_c, [_noise(0.18, 0.3, 0.04, 0.55, 65, 0.65, 0.6)], 0.58),
	])

	var combo3_a: Array[Dictionary] = []
	combo3_a.append(_note(0.0, 110.0, 0.86, 0.24, TIMBRE_PAD, 0.008, 0.1))
	combo3_a.append(_note(0.0, 220.0, 0.78, 0.18, TIMBRE_PAD, 0.03))
	combo3_a.append(_note(0.0, 440.0, 0.7, 0.12, TIMBRE_PAD, 0.03))
	combo3_a.append_array(_notes([F_D5, F_FS5, F_A5, F_D6, F_E6, F_A6], 0.0, 0.05, 0.24, 0.26, TIMBRE_BELL))
	combo3_a.append(_note(0.28, F_A5, 0.5, 0.16, TIMBRE_FLUTE, 0.03))
	var combo3_b: Array[Dictionary] = []
	combo3_b.append(_note(0.0, 98.0, 0.84, 0.24, TIMBRE_PAD, 0.008, 0.1))
	combo3_b.append(_note(0.0, 196.0, 0.74, 0.17, TIMBRE_PAD, 0.03))
	combo3_b.append_array(_notes([F_G5, F_B5, F_D6, F_G6, F_B6, F_D7], 0.0, 0.052, 0.22, 0.23, TIMBRE_GLASS, 0.002, 0.08))
	var combo3_c: Array[Dictionary] = []
	combo3_c.append(_note(0.0, 123.47, 0.84, 0.23, TIMBRE_BRASS, 0.008, 0.1))
	combo3_c.append_array(_notes([F_B4, F_E5, F_FS5, F_B5, F_E6, F_FS6], 0.0, 0.055, 0.24, 0.24, TIMBRE_MARIMBA))
	_register(&"combo_3", [
		_make_sound(1.02, combo3_a, [_noise(0.12, 0.44, 0.05, 0.32, 67, 0.5, 0.35)], 0.58),
		_make_sound(1.0, combo3_b, [_noise(0.12, 0.4, 0.045, 0.55, 68, 0.4, 0.55)], 0.56),
		_make_sound(1.0, combo3_c, [_noise(0.1, 0.4, 0.055, 0.38, 69, 0.3, 0.35)], 0.56),
	])

	var combo4_a: Array[Dictionary] = []
	combo4_a.append(_note(0.0, 73.42, 1.0, 0.26, TIMBRE_PAD, 0.008, 0.12))
	combo4_a.append(_note(0.0, 146.83, 0.92, 0.22, TIMBRE_PAD, 0.03))
	combo4_a.append(_note(0.0, F_D4, 0.82, 0.16, TIMBRE_PAD, 0.03))
	combo4_a.append_array(_notes([F_D5, F_FS5, F_A5, F_D6, F_E6, F_A6, F_D7], 0.0, 0.042, 0.24, 0.24, TIMBRE_BELL))
	combo4_a.append(_note(0.34, F_A5, 0.52, 0.17, TIMBRE_FLUTE, 0.03))
	var combo4_b: Array[Dictionary] = []
	combo4_b.append(_note(0.0, 65.41, 1.0, 0.25, TIMBRE_SUB, 0.006, 0.12))
	combo4_b.append(_note(0.0, 130.81, 0.86, 0.2, TIMBRE_BRASS, 0.008, 0.1))
	combo4_b.append_array(_notes([F_G5, F_B5, F_D6, F_G6, F_B6, F_D7], 0.0, 0.045, 0.22, 0.2, TIMBRE_GLASS, 0.002, 0.08))
	combo4_b.append(_note(0.1, F_G4, 0.7, 0.16, TIMBRE_FLUTE, 0.03))
	var combo4_c: Array[Dictionary] = []
	combo4_c.append(_note(0.0, 82.41, 1.0, 0.25, TIMBRE_PAD, 0.008, 0.12))
	combo4_c.append(_note(0.0, 164.81, 0.88, 0.2, TIMBRE_BRASS, 0.008, 0.1))
	combo4_c.append_array(_notes([F_E5, F_A5, F_B5, F_E6, F_A6, F_B6], 0.0, 0.048, 0.24, 0.22, TIMBRE_MARIMBA))
	_register(&"combo_4", [
		_make_sound(1.2, combo4_a, [_noise(0.1, 0.56, 0.06, 0.3, 71, 0.5, 0.35)], 0.56),
		_make_sound(1.2, combo4_b, [_noise(0.1, 0.5, 0.055, 0.05, 72, 0.4, 0.2)], 0.54),
		_make_sound(1.18, combo4_c, [_noise(0.12, 0.52, 0.055, 0.42, 73, 0.6, 0.5)], 0.55),
	])

	var rainbow_a: Array[Dictionary] = []
	rainbow_a.append(_note(0.0, 110.0, 0.84, 0.22, TIMBRE_PAD, 0.008, 0.1))
	rainbow_a.append(_note(0.0, F_E4, 0.76, 0.12, TIMBRE_PAD, 0.03))
	rainbow_a.append(_note(0.0, F_B4, 0.76, 0.11, TIMBRE_PAD, 0.03))
	rainbow_a.append_array(_notes([F_E5, F_A5, F_B5, F_E6, F_A6, F_B6, F_D7], 0.0, 0.05, 0.22, 0.22, TIMBRE_BELL))
	var rainbow_b: Array[Dictionary] = []
	rainbow_b.append(_note(0.0, 98.0, 0.84, 0.22, TIMBRE_PAD, 0.008, 0.1))
	rainbow_b.append_array(_notes([F_G5, F_B5, F_D6, F_FS6, F_A6, F_B6], 0.0, 0.055, 0.22, 0.22, TIMBRE_GLASS, 0.002, 0.08))
	_register(&"rainbow_combo", [
		_make_sound(1.06, rainbow_a, [_noise(0.08, 0.5, 0.05, 0.42, 77, 0.65, 0.5)], 0.58),
		_make_sound(1.04, rainbow_b, [_noise(0.1, 0.46, 0.05, 0.6, 78, 0.35, 0.55)], 0.57),
	])

	var chip0: Array[Dictionary] = []
	chip0.append(_note(0.0, F_D6, 0.06, 0.32, TIMBRE_CHIP, 0.001, 0.035))
	chip0.append(_note(0.0, F_A5, 0.05, 0.12, TIMBRE_WOOD, 0.001, 0.03))
	var chip1: Array[Dictionary] = []
	chip1.append(_note(0.0, F_E6, 0.06, 0.3, TIMBRE_CHIP, 0.001, 0.035))
	chip1.append(_note(0.0, F_B5, 0.05, 0.12, TIMBRE_WOOD, 0.001, 0.03))
	var chip2: Array[Dictionary] = []
	chip2.append(_note(0.0, F_CS6, 0.06, 0.3, TIMBRE_WOOD, 0.001, 0.035))
	chip2.append(_note(0.0, F_FS5, 0.055, 0.13, TIMBRE_CHIP, 0.001, 0.03))
	var chip3: Array[Dictionary] = []
	chip3.append(_note(0.0, F_G6, 0.055, 0.26, TIMBRE_CHIP, 0.001, 0.03))
	chip3.append(_note(0.0, F_D6, 0.05, 0.14, TIMBRE_PLUCK, 0.001, 0.03))
	_register(&"score_chip", [
		_make_sound(0.13, chip0, [_noise(0.0, 0.035, 0.13, 0.68, 81, 0.68, 0.9)], 0.7),
		_make_sound(0.13, chip1, [_noise(0.0, 0.035, 0.12, 0.62, 82, 0.62, 0.88)], 0.7),
		_make_sound(0.13, chip2, [_noise(0.0, 0.04, 0.12, 0.58, 83, 0.58, 0.86)], 0.68),
		_make_sound(0.13, chip3, [_noise(0.0, 0.032, 0.11, 0.72, 84, 0.72, 0.92)], 0.7),
	])

	var mult0: Array[Dictionary] = []
	mult0.append(_note(0.0, F_A4, 0.08, 0.28, TIMBRE_BRASS, 0.004, 0.06))
	mult0.append(_note(0.0, F_A4, 0.14, 0.18, TIMBRE_SUB, 0.004, 0.07))
	var mult1: Array[Dictionary] = []
	mult1.append(_note(0.0, F_D5, 0.08, 0.25, TIMBRE_BRASS, 0.004, 0.06))
	mult1.append(_note(0.0, 146.83, 0.14, 0.2, TIMBRE_SUB, 0.004, 0.07))
	var mult2: Array[Dictionary] = []
	mult2.append(_note(0.0, F_E5, 0.08, 0.24, TIMBRE_PLUCK, 0.003, 0.05))
	mult2.append(_note(0.0, F_E4, 0.14, 0.2, TIMBRE_SUB, 0.004, 0.07))
	var mult3: Array[Dictionary] = []
	mult3.append(_note(0.0, F_FS5, 0.08, 0.24, TIMBRE_BRASS, 0.004, 0.06))
	mult3.append(_note(0.0, 185.0, 0.14, 0.2, TIMBRE_SUB, 0.004, 0.07))
	_register(&"score_mult", [
		_make_sound(0.17, mult0, [_noise(0.0, 0.08, 0.09, 0.1, 85, 0.08, 0.15)], 0.56),
		_make_sound(0.17, mult1, [_noise(0.0, 0.08, 0.09, 0.12, 86, 0.08, 0.15)], 0.56),
		_make_sound(0.17, mult2, [_noise(0.0, 0.06, 0.07, 0.4, 87, 0.2, 0.5)], 0.6),
		_make_sound(0.17, mult3, [_noise(0.0, 0.07, 0.08, 0.3, 88, 0.15, 0.4)], 0.58),
	])

	var total0: Array[Dictionary] = []
	total0.append(_note(0.0, F_D5, 0.14, 0.24, TIMBRE_BELL))
	total0.append(_note(0.05, F_FS5, 0.16, 0.2, TIMBRE_BELL))
	total0.append(_note(0.1, F_A5, 0.18, 0.17, TIMBRE_BELL))
	total0.append(_note(0.15, F_D6, 0.2, 0.14, TIMBRE_GLASS, 0.004))
	var total1: Array[Dictionary] = []
	total1.append(_note(0.0, F_E5, 0.12, 0.24, TIMBRE_MARIMBA, 0.003, 0.07))
	total1.append(_note(0.045, F_A5, 0.14, 0.2, TIMBRE_MARIMBA, 0.003, 0.07))
	total1.append(_note(0.09, F_B5, 0.18, 0.16, TIMBRE_GLASS, 0.004))
	var total2: Array[Dictionary] = []
	total2.append(_note(0.0, F_CS5, 0.13, 0.22, TIMBRE_BRASS, 0.004, 0.07))
	total2.append(_note(0.05, F_FS5, 0.15, 0.19, TIMBRE_BRASS, 0.004, 0.07))
	total2.append(_note(0.1, F_A5, 0.2, 0.15, TIMBRE_BELL, 0.004))
	_register(&"score_total", [
		_make_sound(0.36, total0, [_noise(0.02, 0.2, 0.055, 0.45, 91, 0.65, 0.7)], 0.62),
		_make_sound(0.36, total1, [_noise(0.02, 0.18, 0.055, 0.55, 92, 0.7, 0.8)], 0.64),
		_make_sound(0.38, total2, [_noise(0.02, 0.2, 0.05, 0.35, 93, 0.6, 0.6)], 0.6),
	])

	var jackpot0: Array[Dictionary] = []
	jackpot0.append(_note(0.0, 146.83, 0.68, 0.2, TIMBRE_PAD, 0.008, 0.1))
	jackpot0.append_array(_notes([F_D5, F_FS5, F_A5, F_D6, F_E6, F_A6, F_D7], 0.0, 0.055, 0.28, 0.24, TIMBRE_BELL))
	jackpot0.append_array(_notes([F_A5, F_D6], 0.24, 0.07, 0.26, 0.18, TIMBRE_GLASS, 0.002, 0.08))
	var jackpot1: Array[Dictionary] = []
	jackpot1.append(_note(0.0, 130.81, 0.68, 0.2, TIMBRE_PAD, 0.008, 0.1))
	jackpot1.append_array(_notes([F_E5, F_A5, F_B5, F_E6, F_A6, F_B6], 0.0, 0.06, 0.26, 0.23, TIMBRE_MARIMBA))
	jackpot1.append_array(_notes([F_D5, F_FS5, F_D6], 0.22, 0.06, 0.28, 0.17, TIMBRE_BRASS, 0.004, 0.08))
	_register(&"jackpot", [
		_make_sound(0.78, jackpot0, [_noise(0.28, 0.36, 0.07, 0.55, 95, 0.8, 0.75)], 0.58),
		_make_sound(0.76, jackpot1, [_noise(0.26, 0.34, 0.065, 0.4, 96, 0.65, 0.55)], 0.58),
	])

	var cash0: Array[Dictionary] = []
	cash0.append(_note(0.0, F_CS6, 0.09, 0.2, TIMBRE_GLASS, 0.001, 0.04))
	cash0.append(_note(0.06, F_E6, 0.12, 0.2, TIMBRE_GLASS, 0.001, 0.05))
	cash0.append(_note(0.12, F_A6, 0.2, 0.18, TIMBRE_BELL, 0.002, 0.08))
	cash0.append(_note(0.12, F_A5, 0.16, 0.14, TIMBRE_PLUCK, 0.003, 0.05))
	var cash1: Array[Dictionary] = []
	cash1.append(_note(0.0, F_D6, 0.1, 0.2, TIMBRE_CHIP, 0.001, 0.04))
	cash1.append(_note(0.055, F_FS6, 0.12, 0.18, TIMBRE_GLASS, 0.001, 0.05))
	cash1.append(_note(0.11, F_D7, 0.22, 0.16, TIMBRE_BELL, 0.002, 0.08))
	_register(&"cash", [
		_make_sound(0.36, cash0, [_noise(0.0, 0.16, 0.06, 0.62, 97, 0.74, 0.85)], 0.66),
		_make_sound(0.36, cash1, [_noise(0.0, 0.14, 0.06, 0.7, 98, 0.6, 0.85)], 0.66),
	])

	var card0: Array[Dictionary] = []
	card0.append(_note(0.0, F_A5, 0.1, 0.2, TIMBRE_PLUCK, 0.002, 0.05))
	card0.append(_note(0.06, F_D6, 0.16, 0.16, TIMBRE_BELL, 0.003, 0.08))
	var card1: Array[Dictionary] = []
	card1.append(_note(0.0, F_B5, 0.1, 0.18, TIMBRE_MARIMBA, 0.002, 0.05))
	card1.append(_note(0.055, F_FS6, 0.15, 0.15, TIMBRE_GLASS, 0.003, 0.08))
	_register(&"card_pick", [
		_make_sound(0.26, card0, [_noise(0.0, 0.16, 0.11, 0.3, 99, 0.75, 0.6)], 0.62),
		_make_sound(0.26, card1, [_noise(0.0, 0.15, 0.1, 0.6, 100, 0.35, 0.6)], 0.62),
	])

	var goal0: Array[Dictionary] = []
	goal0.append(_note(0.0, F_E6, 0.14, 0.2, TIMBRE_GLASS, 0.002, 0.06))
	goal0.append(_note(0.06, F_A6, 0.2, 0.18, TIMBRE_BELL, 0.002, 0.08))
	goal0.append(_note(0.12, F_D7, 0.22, 0.14, TIMBRE_BELL, 0.002, 0.08))
	var goal1: Array[Dictionary] = []
	goal1.append(_note(0.0, F_D5, 0.12, 0.2, TIMBRE_MARIMBA, 0.002, 0.06))
	goal1.append(_note(0.05, F_A5, 0.14, 0.18, TIMBRE_MARIMBA, 0.002, 0.06))
	goal1.append(_note(0.1, F_D6, 0.22, 0.15, TIMBRE_BELL, 0.002, 0.08))
	_register(&"goal", [
		_make_sound(0.38, goal0, [_noise(0.08, 0.2, 0.04, 0.55, 103, 0.7, 0.8)], 0.62),
		_make_sound(0.38, goal1, [_noise(0.06, 0.18, 0.04, 0.45, 104, 0.65, 0.7)], 0.62),
	])


func _build_event_sounds() -> void:
	var lever0: Array[Dictionary] = []
	lever0.append(_note(0.0, 293.66, 0.32, 0.22, TIMBRE_PAD, 0.03))
	lever0.append(_note(0.03, 440.0, 0.3, 0.18, TIMBRE_PAD, 0.03))
	lever0.append_array(_notes([F_D5, F_FS5, F_A5, F_B5, F_D6], 0.07, 0.045, 0.22, 0.23, TIMBRE_PLUCK))
	var lever1: Array[Dictionary] = []
	lever1.append(_note(0.0, 220.0, 0.3, 0.22, TIMBRE_BRASS, 0.006, 0.08))
	lever1.append_array(_notes([F_A4, F_D5, F_FS5, F_A5, F_D6], 0.05, 0.05, 0.22, 0.23, TIMBRE_MARIMBA, 0.002, 0.06))
	var lever2: Array[Dictionary] = []
	lever2.append(_note(0.0, 164.81, 0.34, 0.22, TIMBRE_PAD, 0.02))
	lever2.append_array(_notes([F_G5, F_B5, F_D6, F_G6, F_A6], 0.06, 0.047, 0.22, 0.22, TIMBRE_GLASS, 0.002, 0.08))
	_register(&"lever", [
		_make_sound(0.48, lever0, [_noise(0.0, 0.3, 0.15, 0.07, 7, 0.35, 0.35)], 0.5),
		_make_sound(0.48, lever1, [_noise(0.0, 0.28, 0.13, 0.3, 8, 0.65, 0.55)], 0.52),
		_make_sound(0.48, lever2, [_noise(0.0, 0.3, 0.13, 0.55, 9, 0.25, 0.55)], 0.52),
	])

	var exp0: Array[Dictionary] = []
	exp0.append(_note(0.0, 98.0, 0.34, 0.46, TIMBRE_PAD, 0.006, 0.08, 0.55))
	exp0.append(_note(0.015, 293.66, 0.26, 0.12, TIMBRE_BELL))
	var exp1: Array[Dictionary] = []
	exp1.append(_note(0.0, 73.42, 0.36, 0.4, TIMBRE_SUB, 0.004, 0.08, 0.6))
	exp1.append(_note(0.02, F_D4, 0.24, 0.16, TIMBRE_BRASS, 0.004, 0.07, 0.7))
	_register(&"explosion", [
		_make_sound(0.38, exp0, [_noise(0.0, 0.34, 0.28, 0.055, 3, 0.06, 0.15)], 0.32),
		_make_sound(0.38, exp1, [_noise(0.0, 0.3, 0.24, 0.25, 4, 0.08, 0.3)], 0.34),
	])

	var reward0: Array[Dictionary] = []
	reward0.append(_note(0.0, F_D4, 0.58, 0.15, TIMBRE_PAD, 0.03))
	reward0.append(_note(0.0, F_FS4, 0.58, 0.11, TIMBRE_PAD, 0.03))
	reward0.append(_note(0.0, F_A4, 0.58, 0.1, TIMBRE_PAD, 0.03))
	reward0.append_array(_notes([F_D5, F_FS5, F_A5, F_D6], 0.0, 0.07, 0.24, 0.24, TIMBRE_BELL))
	var reward1: Array[Dictionary] = []
	reward1.append(_note(0.0, F_G4, 0.58, 0.14, TIMBRE_PAD, 0.03))
	reward1.append(_note(0.0, F_B4, 0.58, 0.11, TIMBRE_PAD, 0.03))
	reward1.append_array(_notes([F_G5, F_B5, F_D6, F_G6], 0.0, 0.065, 0.25, 0.22, TIMBRE_MARIMBA, 0.002, 0.07))
	var reward2: Array[Dictionary] = []
	reward2.append(_note(0.0, F_A4, 0.58, 0.14, TIMBRE_PAD, 0.03))
	reward2.append(_note(0.0, F_E5, 0.56, 0.1, TIMBRE_PAD, 0.03))
	reward2.append_array(_notes([F_A5, F_CS6, F_E6, F_A6], 0.0, 0.07, 0.24, 0.22, TIMBRE_GLASS, 0.002, 0.08))
	_register(&"reward", [
		_make_sound(0.72, reward0, [_noise(0.14, 0.42, 0.035, 0.4, 13, 0.45, 0.35)], 0.6),
		_make_sound(0.7, reward1, [_noise(0.12, 0.4, 0.035, 0.55, 14, 0.5, 0.45)], 0.62),
		_make_sound(0.72, reward2, [_noise(0.12, 0.4, 0.035, 0.65, 15, 0.4, 0.55)], 0.58),
	])

	var clear0: Array[Dictionary] = []
	clear0.append(_note(0.0, F_D5, 0.13, 0.24, TIMBRE_BELL))
	clear0.append(_note(0.055, F_FS5, 0.13, 0.22, TIMBRE_BELL))
	clear0.append(_note(0.11, F_A5, 0.15, 0.2, TIMBRE_BELL))
	clear0.append(_note(0.17, F_D6, 0.28, 0.18, TIMBRE_BELL))
	var clear1: Array[Dictionary] = []
	clear1.append_array(_notes([F_E5, F_A5, F_B5, F_E6], 0.0, 0.06, 0.26, 0.22, TIMBRE_MARIMBA, 0.002, 0.07))
	clear1.append(_note(0.2, F_A6, 0.26, 0.15, TIMBRE_GLASS, 0.002, 0.08))
	_register(&"floor_clear", [
		_make_sound(0.6, clear0, [_noise(0.12, 0.34, 0.055, 0.5, 107, 0.7, 0.7)], 0.63),
		_make_sound(0.6, clear1, [_noise(0.14, 0.32, 0.05, 0.65, 108, 0.35, 0.7)], 0.62),
	])

	var start0: Array[Dictionary] = []
	start0.append(_note(0.0, F_A5, 0.16, 0.2, TIMBRE_GLASS, 0.003, 0.07))
	start0.append(_note(0.07, F_D6, 0.22, 0.18, TIMBRE_BELL, 0.003, 0.09))
	var start1: Array[Dictionary] = []
	start1.append(_note(0.0, F_D5, 0.16, 0.2, TIMBRE_MARIMBA, 0.003, 0.07))
	start1.append(_note(0.07, F_A5, 0.24, 0.17, TIMBRE_BELL, 0.003, 0.09))
	_register(&"floor_start", [
		_make_sound(0.44, start0, [_noise(0.0, 0.26, 0.05, 0.3, 109, 0.7, 0.55)], 0.62),
		_make_sound(0.44, start1, [_noise(0.0, 0.24, 0.05, 0.55, 110, 0.3, 0.55)], 0.62),
	])

	var boss: Array[Dictionary] = []
	boss.append(_note(0.0, 55.0, 0.72, 0.36, TIMBRE_SUB, 0.006, 0.12, 1.12))
	boss.append(_note(0.0, F_A4, 0.54, 0.16, TIMBRE_BRASS, 0.01, 0.12, 0.94))
	boss.append(_note(0.2, 65.41, 0.5, 0.18, TIMBRE_PAD, 0.02, 0.12, 0.88))
	_register(&"boss_intro", [
		_make_sound(0.78, boss, [_noise(0.0, 0.5, 0.15, 0.08, 115, 0.2, 0.3)], 0.44),
	])

	var defeat0: Array[Dictionary] = []
	defeat0.append(_note(0.0, F_A4, 0.24, 0.28, TIMBRE_PLUCK, 0.006, 0.08, 0.74))
	defeat0.append(_note(0.11, F_FS4, 0.26, 0.24, TIMBRE_PLUCK, 0.008, 0.08, 0.78))
	defeat0.append(_note(0.23, F_D4, 0.34, 0.2, TIMBRE_PAD, 0.01, 0.1, 0.82))
	var defeat1: Array[Dictionary] = []
	defeat1.append(_note(0.0, 220.0, 0.24, 0.26, TIMBRE_BRASS, 0.008, 0.08, 0.8))
	defeat1.append(_note(0.12, 174.61, 0.26, 0.22, TIMBRE_BRASS, 0.008, 0.08, 0.8))
	defeat1.append(_note(0.24, 110.0, 0.36, 0.24, TIMBRE_SUB, 0.008, 0.1, 0.85))
	_register(&"defeat", [
		_make_sound(0.6, defeat0, [_noise(0.0, 0.3, 0.07, 0.08, 117, 0.06, 0.15)], 0.5),
		_make_sound(0.6, defeat1, [_noise(0.06, 0.3, 0.08, 0.08, 118, 0.05, 0.15)], 0.46),
	])

	var damage0: Array[Dictionary] = []
	damage0.append(_note(0.0, 196.0, 0.24, 0.32, TIMBRE_PLUCK, 0.006, 0.07, 0.74))
	damage0.append(_note(0.075, 155.56, 0.27, 0.26, TIMBRE_PLUCK, 0.008, 0.08, 0.78))
	var damage1: Array[Dictionary] = []
	damage1.append(_note(0.0, 174.61, 0.22, 0.3, TIMBRE_BRASS, 0.006, 0.07, 0.74))
	damage1.append(_note(0.07, 130.81, 0.28, 0.26, TIMBRE_SUB, 0.006, 0.08, 0.78))
	_register(&"damage", [
		_make_sound(0.38, damage0, [_noise(0.0, 0.22, 0.14, 0.055, 11, 0.08, 0.15)], 0.42),
		_make_sound(0.38, damage1, [_noise(0.0, 0.2, 0.12, 0.3, 12, 0.08, 0.3)], 0.46),
	])

	var undo0: Array[Dictionary] = []
	undo0.append(_note(0.0, F_FS5, 0.1, 0.28, TIMBRE_PLUCK))
	undo0.append(_note(0.06, F_D5, 0.13, 0.26, TIMBRE_PLUCK))
	var undo1: Array[Dictionary] = []
	undo1.append(_note(0.0, F_B5, 0.09, 0.22, TIMBRE_WOOD, 0.002, 0.05))
	undo1.append(_note(0.055, F_E5, 0.12, 0.2, TIMBRE_MARIMBA, 0.002, 0.06))
	_register(&"undo", [
		_make_sound(0.22, undo0, [_noise(0.0, 0.08, 0.05, 0.4, 119, 0.3, 0.5)], 0.62),
		_make_sound(0.22, undo1, [_noise(0.0, 0.07, 0.06, 0.6, 120, 0.4, 0.65)], 0.64),
	])

	var shuffle0: Array[Dictionary] = []
	shuffle0.append(_note(0.0, F_A4, 0.14, 0.22, TIMBRE_PLUCK, 0.003, 0.06, 1.12))
	shuffle0.append(_note(0.08, F_D5, 0.14, 0.2, TIMBRE_PLUCK, 0.003, 0.06, 1.12))
	shuffle0.append(_note(0.16, F_FS5, 0.18, 0.18, TIMBRE_GLASS, 0.003, 0.07, 1.12))
	var shuffle1: Array[Dictionary] = []
	shuffle1.append(_note(0.0, F_E5, 0.14, 0.2, TIMBRE_MARIMBA, 0.002, 0.06, 0.9))
	shuffle1.append(_note(0.08, F_B4, 0.14, 0.19, TIMBRE_MARIMBA, 0.002, 0.06, 0.9))
	shuffle1.append(_note(0.16, F_G4, 0.18, 0.17, TIMBRE_WOOD, 0.002, 0.06, 0.9))
	_register(&"shuffle", [
		_make_sound(0.4, shuffle0, [_noise(0.0, 0.32, 0.13, 0.2, 121, 0.7, 0.6)], 0.58),
		_make_sound(0.4, shuffle1, [_noise(0.0, 0.3, 0.12, 0.65, 122, 0.22, 0.6)], 0.6),
	])

	var reroll0: Array[Dictionary] = []
	reroll0.append(_note(0.0, F_D5, 0.09, 0.24, TIMBRE_WOOD, 0.002, 0.05))
	reroll0.append(_note(0.045, F_A5, 0.1, 0.2, TIMBRE_WOOD, 0.002, 0.05))
	reroll0.append(_note(0.09, F_D6, 0.14, 0.17, TIMBRE_GLASS, 0.002, 0.06))
	var reroll1: Array[Dictionary] = []
	reroll1.append(_note(0.0, F_B5, 0.09, 0.22, TIMBRE_CHIP, 0.001, 0.04))
	reroll1.append(_note(0.05, F_E6, 0.1, 0.18, TIMBRE_MARIMBA, 0.002, 0.05))
	reroll1.append(_note(0.1, F_A6, 0.14, 0.15, TIMBRE_BELL, 0.002, 0.06))
	_register(&"reroll", [
		_make_sound(0.3, reroll0, [_noise(0.0, 0.2, 0.1, 0.35, 123, 0.75, 0.65)], 0.62),
		_make_sound(0.3, reroll1, [_noise(0.0, 0.18, 0.09, 0.65, 124, 0.35, 0.65)], 0.64),
	])

	var victory: Array[Dictionary] = []
	victory.append(_note(0.0, F_D4, 0.9, 0.16, TIMBRE_PAD, 0.03))
	victory.append(_note(0.0, F_A4, 0.9, 0.12, TIMBRE_PAD, 0.03))
	victory.append(_note(0.0, F_D5, 0.86, 0.1, TIMBRE_PAD, 0.03))
	victory.append_array(_notes([F_D5, F_FS5, F_A5, F_D6, F_E6, F_A6, F_D7], 0.08, 0.06, 0.26, 0.24, TIMBRE_BELL))
	victory.append_array(_notes([F_G4, F_B4, F_G5, F_B5, F_D6, F_G6], 0.48, 0.055, 0.26, 0.2, TIMBRE_MARIMBA, 0.002, 0.08))
	_register(&"victory", [
		_make_sound(1.08, victory, [_noise(0.2, 0.7, 0.06, 0.45, 125, 0.7, 0.6)], 0.58),
	])


func _notes(
	freqs: Array,
	start_time: float,
	step: float,
	duration: float,
	amplitude: float,
	timbre: int = TIMBRE_BELL,
	attack: float = 0.006,
	release: float = 0.08,
	slide_ratio: float = 1.0
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index in freqs.size():
		result.append(_note(
			start_time + float(index) * step,
			float(freqs[index]),
			duration,
			amplitude,
			timbre,
			attack,
			release,
			slide_ratio
		))
	return result


func _note(
	start: float,
	freq: float,
	duration: float,
	amplitude: float,
	timbre: int = TIMBRE_BELL,
	attack: float = 0.008,
	release: float = 0.06,
	slide_ratio: float = 1.0,
	vibrato_rate: float = 0.0,
	vibrato_depth: float = 0.0
) -> Dictionary:
	return {
		"start": start,
		"freq": freq,
		"duration": duration,
		"amplitude": amplitude,
		"timbre": timbre,
		"attack": attack,
		"release": release,
		"slide": slide_ratio,
		"vibrato_rate": vibrato_rate,
		"vibrato_depth": vibrato_depth,
	}


func _noise(
	start: float,
	duration: float,
	amplitude: float,
	cutoff: float,
	seed_value: int,
	cutoff_end: float = -1.0,
	bandpass: float = 0.0
) -> Dictionary:
	return {
		"start": start,
		"duration": duration,
		"amplitude": amplitude,
		"cutoff": cutoff,
		"cutoff_end": cutoff if cutoff_end < 0.0 else cutoff_end,
		"bandpass": bandpass,
		"seed": seed_value,
	}


func _make_sound(
	duration: float,
	notes: Array[Dictionary],
	noise_events: Array[Dictionary],
	smooth: float
) -> AudioStreamWAV:
	var sample_count := maxi(int(float(SAMPLE_RATE) * duration), 1)
	var mix := PackedFloat32Array()
	mix.resize(sample_count)
	mix.fill(0.0)
	for note in notes:
		_mix_note(mix, note)
	for noise_event in noise_events:
		_mix_noise(mix, noise_event)
	return _encode_mix(mix, smooth)


func _mix_note(mix: PackedFloat32Array, note: Dictionary) -> void:
	var start_time: float = note.get("start", 0.0)
	var freq: float = note.get("freq", 440.0)
	var duration: float = note.get("duration", 0.2)
	var amplitude: float = note.get("amplitude", 0.25)
	var timbre: int = note.get("timbre", TIMBRE_BELL)
	var attack: float = note.get("attack", 0.008)
	var release: float = note.get("release", 0.06)
	var slide_ratio: float = note.get("slide", 1.0)
	var vibrato_rate: float = note.get("vibrato_rate", 0.0)
	var vibrato_depth: float = note.get("vibrato_depth", 0.0)
	var start_index := maxi(int(start_time * float(SAMPLE_RATE)), 0)
	var note_samples := maxi(int(duration * float(SAMPLE_RATE)), 1)
	var end_index := mini(start_index + note_samples, mix.size())
	var phase := 0.0
	for index in range(start_index, end_index):
		var t := float(index - start_index) / float(SAMPLE_RATE)
		var ratio := t / maxf(duration, 0.0001)
		var current_freq := freq
		if absf(slide_ratio - 1.0) > 0.0001:
			current_freq = freq * pow(slide_ratio, ratio)
		if vibrato_depth > 0.0:
			current_freq *= 1.0 + sin(TAU * vibrato_rate * t) * vibrato_depth * smoothstep(0.0, 0.18, t)
		phase += TAU * current_freq / float(SAMPLE_RATE)
		var wave := _oscillator(phase, timbre, ratio)
		var env_attack := clampf(t / maxf(attack, 0.0001), 0.0, 1.0)
		var env_decay := exp(-3.4 * ratio) * 0.78 + exp(-1.2 * ratio) * 0.22
		if timbre == TIMBRE_WOOD or timbre == TIMBRE_CHIP or timbre == TIMBRE_MARIMBA:
			env_decay = exp(-6.0 * ratio) * 0.7 + exp(-1.8 * ratio) * 0.3
		elif timbre == TIMBRE_SUB:
			env_decay = exp(-1.9 * ratio) * 0.75 + exp(-0.8 * ratio) * 0.25
		var env_release := clampf((1.0 - ratio) * duration / maxf(release, 0.0001), 0.0, 1.0)
		mix[index] += wave * env_attack * env_decay * env_release * amplitude


func _oscillator(phase: float, timbre: int, ratio: float) -> float:
	match timbre:
		TIMBRE_BELL:
			return (
				sin(phase)
				+ 0.24 * sin(phase * 2.0) * exp(-3.2 * ratio)
				+ 0.09 * sin(phase * 3.0) * exp(-5.0 * ratio)
			) * 0.72
		TIMBRE_PLUCK:
			var triangle := 2.0 / PI * asin(sin(phase))
			return (
				triangle * 0.68
				+ sin(phase) * 0.32
				+ 0.12 * sin(phase * 2.0) * exp(-4.0 * ratio)
			) * 0.62
		TIMBRE_FLUTE:
			return (sin(phase) + 0.18 * sin(phase * 2.0) + 0.05 * sin(phase * 3.0)) * 0.72
		TIMBRE_PAD:
			return (
				sin(phase)
				+ 0.22 * sin(phase * 2.0)
				+ 0.08 * sin(phase * 3.0)
				+ 0.03 * sin(phase * 4.0)
			) * 0.68
		TIMBRE_WOOD:
			return (
				sin(phase)
				+ 0.34 * sin(phase * 4.0) * exp(-7.0 * ratio)
				+ 0.14 * sin(phase * 9.0) * exp(-11.0 * ratio)
			) * 0.74
		TIMBRE_CHIP:
			return (
				sin(phase)
				+ 0.45 * sin(phase * 2.31) * exp(-8.0 * ratio)
				+ 0.22 * sin(phase * 3.73) * exp(-12.0 * ratio)
			) * 0.7
		TIMBRE_MARIMBA:
			return (sin(phase) + 0.28 * sin(phase * 4.0) * exp(-5.0 * ratio)) * 0.72
		TIMBRE_BRASS:
			return (
				sin(phase)
				+ 0.48 * sin(phase * 2.0)
				+ 0.3 * sin(phase * 3.0)
				+ 0.18 * sin(phase * 4.0)
				+ 0.09 * sin(phase * 5.0)
			) * 0.46
		TIMBRE_GLASS:
			return (
				sin(phase)
				+ 0.32 * sin(phase * 2.76) * exp(-2.5 * ratio)
				+ 0.16 * sin(phase * 5.4) * exp(-5.0 * ratio)
			) * 0.7
		TIMBRE_SUB:
			return (sin(phase) + 0.12 * sin(phase * 2.0)) * 0.86
	return sin(phase) * 0.72


func _mix_noise(mix: PackedFloat32Array, noise_event: Dictionary) -> void:
	var start_time: float = noise_event.get("start", 0.0)
	var duration: float = noise_event.get("duration", 0.2)
	var amplitude: float = noise_event.get("amplitude", 0.1)
	var cutoff_start: float = noise_event.get("cutoff", 0.1)
	var cutoff_end: float = noise_event.get("cutoff_end", cutoff_start)
	var bandpass: float = noise_event.get("bandpass", 0.0)
	var seed_value: int = noise_event.get("seed", 1)
	var start_index := maxi(int(start_time * float(SAMPLE_RATE)), 0)
	var noise_samples := maxi(int(duration * float(SAMPLE_RATE)), 1)
	var end_index := mini(start_index + noise_samples, mix.size())
	var count := maxi(end_index - start_index, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var filtered := 0.0
	var slow := 0.0
	for index in range(start_index, end_index):
		var ratio := float(index - start_index) / float(count)
		var env_attack := clampf(ratio / 0.12, 0.0, 1.0)
		var envelope := env_attack * pow(1.0 - ratio, 1.8)
		var cutoff := lerpf(cutoff_start, cutoff_end, ratio)
		filtered += cutoff * (rng.randf_range(-1.0, 1.0) - filtered)
		slow += cutoff * 0.25 * (filtered - slow)
		var value := lerpf(filtered, filtered - slow, clampf(bandpass, 0.0, 1.0))
		mix[index] += value * envelope * amplitude


func _encode_mix(mix: PackedFloat32Array, smooth: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	var lowpassed := 0.0
	var fade_samples := 128
	var fade_start := maxi(mix.size() - fade_samples, 0)
	for index in mix.size():
		lowpassed += smooth * (mix[index] - lowpassed)
		var sample := tanh(lowpassed) * 0.86
		if index >= fade_start:
			sample *= float(mix.size() - 1 - index) / float(fade_samples)
		data.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream
