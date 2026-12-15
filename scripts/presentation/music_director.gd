class_name MusicDirector
extends Node

const SAMPLE_RATE := 16000
const BASE_VOLUME_DB := -11.0
const FADE_TIME := 0.8
const TIMBRE_PAD := 0
const TIMBRE_BELL := 1
const TIMBRE_PLUCK := 2
const TIMBRE_BASS := 3
const TRACK_DURATION := 19.2
const CHORD_LENGTH := 1.2
const CHORD_COUNT := 16

var _players: Array[AudioStreamPlayer] = []
var _active_player := 0
var _streams: Dictionary = {}
var _current_state := ""
var _master_scale := 1.0
var _music_scale := 0.65
var _muted := false
var _fade_tween: Tween
var _window_inactive := false
var _track_variant: StringName = &"default"


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_window().focus_exited.connect(func() -> void: set_window_inactive(true))
	get_window().focus_entered.connect(func() -> void: set_window_inactive(false))
	_window_inactive = not get_window().has_focus()
	for player_index in 2:
		var player := AudioStreamPlayer.new()
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)


func set_volumes(master_percent: int, music_percent: int) -> void:
	_master_scale = clampf(float(master_percent) / 100.0, 0.0, 1.0)
	_music_scale = clampf(float(music_percent) / 100.0, 0.0, 1.0)
	if _players.is_empty() or _current_state.is_empty() or _current_state == "silent":
		return
	var target_db := _target_volume_db()
	if _muted or target_db <= -79.0:
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		for player in _players:
			player.volume_db = -80.0
			player.stop()
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	var player := _players[_active_player]
	_players[1 - _active_player].stop()
	if player.playing:
		player.volume_db = target_db
	else:
		_start_state(_current_state, true)


func set_muted(value: bool) -> void:
	_muted = value
	if _players.is_empty() or _current_state.is_empty() or _current_state == "silent":
		return
	if value:
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		for player in _players:
			player.volume_db = -80.0
			player.stop()
	else:
		_start_state(_current_state, true)


func set_state(state_name: String) -> void:
	if _muted:
		_current_state = state_name
		return
	if state_name == _current_state:
		return
	_current_state = state_name
	if DisplayServer.get_name() == "headless" or _players.is_empty():
		return
	if state_name.is_empty() or state_name == "silent":
		_stop_all()
		return
	_start_state(state_name, false)


func set_track_variant(variant_id: StringName) -> void:
	if variant_id == _track_variant:
		return
	_track_variant = variant_id
	_streams.clear()
	if _current_state.is_empty():
		return
	if DisplayServer.get_name() == "headless" or _players.is_empty():
		return
	_start_state(_current_state, true)


func get_track_variant() -> StringName:
	return _track_variant


func get_state() -> String:
	return _current_state


func _start_state(state_name: String, restart: bool) -> void:
	if not _streams.has(state_name):
		var path := "res://assets/music/%s_%s.ogg" % [state_name, String(_track_variant)]
		if ResourceLoader.exists(path):
			var recorded: AudioStreamOggVorbis = load(path)
			recorded.loop = true
			_streams[state_name] = recorded
		else:
			_streams[state_name] = _build_track(state_name)
	var stream: AudioStream = _streams[state_name]
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	var old_index := _active_player
	var new_index := 1 - old_index if not restart else old_index
	var old_player := _players[old_index]
	var new_player := _players[new_index]
	if restart:
		new_player = old_player
	_active_player = new_index
	new_player.stream = stream
	new_player.volume_db = -80.0
	# Start at the corresponding musical position when the intensity changes.
	var position := old_player.get_playback_position() if old_player.playing else 0.0
	new_player.play(fmod(position, maxf(stream.get_length(), 1.0)))
	new_player.stream_paused = _window_inactive
	var target_db := _target_volume_db()
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(new_player, "volume_db", target_db, FADE_TIME) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_OUT)
	if not restart and old_player.playing:
		_fade_tween.tween_property(old_player, "volume_db", -80.0, FADE_TIME) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN)
		_fade_tween.chain().tween_callback(old_player.stop)


