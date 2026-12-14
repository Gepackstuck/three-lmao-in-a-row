class_name FloorModifier
extends Resource

enum EffectType {
	FREE_ROTATION,
	IMMOVABLE_COLOR,
	CASCADE_CHARGE_BONUS,
	BOARD_SIZE,
	COLOR_COLLECTION_GOAL,
	START_GRAVITY_DIRECTION,
	TURN_DAMAGE,
	BANE_COLOR,
	BLOCK_LEVER,
	MIN_GROUP_FOUR,
	TURN_MODIFIER,
	START_FROZEN,
}

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var effect_type: EffectType = EffectType.FREE_ROTATION
@export var effect_value: int = 0
@export var color: int = -1
@export var weight: float = 1.0
@export var min_floor: int = 1
