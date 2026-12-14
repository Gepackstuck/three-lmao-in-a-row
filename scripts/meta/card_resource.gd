class_name CardResource
extends Resource

const ANY_COLOR := -2

enum TierValue { BASE, ENHANCED, RARE }

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var color: int = 0
@export var tier: int = 0
@export var effect_type: StringName = &""
@export var effect_value: int = 0
@export var chips_bonus: int = 0
@export var mult_bonus: int = 0
@export var icon: String = ""
@export var upgrade_id: StringName = &""
