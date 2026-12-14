class_name SfxDirector
extends Node

const SAMPLE_RATE := 44100
const PLAYER_VOLUME_DB := -7.0
const PLAYER_COUNT := 6
const TIMBRE_BELL := 0
const TIMBRE_PLUCK := 1
const TIMBRE_FLUTE := 2
const TIMBRE_PAD := 3

var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
var _sounds: Dictionary = {}
var _muted := false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for player_index in PLAYER_COUNT:
		var player := AudioStreamPlayer.new()
		player.volume_db = PLAYER_VOLUME_DB
		add_child(player)
		_players.append(player)
	_build_sounds()


func _exit_tree() -> void:
	for player in _players:
		player.stop()
		player.stream = null


func play(sound_name: StringName) -> void:
	if _muted or _players.is_empty() or not _sounds.has(sound_name):
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _sounds[sound_name]
	player.play()


func set_muted(value: bool) -> void:
	_muted = value
	if value:
		for player in _players:
			player.stop()


func is_muted() -> bool:
	return _muted


func _build_sounds() -> void:
	_sounds = {
		&"hover": _make_sound(
			0.12,
			[
				_note(0.0, 659.25, 0.06, 0.16, TIMBRE_PLUCK, 0.004),
				_note(0.025, 987.77, 0.08, 0.1, TIMBRE_BELL, 0.004),
			],
			[],
			0.62
		),
		&"pickup": _make_sound(
			0.2,
			[
				_note(0.0, 392.0, 0.11, 0.3, TIMBRE_PLUCK, 0.006),
				_note(0.045, 587.33, 0.13, 0.25, TIMBRE_PLUCK, 0.006),
				_note(0.08, 783.99, 0.11, 0.16, TIMBRE_BELL, 0.004),
			],
			[{"start": 0.0, "duration": 0.06, "amplitude": 0.035, "cutoff": 0.25, "seed": 17}],
			0.62
		),
		&"slot": _make_sound(
			0.13,
			[
				_note(0.0, 739.99, 0.06, 0.2, TIMBRE_PLUCK, 0.004),
				_note(0.03, 880.0, 0.08, 0.16, TIMBRE_PLUCK, 0.004),
			],
			[],
			0.64
		),
		&"drop": _make_sound(
			0.22,
			[
				_note(0.0, 130.81, 0.15, 0.34, TIMBRE_PAD, 0.004, 0.07),
				_note(0.0, 523.25, 0.09, 0.2, TIMBRE_PLUCK, 0.004),
				_note(0.035, 392.0, 0.11, 0.16, TIMBRE_PLUCK, 0.006),
			],
			[{"start": 0.0, "duration": 0.09, "amplitude": 0.09, "cutoff": 0.1, "seed": 19}],
			0.55
		),
		&"invalid": _make_sound(
			0.24,
			[
				_note(0.0, 233.08, 0.12, 0.28, TIMBRE_PLUCK, 0.006, 0.07, 0.78),
				_note(0.07, 185.0, 0.15, 0.24, TIMBRE_PLUCK, 0.008, 0.08, 0.8),
			],
			[{"start": 0.0, "duration": 0.1, "amplitude": 0.05, "cutoff": 0.08, "seed": 23}],
			0.52
		),
		&"swap": _make_sound(
			0.19,
			[
				_note(0.0, 587.33, 0.09, 0.36, TIMBRE_PLUCK),
				_note(0.05, 739.99, 0.11, 0.32, TIMBRE_PLUCK),
				_note(0.1, 880.0, 0.09, 0.18, TIMBRE_BELL, 0.004),
			],
			[{"start": 0.11, "duration": 0.06, "amplitude": 0.04, "cutoff": 0.3, "seed": 29}],
			0.62
		),
		&"clear": _make_sound(
			0.22,
			[
				_note(0.0, 880.0, 0.13, 0.24, TIMBRE_BELL),
				_note(0.045, 1318.51, 0.14, 0.18, TIMBRE_BELL),
			],
			[{"start": 0.0, "duration": 0.08, "amplitude": 0.05, "cutoff": 0.2, "seed": 5}],
			0.66
		),
		&"match": _make_sound(
			0.56,
			[
				_note(0.0, 146.83, 0.34, 0.2, TIMBRE_PAD, 0.006, 0.08),
				_note(0.0, 587.33, 0.2, 0.32, TIMBRE_BELL),
				_note(0.055, 739.99, 0.2, 0.28, TIMBRE_BELL),
				_note(0.11, 880.0, 0.24, 0.25, TIMBRE_BELL),
				_note(0.17, 1174.66, 0.3, 0.2, TIMBRE_BELL),
				_note(0.21, 1479.98, 0.28, 0.14, TIMBRE_FLUTE, 0.004),
			],
			[{"start": 0.2, "duration": 0.14, "amplitude": 0.04, "cutoff": 0.4, "seed": 31}],
			0.62
		),
		&"combo": _make_sound(
			0.76,
			[
				_note(0.0, 146.83, 0.62, 0.22, TIMBRE_PAD, 0.008, 0.09),
				_note(0.0, 293.66, 0.54, 0.17, TIMBRE_PAD, 0.03),
				_note(0.0, 587.33, 0.2, 0.26, TIMBRE_BELL),
				_note(0.05, 739.99, 0.2, 0.24, TIMBRE_BELL),
				_note(0.1, 880.0, 0.22, 0.22, TIMBRE_BELL),
				_note(0.15, 1174.66, 0.24, 0.2, TIMBRE_BELL),
				_note(0.2, 1479.98, 0.28, 0.17, TIMBRE_BELL),
				_note(0.25, 1760.0, 0.3, 0.13, TIMBRE_BELL, 0.004),
				_note(0.2, 880.0, 0.4, 0.15, TIMBRE_FLUTE, 0.03),
			],
			[{"start": 0.15, "duration": 0.3, "amplitude": 0.045, "cutoff": 0.35, "seed": 9}],
			0.6
		),
		&"lever": _make_sound(
			0.48,
			[
				_note(0.0, 293.66, 0.32, 0.22, TIMBRE_PAD, 0.03),
				_note(0.03, 440.0, 0.3, 0.18, TIMBRE_PAD, 0.03),
				_note(0.07, 587.33, 0.2, 0.25, TIMBRE_PLUCK),
				_note(0.12, 739.99, 0.22, 0.22, TIMBRE_PLUCK),
				_note(0.17, 880.0, 0.28, 0.18, TIMBRE_BELL),
			],
			[{"start": 0.0, "duration": 0.3, "amplitude": 0.15, "cutoff": 0.07, "seed": 7}],
			0.5
		),
		&"explosion": _make_sound(
			0.38,
			[
				_note(0.0, 98.0, 0.34, 0.46, TIMBRE_PAD, 0.006, 0.08, 0.55),
				_note(0.015, 293.66, 0.26, 0.12, TIMBRE_BELL),
			],
			[{"start": 0.0, "duration": 0.34, "amplitude": 0.28, "cutoff": 0.055, "seed": 3}],
			0.32
		),
		&"reward": _make_sound(
			0.72,
			[
				_note(0.0, 293.66, 0.58, 0.15, TIMBRE_PAD, 0.03),
				_note(0.0, 369.99, 0.58, 0.11, TIMBRE_PAD, 0.03),
				_note(0.0, 440.0, 0.58, 0.1, TIMBRE_PAD, 0.03),
				_note(0.0, 587.33, 0.24, 0.26, TIMBRE_BELL),
				_note(0.07, 739.99, 0.26, 0.24, TIMBRE_BELL),
				_note(0.14, 880.0, 0.28, 0.22, TIMBRE_BELL),
				_note(0.21, 1174.66, 0.38, 0.2, TIMBRE_BELL),
			],
			[{"start": 0.14, "duration": 0.42, "amplitude": 0.035, "cutoff": 0.4, "seed": 13}],
			0.6
		),
		&"damage": _make_sound(
			0.38,
			[
				_note(0.0, 196.0, 0.24, 0.32, TIMBRE_PLUCK, 0.006, 0.07, 0.74),
				_note(0.075, 155.56, 0.27, 0.26, TIMBRE_PLUCK, 0.008, 0.08, 0.78),
			],
			[{"start": 0.0, "duration": 0.18, "amplitude": 0.12, "cutoff": 0.05, "seed": 11}],
			0.42
		),
		&"undo": _make_sound(
			0.21,
			[
				_note(0.0, 739.99, 0.1, 0.28, TIMBRE_PLUCK),
				_note(0.06, 587.33, 0.13, 0.26, TIMBRE_PLUCK),
			],
			[],
			0.62
		),
	}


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


