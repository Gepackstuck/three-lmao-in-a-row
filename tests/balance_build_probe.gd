extends "res://tests/balance_sim.gd"

# Controlled full-run probe: supplied cards stay fixed, with no shops, rewards
# or deals. This compares supplied builds, not acquisition or human win rate.
func _shop_phase(_manager, _reward_table: RewardTable, _state: RunState, _data: FloorData) -> void:
	pass


func _dilemma_phase(_state: RunState, _data: FloorData) -> void:
	pass


func _choose_reward_index(_reward_table: RewardTable, _state: RunState, _data: FloorData) -> int:
	return -1
