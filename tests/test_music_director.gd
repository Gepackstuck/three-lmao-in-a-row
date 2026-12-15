extends TestCase

func test_focus_pauses_both_crossfade_players_without_changing_user_volume() -> void:
	var music := MusicDirector.new()
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.stream = AudioStreamWAV.new()
		player.volume_db = -17.0 - i
		music.add_child(player)
		music._players.append(player)
	music.set_window_inactive(true)
	assert_true(music._window_inactive)
	music.set_window_inactive(false)
	assert_false(music._window_inactive)
	for i in music._players.size():
		assert_false(music._players[i].stream_paused)
		assert_equal(music._players[i].volume_db, -17.0 - i)
	music.free()