func _make_sound(
	duration: float,
	notes: Array[Dictionary],
	noise_events: Array[Dictionary],
	smooth: float
) -> AudioStreamWAV:
	var sample_count := maxi(int(SAMPLE_RATE * duration), 1)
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
	return sin(phase) * 0.72


func _mix_noise(mix: PackedFloat32Array, noise_event: Dictionary) -> void:
	var start_time: float = noise_event.get("start", 0.0)
	var duration: float = noise_event.get("duration", 0.2)
	var amplitude: float = noise_event.get("amplitude", 0.1)
	var cutoff: float = noise_event.get("cutoff", 0.1)
	var seed_value: int = noise_event.get("seed", 1)
	var start_index := maxi(int(start_time * float(SAMPLE_RATE)), 0)
	var noise_samples := maxi(int(duration * float(SAMPLE_RATE)), 1)
	var end_index := mini(start_index + noise_samples, mix.size())
	var count := maxi(end_index - start_index, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var filtered := 0.0
	for index in range(start_index, end_index):
		var ratio := float(index - start_index) / float(count)
		var env_attack := clampf(ratio / 0.12, 0.0, 1.0)
		var envelope := env_attack * pow(1.0 - ratio, 1.8)
		filtered += cutoff * (rng.randf_range(-1.0, 1.0) - filtered)
		mix[index] += filtered * envelope * amplitude


func _encode_mix(mix: PackedFloat32Array, smooth: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(mix.size() * 2)
	var lowpassed := 0.0
	for index in mix.size():
		lowpassed += smooth * (mix[index] - lowpassed)
		var sample := tanh(lowpassed) * 0.86
		data.encode_s16(index * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream
