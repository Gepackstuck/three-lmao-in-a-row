class_name RelicResource
extends Resource

enum EffectType {
	MAX_GRAVITY_CHARGES,
	GOLD_BONUS_PERCENT,
	CASCADE_CHARGE_BONUS,
	FREE_ROTATION,
	DOUBLE_CARD_COLOR,
	CHEAT_DEATH,
	RAINBOW_BRIDGE_DOUBLE,
	GLOBAL_MULT_BONUS,
	COLOR_MULT_BONUS,
	COLOR_CHIPS_BONUS,
	FLAT_CHIPS_BONUS,
	START_GOLD,
	SHOP_DISCOUNT,
	EXTRA_TURN,
	GOLD_CELL_BONUS,
	BOMB_SCORE_BONUS,
	RAINBOW_CELL_BONUS,
	GLASS_CELL_BONUS,
	SPECIAL_CELL_EXTRA,
}

enum Condition {
	ALWAYS,
	CASCADE,
	GROUP_FOUR,
}

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var rarity: int = 1
@export var effect_type: EffectType = EffectType.MAX_GRAVITY_CHARGES
@export var effect_value: int = 0
@export var color: int = -1
@export var icon: String = ""
@export var condition: Condition = Condition.ALWAYS
