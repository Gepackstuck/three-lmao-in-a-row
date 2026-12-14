class_name RuleShardResource
extends Resource

enum ShardType {
	GRAVITY_OVERRIDE,
	COLOR_TRANSFORM,
	FREEZE_ROW,
	BONUS_CHARGE,
	SCORE_MULTIPLIER,
	SPAWN_PIECE,
	CLEAR_COLOR,
}

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var shard_type: ShardType = ShardType.GRAVITY_OVERRIDE
@export var effect_value: int = 0
@export var secondary_value: int = -1
@export var duration_turns: int = 1
@export var explosion_effect: ExplosionEffect
@export var rarity: int = 1