func _stop_all() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	for player in _players:
		player.stop()
		player.volume_db = -80.0


func _target_volume_db() -> float:
	var scale := _master_scale * _music_scale
	if _muted or scale <= 0.001:
		return -80.0
	return BASE_VOLUME_DB + linear_to_db(clampf(scale, 0.0001, 1.0))


func _build_track(state_name: String) -> AudioStreamWAV:
	var state := _state_config(state_name)
	var scale_freqs: Array[float] = []
	var source_freqs: Array = _array_from(state.get("scale", []))
	for freq_value in source_freqs:
		scale_freqs.append(float(freq_value))
	var progression: Array[float] = []
	var source_progression: Array = _array_from(state.get("progression", []))
	for freq_value in source_progression:
		progression.append(float(freq_value))
	if progression.is_empty():
		progression.append(146.83)
	var note_step := float(state.get("note_step", 0.2))
	var pad_amp := float(state.get("pad_amp", 0.1))
	var melody_amp := float(state.get("melody_amp", 0.13))
	var bass_amp := float(state.get("bass_amp", 0.12))
	var percussion_amp := float(state.get("percussion_amp", 0.0))
	var bell_layers := int(state.get("bell_layers", 1))
	var major_third := bool(state.get("major_third", false))
	if _track_variant == &"arcade":
		note_step *= 0.8
		melody_amp *= 1.18
		percussion_amp *= 1.25
	elif _track_variant == &"lofi":
		note_step *= 1.22
		pad_amp *= 1.24
		bass_amp *= 1.2
		melody_amp *= 0.88
		percussion_amp *= 0.7
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([state_name, "music", String(_track_variant)])
	var sample_count := int(TRACK_DURATION * float(SAMPLE_RATE))
	var mix := PackedFloat32Array()
	mix.resize(sample_count)
	mix.fill(0.0)
	var steps_per_chord := maxi(int(round(CHORD_LENGTH / maxf(note_step, 0.05))), 2)
	var contour: Array[int] = []
	var contour_source: Array = _array_from(state.get("contour", [0, 2, 4, 3, 5, 4, 2, 1]))
	for value in contour_source:
		contour.append(int(value))
	if contour.is_empty():
		contour = [0, 2, 4, 3, 5, 4, 2, 1]
	var rest_roll := 0.18
	for chord_index in CHORD_COUNT:
		var chord_start := float(chord_index) * CHORD_LENGTH
		var chord_root := progression[chord_index % progression.size()]
		var third_ratio := 1.26 if (major_third or chord_index % 2 == 0) else 1.19
		_mix_note(mix, chord_start, chord_root, CHORD_LENGTH * 1.1, pad_amp, TIMBRE_PAD, 0.28, 0.45)
		_mix_note(mix, chord_start, chord_root * third_ratio, CHORD_LENGTH * 1.05, pad_amp * 0.62, TIMBRE_PAD, 0.34, 0.5)
		_mix_note(mix, chord_start, chord_root * 1.5, CHORD_LENGTH * 1.05, pad_amp * 0.5, TIMBRE_PAD, 0.3, 0.45)
		var bass_hits := 2
		for hit in bass_hits:
			var hit_start := chord_start + float(hit) * CHORD_LENGTH * 0.5
			var bass_freq := chord_root * 0.5
			if hit == 1 and chord_index % 4 == 3:
				bass_freq *= 1.5
			_mix_note(mix, hit_start, bass_freq, CHORD_LENGTH * 0.48, bass_amp, TIMBRE_BASS, 0.03, 0.24)
		var phrase_index := chord_index / 4
		var phrase_pos := chord_index % 4
		for step in steps_per_chord:
			var mask_index := (step + phrase_pos * 2) % 4
			var should_play := mask_index != 1 and not (mask_index == 3 and phrase_index == 0 and step % 2 == 0)
			if rng.randf() < rest_roll:
				should_play = false
			if not should_play:
				continue
			var contour_index := (phrase_pos * steps_per_chord + step + phrase_index * 2) % contour.size()
			var degree := (chord_index * 2 + contour[contour_index]) % scale_freqs.size()
			var freq := scale_freqs[degree]
			var started_at := chord_start + float(step) * note_step
			var velocity := 1.0
			if step == 0:
				velocity = 1.16
			elif step == steps_per_chord - 1:
				velocity = 0.74
			for layer in bell_layers:
				var layer_freq := freq if layer == 0 else freq * 1.5
				var layer_start := started_at + float(layer) * note_step * 0.5
				var layer_gain := melody_amp / float(bell_layers)
				if layer > 0:
					layer_gain *= 0.55
				_mix_note(
					mix,
					layer_start,
					layer_freq,
					note_step * 1.85,
					layer_gain * velocity,
					TIMBRE_BELL if layer == 0 else TIMBRE_PLUCK,
					0.012,
					0.2
				)
		if phrase_index >= 2:
			var sparkle_count := 2
			for sparkle in sparkle_count:
				var sparkle_start := chord_start + CHORD_LENGTH * (0.25 + 0.5 * float(sparkle))
				var sparkle_degree := (degree_base(chord_index, contour) + sparkle * 2 + 3) % scale_freqs.size()
				_mix_note(
					mix,
					sparkle_start,
					scale_freqs[sparkle_degree],
					note_step * 1.2,
					melody_amp * 0.42,
					TIMBRE_PLUCK,
					0.01,
					0.16
				)
	if percussion_amp > 0.001:
		_mix_percussion(mix, state, percussion_amp)
	return _encode_loop(mix)


