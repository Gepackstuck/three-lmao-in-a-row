class_name DeckMutationResource
extends Resource

enum MutationType {
	GRAVITY_BIAS,
	COLOR_SYNERGY,
	FREEZE_RESISTANCE,
	CASCADE_BONUS,
	SPAWN_ON_MATCH,
}

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
@export var mutation_type: MutationType = MutationType.GRAVITY_BIAS
@export var trigger_color: int = 0
@export var trigger_count: int = 2
@export var effect_value: int = 1
@export var discovery_hint: String = ""
