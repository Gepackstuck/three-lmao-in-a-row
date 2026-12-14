class_name DeckMutationManager
extends RefCounted

const DEFAULT_PATHS: Array[String] = [
	"res://resources/mutations/red_gravity_bias.tres",
	"res://resources/mutations/blue_freeze_resistance.tres",
	"res://resources/mutations/green_synergy.tres",
	"res://resources/mutations/yellow_synergy.tres",
	"res://resources/mutations/purple_cascade_bonus.tres",
	"res://resources/mutations/orange_spawn_on_match.tres",
	"res://resources/mutations/orange_freeze_resistance.tres",
	"res://resources/mutations/purple_synergy.tres",
]

const DISCOVERY_THRESHOLD := 3

var all_mutations: Array[DeckMutationResource] = []
var discovered_mutations: Array[StringName] = []
var discovery_counts: Dictionary = {}
var active_mutations: Array[DeckMutationResource] = []


func _init() -> void:
	_load_mutations()


func configure(
	p_discovered: Array[StringName],
	p_counts: Dictionary
) -> void:
	discovered_mutations = p_discovered.duplicate()
	discovery_counts = p_counts.duplicate()


func recompute_active_mutations(deck: Array[CardResource]) -> void:
	var color_counts: Dictionary = {}
	for card in deck:
		if card == null:
			continue
		if card.color == CardResource.ANY_COLOR:
			continue
		color_counts[card.color] = int(color_counts.get(card.color, 0)) + 1
	active_mutations = []
	for mutation in all_mutations:
		if int(color_counts.get(mutation.trigger_color, 0)) >= mutation.trigger_count:
			active_mutations.append(mutation)


func recompute_from_ids(deck_ids: Array[StringName]) -> void:
	recompute_active_mutations(CardCatalog.cards_for_ids(deck_ids))


func get_active_effects() -> Dictionary:
	var gravity_bias := 0
	var cascade_bonus := 0
	var freeze_protected: Array[int] = []
	var color_bonus: Dictionary = {}
	var spawn_on_match: Dictionary = {}
	for mutation in active_mutations:
		match mutation.mutation_type:
			DeckMutationResource.MutationType.GRAVITY_BIAS:
				gravity_bias += mutation.effect_value
			DeckMutationResource.MutationType.COLOR_SYNERGY:
				color_bonus[mutation.trigger_color] = int(color_bonus.get(mutation.trigger_color, 0)) + mutation.effect_value
			DeckMutationResource.MutationType.FREEZE_RESISTANCE:
				if not freeze_protected.has(mutation.trigger_color):
					freeze_protected.append(mutation.trigger_color)
			DeckMutationResource.MutationType.CASCADE_BONUS:
				cascade_bonus += mutation.effect_value
			DeckMutationResource.MutationType.SPAWN_ON_MATCH:
				spawn_on_match[mutation.trigger_color] = int(spawn_on_match.get(mutation.trigger_color, 0)) + mutation.effect_value
	return {
		"gravity_bias": gravity_bias,
		"color_score_bonus": color_bonus,
		"freeze_protected_colors": freeze_protected,
		"cascade_charge_bonus": cascade_bonus,
		"spawn_on_match": spawn_on_match,
	}


func get_gravity_bias() -> int:
	var total := 0
	for mutation in active_mutations:
		if mutation.mutation_type == DeckMutationResource.MutationType.GRAVITY_BIAS:
			total += mutation.effect_value
	return total


func get_cascade_charge_bonus() -> int:
	var total := 0
	for mutation in active_mutations:
		if mutation.mutation_type == DeckMutationResource.MutationType.CASCADE_BONUS:
			total += mutation.effect_value
	return total


func get_color_score_bonus(piece_type: int) -> int:
	var bonus := 0
	for mutation in active_mutations:
		if mutation.mutation_type == DeckMutationResource.MutationType.COLOR_SYNERGY \
				and mutation.trigger_color == piece_type:
			bonus += mutation.effect_value
	return bonus


func get_spawn_on_match(piece_type: int) -> int:
	var count := 0
	for mutation in active_mutations:
		if mutation.mutation_type == DeckMutationResource.MutationType.SPAWN_ON_MATCH \
				and mutation.trigger_color == piece_type:
			count += mutation.effect_value
	return count


func is_freeze_protected(piece_type: int) -> bool:
	for mutation in active_mutations:
		if mutation.mutation_type == DeckMutationResource.MutationType.FREEZE_RESISTANCE \
				and mutation.trigger_color == piece_type:
			return true
	return false


func check_discovery(mutation: DeckMutationResource, board_events: Array) -> bool:
	if mutation == null:
		return false
	for event_value in board_events:
		if not event_value is Dictionary:
			continue
		var event: Dictionary = event_value
		if not event.has("type") or not event.has("color"):
			continue
		var event_type := String(event["type"])
		if int(event["color"]) != mutation.trigger_color:
			continue
		var expected := _event_name_for(mutation.mutation_type)
		if event_type != expected:
			continue
		var explicit := bool(event.get("explicit", false))
		return record_observation(mutation.id, explicit)
	return false


func record_observation(mutation_id: StringName, explicit: bool = false) -> bool:
	var mutation := get_mutation(mutation_id)
	if mutation == null:
		return false
	if discovered_mutations.has(mutation_id):
		return false
	var count := int(discovery_counts.get(mutation_id, 0)) + 1
	discovery_counts[mutation_id] = count
	if explicit or count >= DISCOVERY_THRESHOLD:
		discovered_mutations.append(mutation_id)
		return true
	return false


func is_discovered(mutation_id: StringName) -> bool:
	return discovered_mutations.has(mutation_id)


func is_active(mutation_id: StringName) -> bool:
	for mutation in active_mutations:
		if mutation.id == mutation_id:
			return true
	return false


func get_mutation(mutation_id: StringName) -> DeckMutationResource:
	for mutation in all_mutations:
		if mutation.id == mutation_id:
			return mutation
	return null


func get_journal_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for mutation in all_mutations:
		var discovered := discovered_mutations.has(mutation.id)
		entries.append({
			"id": String(mutation.id),
			"name": mutation.display_name if discovered else "???",
			"description": mutation.description if discovered else mutation.discovery_hint,
			"discovered": discovered,
			"active": is_active(mutation.id),
			"hint": mutation.discovery_hint,
			"color": mutation.trigger_color,
			"trigger_count": mutation.trigger_count,
			"observations": int(discovery_counts.get(mutation.id, 0)),
		})
	return entries


func _event_name_for(mutation_type: DeckMutationResource.MutationType) -> String:
	match mutation_type:
		DeckMutationResource.MutationType.GRAVITY_BIAS:
			return "gravity"
		DeckMutationResource.MutationType.COLOR_SYNERGY:
			return "score"
		DeckMutationResource.MutationType.FREEZE_RESISTANCE:
			return "freeze"
		DeckMutationResource.MutationType.CASCADE_BONUS:
			return "cascade"
		DeckMutationResource.MutationType.SPAWN_ON_MATCH:
			return "spawn"
	return ""


func _load_mutations() -> void:
	for path in DEFAULT_PATHS:
		var resource: Resource = load(path)
		if resource is DeckMutationResource:
			var mutation: DeckMutationResource = resource
			all_mutations.append(mutation)
		else:
			push_error("Failed to load mutation: %s" % path)