func degree_base(chord_index: int, contour: Array[int]) -> int:
	if contour.is_empty():
		return chord_index * 2
	return chord_index * 2 + contour[0]


func _state_config(state_name: String) -> Dictionary:
	match state_name:
		"menu":
			return {
				"scale": [293.66, 369.99, 440.0, 587.33, 739.99, 880.0, 987.77, 1174.66],
				"progression": [146.83, 185.0, 220.0, 164.81, 146.83, 185.0, 246.94, 196.0],
				"note_step": 0.4,
				"pad_amp": 0.13,
				"melody_amp": 0.1,
				"bass_amp": 0.09,
				"percussion_amp": 0.0,
				"bell_layers": 1,
				"major_third": true,
				"contour": [0, 2, 4, 3, 5, 4, 2, 1],
			}
		"boss":
			return {
				"scale": [220.0, 261.63, 293.66, 329.63, 392.0, 440.0, 523.25, 587.33],
				"progression": [110.0, 116.54, 98.0, 103.83, 110.0, 130.81, 98.0, 116.54],
				"note_step": 0.15,
				"pad_amp": 0.11,
				"melody_amp": 0.14,
				"bass_amp": 0.14,
				"percussion_amp": 0.075,
				"bell_layers": 2,
				"major_third": false,
				"contour": [0, 3, 5, 4, 6, 5, 3, 1],
			}
		"tension":
			return {
				"scale": [392.0, 415.3, 466.16, 523.25, 622.25, 698.46],
				"progression": [196.0, 207.65, 185.0, 196.0, 174.61, 185.0, 207.65, 196.0],
				"note_step": 0.16,
				"pad_amp": 0.1,
				"melody_amp": 0.12,
				"bass_amp": 0.12,
				"percussion_amp": 0.055,
				"bell_layers": 2,
				"major_third": false,
				"contour": [0, 1, 3, 2, 4, 3, 1, 2],
			}
	return {
		"scale": [293.66, 329.63, 369.99, 440.0, 493.88, 587.33, 659.25, 739.99],
		"progression": [146.83, 164.81, 174.61, 130.81, 146.83, 196.0, 164.81, 174.61],
		"note_step": 0.2,
		"pad_amp": 0.09,
		"melody_amp": 0.13,
		"bass_amp": 0.11,
		"percussion_amp": 0.045,
		"bell_layers": 1,
		"major_third": true,
		"contour": [0, 2, 4, 5, 4, 2, 3, 1],
	}


func _array_from(raw: Variant) -> Array:
	if raw is Array:
		var list: Array = raw
		return list
	return []


