extends TestCase

const SOUND_NAMES: Array[StringName] = [
	&"hover",
	&"pickup",
	&"slot",
	&"drop",
	&"invalid",
	&"swap",
	&"clear",
	&"match",
	&"combo",
	&"lever",
	&"explosion",
	&"reward",
	&"damage",
	&"undo",
]


func test_build_sounds_creates_soft_clean_streams() -> void:
	var director := SfxDirector.new()
	director._build_sounds()
	assert_equal(director._sounds.size(), SOUND_NAMES.size())
	for sound_name in SOUND_NAMES:
		assert_true(director._sounds.has(sound_name))
		var stream: AudioStreamWAV = director._sounds[sound_name]
		assert_equal(stream.format, AudioStreamWAV.FORMAT_16_BITS)
		assert_equal(stream.mix_rate, SfxDirector.SAMPLE_RATE)
		var data := stream.data
		var sample_count := data.size() / 2
		assert_true(sample_count > 4000)
		var peak := 0.0
		var sum_squares := 0.0
		for sample_index in sample_count:
			var value := float(data.decode_s16(sample_index * 2)) / 32768.0
			peak = maxf(peak, absf(value))
			sum_squares += value * value
		var rms := sqrt(sum_squares / float(sample_count))
		assert_true(peak > 0.05 and peak < 0.95)
		assert_true(rms > 0.01 and rms < 0.35)
		var tail_peak := 0.0
		for tail_index in range(sample_count - 64, sample_count):
			tail_peak = maxf(tail_peak, absf(float(data.decode_s16(tail_index * 2)) / 32768.0))
		assert_true(tail_peak < 0.04)
	director.free()
