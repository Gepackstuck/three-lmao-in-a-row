extends TestCase

const BASE_SOUND_NAMES: Array[StringName] = [
	&"hover",
	&"piece_hover",
	&"ui_click",
	&"pickup",
	&"slot",
	&"drop",
	&"invalid",
	&"swap",
	&"clear",
	&"freeze",
	&"score_chip",
	&"score_mult",
	&"score_total",
	&"jackpot",
	&"match",
	&"combo",
	&"combo_2",
	&"combo_3",
	&"combo_4",
	&"rainbow_combo",
	&"cash",
	&"card_pick",
	&"goal",
	&"lever",
	&"explosion",
	&"reward",
	&"floor_clear",
	&"floor_start",
	&"boss_intro",
	&"defeat",
	&"damage",
	&"undo",
	&"shuffle",
	&"reroll",
	&"victory",
]

const REQUIRED_VARIANT_COUNTS := {
	&"hover": 6,
	&"ui_click": 3,
	&"pickup": 3,
	&"slot": 3,
	&"drop": 3,
	&"invalid": 3,
	&"swap": 3,
	&"clear": 3,
	&"freeze": 2,
	&"score_chip": 4,
	&"score_mult": 4,
	&"score_total": 3,
	&"match": 4,
	&"combo_2": 3,
	&"combo_3": 3,
	&"combo_4": 3,
	&"rainbow_combo": 2,
	&"lever": 3,
	&"explosion": 2,
	&"reward": 3,
	&"floor_clear": 2,
	&"floor_start": 2,
	&"damage": 2,
	&"undo": 2,
	&"shuffle": 2,
	&"reroll": 2,
}


func test_build_sounds_creates_soft_clean_streams() -> void:
	var director := SfxDirector.new()
	director._build_sounds()
	for base_name in BASE_SOUND_NAMES:
		assert_true(director._variants.has(base_name), "missing sound pool: %s" % base_name)
		var pool_value: Variant = director._variants[base_name]
		assert_true(pool_value is Array)
		var pool: Array = pool_value
		assert_true(pool.size() >= 1, "empty sound pool: %s" % base_name)
		if REQUIRED_VARIANT_COUNTS.has(base_name):
			assert_true(
				pool.size() >= int(REQUIRED_VARIANT_COUNTS[base_name]),
				"not enough variants for %s" % base_name
			)
	for sound_name in director._sounds.keys():
		var stream: AudioStreamWAV = director._sounds[sound_name]
		assert_equal(stream.format, AudioStreamWAV.FORMAT_16_BITS)
		assert_equal(stream.mix_rate, SfxDirector.SAMPLE_RATE)
		var data := stream.data
		var sample_count := data.size() / 2
		assert_true(sample_count > 4000, "sound too short: %s" % sound_name)
		var peak := 0.0
		var sum_squares := 0.0
		for sample_index in sample_count:
			var value := float(data.decode_s16(sample_index * 2)) / 32768.0
			peak = maxf(peak, absf(value))
			sum_squares += value * value
		var rms := sqrt(sum_squares / float(sample_count))
		assert_true(peak > 0.05 and peak < 0.95, "bad peak in %s: %f" % [sound_name, peak])
		assert_true(rms > 0.01 and rms < 0.35, "bad rms in %s: %f" % [sound_name, rms])
		var tail_peak := 0.0
		for tail_index in range(sample_count - 64, sample_count):
			tail_peak = maxf(tail_peak, absf(float(data.decode_s16(tail_index * 2)) / 32768.0))
		assert_true(tail_peak < 0.04, "tail click in %s: %f" % [sound_name, tail_peak])
	director.free()


func test_variant_selection_avoids_immediate_repeats() -> void:
	var director := SfxDirector.new()
	director._build_sounds()
	var previous := director._pick_variant(&"swap")
	var changed := false
	for attempt in 12:
		var current := director._pick_variant(&"swap")
		if current != previous:
			changed = true
		previous = current
	assert_true(changed)
	previous = director._pick_variant(&"score_chip")
	for attempt in 12:
		var current := director._pick_variant(&"score_chip")
		assert_true(current != previous, "score ticks should alternate variants")
		previous = current
	director.free()


func test_play_helpers_are_safe_without_audio_players() -> void:
	var director := SfxDirector.new()
	director._build_sounds()
	director.play(&"swap")
	director.play_hover()
	director.play_piece_hover()
	director.play_ui_click()
	director.play_score_tick(false, 0)
	director.play_score_tick(true, 3)
	director.play_score_total(2, 120)
	director.play_score_total(5, 900)
	director.play_match(1, 1, GridManager.PieceType.RED, 1)
	director.play_match(4, 3, GridManager.PieceType.PURPLE, 3)
	director.play_floor_start(false)
	director.play_floor_start(true)
	director.play_floor_clear()
	director.play_card_pick()
	director.play_cash()
	director.play_run_end(false)
	director.play_run_end(true)
	director.play_shuffle()
	director.play_reroll()
	director.play_goal()
	director.set_volumes(80, 70)
	director.set_muted(true)
	assert_true(director.is_muted())
	director.free()