func _mix_percussion(mix: PackedFloat32Array, state: Dictionary, amplitude: float) -> void:
	var beat_step := 0.4
	if state.has("note_step"):
		beat_step = maxf(float(state.get("note_step", 0.2)) * 1.6, 0.26)
	var beat_count := int(TRACK_DURATION / beat_step)
	for beat_index in beat_count:
		var beat_start := float(beat_index) * beat_step
		if beat_index % 4 == 0:
			_mix_note(mix, beat_start, 58.0, 0.17, amplitude * 1.2, TIMBRE_BASS, 0.005, 0.12)
		_mix_noise_tick(mix, beat_start + beat_step * 0.5, 0.045, amplitude * 0.34, 14.0)


func _mix_note(
	mix: PackedFloat32Array,
	start_time: float,
	freq: float,
	duration: float,
	amplitude: float,
	timbre: int,
	attack: float,
	release: float
) -> void:
	var total_samples := mix.size()
	if total_samples <= 0:
		return
	var start_index := posmod(int(start_time * float(SAMPLE_RATE)), total_samples)
	var note_samples := maxi(int(duration * float(SAMPLE_RATE)), 1)
	var phase := 0.0
	var phase_step := TAU * freq / float(SAMPLE_RATE)
	for offset in note_samples:
		var t := float(offset) / float(SAMPLE_RATE)
		var ratio := float(offset) / float(note_samples)
		phase += phase_step
		var wave := 0.0
		match timbre:
			TIMBRE_PAD:
				wave = (sin(phase) + 0.2 * sin(phase * 2.0) + 0.07 * sin(phase * 3.0)) * 0.68
			TIMBRE_BELL:
				wave = (sin(phase) + 0.22 * sin(phase * 2.0) * exp(-3.0 * ratio)
					+ 0.08 * sin(phase * 3.0) * exp(-5.0 * ratio)) * 0.72
			TIMBRE_PLUCK:
				wave = (2.0 / PI * asin(sin(phase)) * 0.7 + sin(phase) * 0.3) * 0.62
			TIMBRE_BASS:
				wave = (sin(phase) * 0.82 + 0.14 * sin(phase * 2.0)) * 0.78
			_:
				wave = sin(phase)
		var env_attack := clampf(t / maxf(attack, 0.0001), 0.0, 1.0)
		var env_decay := exp(-1.8 * ratio) * 0.7 + exp(-0.5 * ratio) * 0.3
		var env_release := clampf((1.0 - ratio) * duration / maxf(release, 0.0001), 0.0, 1.0)
		var sample := wave * env_attack * env_decay * env_release * amplitude
		mix[(start_index + offset) % total_samples] += sample


func _mix_noise_tick(
	mix: PackedFloat32Array,
	start_time: float,
	duration: float,
	amplitude: float,
	brightness: float
) -> void:
	var total_samples := mix.size()
	if total_samples <= 0 or amplitude <= 0.0:
		return
	var start_index := posmod(int(start_time * float(SAMPLE_RATE)), total_samples)
	var note_samples := maxi(int(duration * float(SAMPLE_RATE)), 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(start_time * 1000.0), int(amplitude * 1000.0), "tick"])
	var previous := 0.0
	var smoothing := clampf(brightness / 20.0, 0.1, 0.9)
	for offset in note_samples:
		var ratio := float(offset) / float(note_samples)
		var white := rng.randf_range(-1.0, 1.0)
		previous += smoothing * (white - previous)
		var env := exp(-5.5 * ratio) * (1.0 - ratio)
		mix[(start_index + offset) % total_samples] += previous * env * amplitude


func _encode_loop(mix: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	var lowpassed := 0.0
	for index in mix.size():
		lowpassed += 0.55 * (mix[index] - lowpassed)
		var sample := tanh(lowpassed * 0.85)
		data.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = mix.size()
	return stream


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		set_window_inactive(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		set_window_inactive(false)


func set_window_inactive(inactive: bool) -> void:
	_window_inactive = inactive
	for player in _players:
		player.stream_paused = inactive
