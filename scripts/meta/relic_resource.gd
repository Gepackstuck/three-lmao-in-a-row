class_name RelicResource
extends Resource

enum EffectType {
	MAX_GRAVITY_CHARGES,
	MAX_HP,
	GOLD_BONUS_PERCENT,
	CASCADE_CHARGE_BONUS,
	FREE_ROTATION,
	DOUBLE_CARD_COLOR,
	CHEAT_DEATH,
	RAINBOW_BRIDGE_DOUBLE,
}

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var rarity: int = 1
@export var effect_type: EffectType = EffectType.MAX_GRAVITY_CHARGES
@export var effect_value: int = 0
@export var icon: String = ""
