class_name ExplosionResult
extends RefCounted

var shard_id: StringName
var explosion_id: StringName
var explosion_name: String = ""
var description: String = ""
var explosion_type: ExplosionEffect.ExplosionType = ExplosionEffect.ExplosionType.COLOR_SWAP
var applied: bool = false
var affected_cells: Array[Vector2i] = []
var gravity_changed: bool = false
var charges_changed: int = 0
var cards_changed: int = 0
var turns_added: int = 0
var board_shuffled: bool = false
var soft_lock_prevented: bool = false
