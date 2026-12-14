class_name EventRNG
extends RefCounted

var _rng: RandomNumberGenerator
var _roll_count: int = 0


func _init(run_seed: int, floor_number: int) -> void:
	_rng = RandomNumberGenerator.new()
	_rng.seed = hash([run_seed, floor_number, "event"])


func randf() -> float:
	_roll_count += 1
	return _rng.randf()


func randi_range(from: int, to: int) -> int:
	_roll_count += 1
	return _rng.randi_range(from, to)


func pick_index(count: int) -> int:
	if count <= 0:
		return -1
	return self.randi_range(0, count - 1)


func get_rng() -> RandomNumberGenerator:
	return _rng


func get_roll_count() -> int:
	return _roll_count
