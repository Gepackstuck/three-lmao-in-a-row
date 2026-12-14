extends TestCase


func test_event_rng_is_deterministic_for_same_seed_and_floor() -> void:
	var first := EventRNG.new(12345, 3)
	var second := EventRNG.new(12345, 3)
	for index in 20:
		assert_equal(first.randi_range(0, 1000), second.randi_range(0, 1000))
		assert_equal(first.randf(), second.randf())
	assert_equal(first.get_roll_count(), second.get_roll_count())
	assert_equal(first.get_roll_count(), 40)


func test_event_rng_differs_by_seed_or_floor() -> void:
	var base := EventRNG.new(100, 1)
	var other_seed := EventRNG.new(101, 1)
	var other_floor := EventRNG.new(100, 2)
	var base_values: Array[int] = []
	var seed_values: Array[int] = []
	var floor_values: Array[int] = []
	for index in 10:
		base_values.append(base.randi_range(0, 1000000))
		seed_values.append(other_seed.randi_range(0, 1000000))
		floor_values.append(other_floor.randi_range(0, 1000000))
	assert_true(base_values != seed_values)
	assert_true(base_values != floor_values)


func test_pick_index_bounds_and_counter() -> void:
	var rng := EventRNG.new(7, 1)
	assert_equal(rng.pick_index(0), -1)
	assert_equal(rng.get_roll_count(), 0)
	assert_equal(rng.pick_index(1), 0)
	assert_equal(rng.get_roll_count(), 1)
	for index in 30:
		var picked := rng.pick_index(5)
		assert_true(picked >= 0 and picked < 5)
	assert_equal(rng.get_roll_count(), 31)
	assert_true(rng.get_rng() is RandomNumberGenerator)
