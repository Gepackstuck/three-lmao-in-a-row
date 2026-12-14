class_name SideEffectResource
extends Resource

enum SideEffectType {
	POSITIVE_CHARGE,
	POSITIVE_CARD,
	POSITIVE_SCORE,
	NEGATIVE_FREEZE,
	NEGATIVE_GRAVITY,
	NEGATIVE_BLOCK,
	NEUTRAL_SHUFFLE,
	NEUTRAL_SPAWN,
}

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var side_effect_type: SideEffectType = SideEffectType.POSITIVE_SCORE
@export var value: int = 0
@export var weight: float = 1.0
@export var min_floor: int = 1
@export var max_floor: int = 99
