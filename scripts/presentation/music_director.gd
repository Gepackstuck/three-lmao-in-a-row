class_name MusicDirector
extends Node

const SAMPLE_RATE := 22050
const BASE_VOLUME_DB := -11.0
const FADE_TIME := 0.8
const TIMBRE_PAD := 0
const TIMBRE_BELL := 1
const TIMBRE_PLUCK := 2

var _players: Array[AudioStreamPlayer] = []
var _active_player := 0
var _streams: Dictionary = {}
var _current_state := ""
var _master_scale := 1.0
var _music_scale := 0.65
var _muted := false
var _fade_tween: Tween
var _track_variant: StringName = &"default"


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for player_index in 2:
		var player := AudioStreamPlayer.new()
		player.volume_db = -80.0
		add_child(player)
		_players.append(player)


func set_volumes(master_percent: int, music_percent: int) -> void:
	_master_scale = clampf(float(master_percent) / 100.0, 0.0, 1.0)
	_music_scale = clampf(float(music_percent) / 100.0, 0.0, 1.0)
	if _players.is_empty() or _current_state.is_empty():
		return
	var target_db := _target_volume_db()
	if _muted or target_db <= -79.0:
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		for player in _players:
			player.volume_db = -80.0
			player.stop()
		return
	var player := _players[_active_player]
	if player.playing:
		player.volume_db = target_db


func set_muted(value: bool) -> void:
	_muted = value
	if _players.is_empty() or _current_state.is_empty():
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
		_streams[state_name] = _build_track(state_name)
	var stream: AudioStreamWAV = _streams[state_name]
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
	new_player.play()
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
	var duration := 6.4
	var root_freq := 146.83
	var scale_freqs: Array[float] = [293.66, 369.99, 440.0, 587.33, 739.99, 880.0]
	var chord_freqs: Array[float] = [146.83, 185.0, 220.0, 174.61]
	var note_step := 0.2
	var pad_amp := 0.11
	var melody_amp := 0.13
	var bass_amp := 0.12
	var bell_layers := 1
	match state_name:
		"menu":
			root_freq = 146.83
			scale_freqs = [293.66, 369.99, 440.0, 587.33, 739.99, 880.0]
			chord_freqs = [146.83, 185.0, 220.0, 246.94]
			note_step = 0.4
			pad_amp = 0.13
			melody_amp = 0.1
			bass_amp = 0.09
		"floor":
			root_freq = 146.83
			scale_freqs = [293.66, 329.63, 369.99, 440.0, 493.88, 587.33, 659.25, 739.99]
			chord_freqs = [146.83, 164.81, 174.61, 130.81]
			note_step = 0.2
			pad_amp = 0.09
			melody_amp = 0.13
			bass_amp = 0.11
		"boss":
			root_freq = 110.0
			scale_freqs = [220.0, 261.63, 293.66, 329.63, 392.0, 440.0, 523.25]
			chord_freqs = [110.0, 116.54, 98.0, 103.83]
			note_step = 0.15
			pad_amp = 0.11
			melody_amp = 0.14
			bass_amp = 0.14
			bell_layers = 2
		"tension":
			root_freq = 196.0
			scale_freqs = [392.0, 415.3, 466.16, 523.25, 622.25]
			chord_freqs = [196.0, 207.65, 185.0, 196.0]
			note_step = 0.16
			pad_amp = 0.1
			melody_amp = 0.12
			bass_amp = 0.12
			bell_layers = 2
	if _track_variant == &"arcade":
		note_step *= 0.72
		melody_amp *= 1.2
	elif _track_variant == &"lofi":
		note_step *= 1.35
		pad_amp *= 1.25
		bass_amp *= 1.2
		melody_amp *= 0.85
	var sample_count := int(duration * float(SAMPLE_RATE))
	var mix := PackedFloat32Array()
	mix.resize(sample_count)
	mix.fill(0.0)
	var chord_length := duration / 4.0
	for chord_index in 4:
		var chord_start := float(chord_index) * chord_length
		var chord_root := chord_freqs[chord_index % chord_freqs.size()]
		_mix_note(mix, chord_start, chord_root, chord_length * 1.05, pad_amp, TIMBRE_PAD, 0.25, 0.4)
		_mix_note(mix, chord_start, chord_root * 1.5, chord_length * 1.05, pad_amp * 0.65, TIMBRE_PAD, 0.3, 0.45)
		_mix_note(mix, chord_start, chord_root * 2.0, chord_length * 1.05, pad_amp * 0.45, TIMBRE_PAD, 0.35, 0.5)
		_mix_note(mix, chord_start, chord_root * 0.5, chord_length * 0.95, bass_amp, TIMBRE_PAD, 0.08, 0.25)
		var arp_count := int(chord_length / note_step)
		for arp_index in arp_count:
			var freq_index := (chord_index * 2 + arp_index * 3) % scale_freqs.size()
			var started_at := chord_start + float(arp_index) * note_step
			var freq := scale_freqs[freq_index]
			for layer in bell_layers:
				var layer_freq := freq if layer == 0 else freq * 1.5
				_mix_note(
					mix,
					started_at + float(layer) * note_step * 0.5,
					layer_freq,
					note_step * 1.6,
					melody_amp / float(bell_layers),
					TIMBRE_BELL if layer == 0 else TIMBRE_PLUCK,
					0.01,
					0.18
				)
	return _encode_loop(mix)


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
	var start_index := maxi(int(start_time * float(SAMPLE_RATE)), 0)
	var note_samples := maxi(int(duration * float(SAMPLE_RATE)), 1)
	var end_index := mini(start_index + note_samples, mix.size())
	var phase := 0.0
	for index in range(start_index, end_index):
		var t := float(index - start_index) / float(SAMPLE_RATE)
		var ratio := t / maxf(duration, 0.0001)
		phase += TAU * freq / float(SAMPLE_RATE)
		var wave := 0.0
		match timbre:
			TIMBRE_PAD:
				wave = (sin(phase) + 0.2 * sin(phase * 2.0) + 0.07 * sin(phase * 3.0)) * 0.68
			TIMBRE_BELL:
				wave = (sin(phase) + 0.22 * sin(phase * 2.0) * exp(-3.0 * ratio)) * 0.72
			TIMBRE_PLUCK:
				wave = (2.0 / PI * asin(sin(phase)) * 0.7 + sin(phase) * 0.3) * 0.62
		var env_attack := clampf(t / maxf(attack, 0.0001), 0.0, 1.0)
		var env_decay := exp(-1.8 * ratio) * 0.7 + exp(-0.5 * ratio) * 0.3
		var env_release := clampf((1.0 - ratio) * duration / maxf(release, 0.0001), 0.0, 1.0)
		mix[index] += wave * env_attack * env_decay * env_release * amplitude


func _encode_loop(mix: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	var lowpassed := 0.0
	for index in mix.size():
		lowpassed += 0.55 * (mix[index] - lowpassed)
		var fade := 1.0
		var remaining := mix.size() - index
		var edge := mini(index, remaining)
		if edge < int(0.12 * float(SAMPLE_RATE)):
			fade = float(edge) / (0.12 * float(SAMPLE_RATE))
		var sample := tanh(lowpassed * 0.85) * fade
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
