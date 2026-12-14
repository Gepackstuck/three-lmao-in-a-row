class_name SfxDirector
extends Node

const SAMPLE_RATE := 22050

var _player: AudioStreamPlayer
var _sounds: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_player = AudioStreamPlayer.new()
	_player.volume_db = -10.0
	add_child(_player)
	_build_sounds()


func _exit_tree() -> void:
	if _player != null:
		_player.stop()
		_player.stream = null


func play(sound_name: StringName) -> void:
	if _player == null or not _sounds.has(sound_name):
		return
	_player.stream = _sounds[sound_name]
	_player.play()


func _build_sounds() -> void:
	_sounds = {
		&"swap": _make_tone(320.0, 620.0, 0.08, false, 0.28),
		&"clear": _make_tone(720.0, 240.0, 0.12, true, 0.24),
		&"match": _make_tone(420.0, 880.0, 0.16, false, 0.3),
		&"combo": _make_tone(880.0, 1450.0, 0.26, true, 0.26),
		&"lever": _make_tone(180.0, 720.0, 0.24, true, 0.28),
		&"explosion": _make_tone(140.0, 38.0, 0.3, true, 0.3),
		&"reward": _make_tone(520.0, 1250.0, 0.24, false, 0.3),
		&"damage": _make_tone(220.0, 70.0, 0.2, true, 0.3),
		&"undo": _make_tone(500.0, 260.0, 0.12, false, 0.24),
	}


func _make_tone(
	freq_start: float,
	freq_end: float,
	duration: float,
	square: bool,
	volume: float
) -> AudioStreamWAV:
	var sample_count := maxi(int(SAMPLE_RATE * duration), 1)
	var data := PackedByteArray()
	data.resize(sample_count * 2)
	var phase := 0.0
	for index in sample_count:
		var time_ratio := float(index) / float(sample_count)
		var freq := lerpf(freq_start, freq_end, time_ratio)
		phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
		var wave := 1.0 if phase < 0.5 else -1.0
		if not square:
			wave = sin(phase * TAU)
		var envelope := (1.0 - time_ratio) * (1.0 - time_ratio)
		var sample := int(clampf(wave * envelope * volume, -1.0, 1.0) * 32767.0)
		data.encode_s16(index * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = data
	return stream
