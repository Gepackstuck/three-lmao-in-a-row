class_name ExplosionEffect
extends Resource

enum ExplosionType {
	COLOR_SWAP,
	GRAVITY_SPIN,
	LINE_CLEAR,
	SPAWN_PIECES,
	EXTEND_SHARDS,
	DRAIN_CHARGE,
	UPGRADE_CARD,
	SHUFFLE_BOARD,
}

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var explosion_type: ExplosionType = ExplosionType.COLOR_SWAP
@export var weight: float = 1.0
