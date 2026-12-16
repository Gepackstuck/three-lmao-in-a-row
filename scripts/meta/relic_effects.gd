class_name RelicEffects
extends RefCounted

const RELIC_PATHS: Array[String] = [
	"res://resources/relics/charge_core.tres",
	"res://resources/relics/gold_magnet.tres",
	"res://resources/relics/stone_heart.tres",
	"res://resources/relics/echo_cascade.tres",
	"res://resources/relics/free_lever.tres",
	"res://resources/relics/red_lens.tres",
	"res://resources/relics/second_wind.tres",
	"res://resources/relics/rainbow_prism.tres",
	"res://resources/relics/red_pulse.tres",
	"res://resources/relics/yellow_glow.tres",
	"res://resources/relics/iron_ingot.tres",
	"res://resources/relics/lucky_coin.tres",
	"res://resources/relics/haggler.tres",
	"res://resources/relics/overtime.tres",
	"res://resources/relics/blue_heart.tres",
	"res://resources/relics/green_garden.tres",
	"res://resources/relics/purple_lens.tres",
	"res://resources/relics/orange_spark.tres",
	"res://resources/relics/gilded_pocket.tres",
	"res://resources/relics/blast_core.tres",
	"res://resources/relics/prism_cell.tres",
	"res://resources/relics/glass_cutter.tres",
	"res://resources/relics/cell_alchemist.tres",
	"res://resources/relics/gold_rush.tres",
]

const FREE_ROTATIONS_PER_FLOOR := 2

static var _relics: Dictionary = {}
static var _loaded := false


static func load_catalog() -> void:
	if _loaded:
		return
	_loaded = true
	for path in RELIC_PATHS:
		var resource: Resource = load(path)
		if resource is RelicResource:
			var relic: RelicResource = resource
			_relics[relic.id] = relic
		else:
			push_error("Failed to load relic: %s" % path)


static func get_relic(relic_id: StringName) -> RelicResource:
	load_catalog()
	if _relics.has(relic_id):
		return _relics[relic_id]
	return null


static func all_relics() -> Array[RelicResource]:
	load_catalog()
	var result: Array[RelicResource] = []
	for relic_id in _relics.keys():
		result.append(_relics[relic_id])
	return result


static func apply_acquire(relic_id: StringName, run_state: RunState) -> bool:
	if run_state == null:
		return false
	var relic := get_relic(relic_id)
	if relic == null:
		return false
	return _apply_effect(relic, run_state, true)


static func total_effect(relic_ids: Array[StringName], effect_type: RelicResource.EffectType) -> int:
	var total := 0
	for relic_id in relic_ids:
		var relic := get_relic(relic_id)
		if relic != null and relic.effect_type == effect_type:
			total += relic.effect_value
	return total


static func has_free_rotation(run_state: RunState) -> bool:
	if run_state == null:
		return false
	return total_effect(run_state.relic_ids, RelicResource.EffectType.FREE_ROTATION) > 0


static func free_rotations_per_floor(run_state: RunState) -> int:
	if not has_free_rotation(run_state):
		return 0
	return FREE_ROTATIONS_PER_FLOOR


static func gold_multiplier(run_state: RunState) -> float:
	if run_state == null:
		return 1.0
	var percent := total_effect(run_state.relic_ids, RelicResource.EffectType.GOLD_BONUS_PERCENT)
	return 1.0 + float(maxi(percent, 0)) / 100.0


static func boosted_gold(run_state: RunState, base_gold: int) -> int:
	if base_gold <= 0:
		return 0
	return floori(float(base_gold) * gold_multiplier(run_state))


static func target_color(relic: RelicResource) -> int:
	if relic == null:
		return -1
	if relic.color >= 0:
		return relic.color
	if relic.effect_type == RelicResource.EffectType.DOUBLE_CARD_COLOR:
		return relic.effect_value
	return -1


static func is_color_doubled(run_state: RunState, color: int) -> bool:
	if run_state == null:
		return false
	for relic_id in run_state.relic_ids:
		var relic := get_relic(relic_id)
		if relic == null or relic.effect_type != RelicResource.EffectType.DOUBLE_CARD_COLOR:
			continue
		var doubled_color := relic.color if relic.color >= 0 else relic.effect_value
		if doubled_color == color:
			return true
	return false


static func is_rainbow_bridge_doubled(run_state: RunState) -> bool:
	if run_state == null:
		return false
	return total_effect(run_state.relic_ids, RelicResource.EffectType.RAINBOW_BRIDGE_DOUBLE) > 0


static func cascade_charge_bonus(run_state: RunState) -> int:
	if run_state == null:
		return 0
	return maxi(
		total_effect(run_state.relic_ids, RelicResource.EffectType.CASCADE_CHARGE_BONUS),
		0
	)


static func global_mult_bonus(run_state: RunState, cascade_step: int = 1) -> int:
	if run_state == null:
		return 0
	var total := 0
	for relic_id in run_state.relic_ids:
		var relic := get_relic(relic_id)
		if relic == null or relic.effect_type != RelicResource.EffectType.GLOBAL_MULT_BONUS:
			continue
		if not condition_met(relic, cascade_step, 3):
			continue
		total += relic.effect_value
	return maxi(total, 0)


static func condition_met(relic: RelicResource, cascade_step: int, group_size: int) -> bool:
	if relic == null:
		return false
	match relic.condition:
		RelicResource.Condition.CASCADE:
			return cascade_step >= 2
		RelicResource.Condition.GROUP_FOUR:
			return group_size >= 4
	return true


static func color_effect_total(
	run_state: RunState,
	effect_type: RelicResource.EffectType,
	color: int,
	cascade_step: int = 1,
	group_size: int = 3
) -> int:
	if run_state == null:
		return 0
	var total := 0
	for relic_id in run_state.relic_ids:
		var relic := get_relic(relic_id)
		if relic == null or relic.effect_type != effect_type or relic.color != color:
			continue
		if not condition_met(relic, cascade_step, group_size):
			continue
		total += relic.effect_value
	return maxi(total, 0)


static func color_mult_bonus(run_state: RunState, color: int, group_size: int = 3) -> int:
	return color_effect_total(
		run_state,
		RelicResource.EffectType.COLOR_MULT_BONUS,
		color,
		1,
		group_size
	)


static func color_chips_bonus(run_state: RunState, color: int, group_size: int = 3) -> int:
	return color_effect_total(
		run_state,
		RelicResource.EffectType.COLOR_CHIPS_BONUS,
		color,
		1,
		group_size
	)


static func flat_chips_bonus(run_state: RunState, cascade_step: int = 1) -> int:
	if run_state == null:
		return 0
	var total := 0
	for relic_id in run_state.relic_ids:
		var relic := get_relic(relic_id)
		if relic == null or relic.effect_type != RelicResource.EffectType.FLAT_CHIPS_BONUS:
			continue
		if not condition_met(relic, cascade_step, 3):
			continue
		total += relic.effect_value
	return maxi(total, 0)


static func shop_discount_multiplier(run_state: RunState) -> float:
	if run_state == null:
		return 1.0
	var percent := total_effect(run_state.relic_ids, RelicResource.EffectType.SHOP_DISCOUNT)
	percent += maxi(run_state.shop_discount_percent, 0)
	return clampf(1.0 - float(maxi(percent, 0)) / 100.0, 0.5, 1.0)


static func extra_turns_per_floor(run_state: RunState) -> int:
	if run_state == null:
		return 0
	var bonus := maxi(total_effect(run_state.relic_ids, RelicResource.EffectType.EXTRA_TURN), 0)
	if bonus <= 0:
		return 0
	if run_state.floor_number % 2 == 0:
		return 0
	return bonus


static func gold_cell_bonus(run_state: RunState) -> int:
	if run_state == null:
		return 0
	return maxi(total_effect(run_state.relic_ids, RelicResource.EffectType.GOLD_CELL_BONUS), 0)


static func bomb_score_bonus(run_state: RunState) -> int:
	if run_state == null:
		return 0
	return maxi(total_effect(run_state.relic_ids, RelicResource.EffectType.BOMB_SCORE_BONUS), 0)


static func rainbow_cell_bonus(run_state: RunState) -> int:
	if run_state == null:
		return 0
	return maxi(total_effect(run_state.relic_ids, RelicResource.EffectType.RAINBOW_CELL_BONUS), 0)


static func glass_cell_bonus(run_state: RunState) -> int:
	if run_state == null:
		return 0
	return maxi(total_effect(run_state.relic_ids, RelicResource.EffectType.GLASS_CELL_BONUS), 0)


static func special_cell_extra(run_state: RunState) -> int:
	if run_state == null:
		return 0
	return maxi(total_effect(run_state.relic_ids, RelicResource.EffectType.SPECIAL_CELL_EXTRA), 0)


static func try_cheat_death(run_state: RunState) -> bool:
	if run_state == null or run_state.cheat_death_used:
		return false
	var available := total_effect(run_state.relic_ids, RelicResource.EffectType.CHEAT_DEATH)
	if available <= 0:
		return false
	run_state.cheat_death_used = true
	return true


static func _apply_effect(relic: RelicResource, run_state: RunState, on_acquire: bool) -> bool:
	match relic.effect_type:
		RelicResource.EffectType.MAX_GRAVITY_CHARGES:
			if on_acquire:
				run_state.increase_max_gravity_charges(relic.effect_value)
			return true
		RelicResource.EffectType.GOLD_BONUS_PERCENT:
			return true
		RelicResource.EffectType.CASCADE_CHARGE_BONUS:
			return true
		RelicResource.EffectType.FREE_ROTATION:
			return true
		RelicResource.EffectType.DOUBLE_CARD_COLOR:
			return true
		RelicResource.EffectType.CHEAT_DEATH:
			return true
		RelicResource.EffectType.RAINBOW_BRIDGE_DOUBLE:
			return true
		RelicResource.EffectType.GLOBAL_MULT_BONUS:
			return true
		RelicResource.EffectType.COLOR_MULT_BONUS:
			return true
		RelicResource.EffectType.COLOR_CHIPS_BONUS:
			return true
		RelicResource.EffectType.FLAT_CHIPS_BONUS:
			return true
		RelicResource.EffectType.START_GOLD:
			if on_acquire:
				run_state.add_gold(relic.effect_value)
			return true
		RelicResource.EffectType.SHOP_DISCOUNT:
			return true
		RelicResource.EffectType.EXTRA_TURN:
			return true
		RelicResource.EffectType.GOLD_CELL_BONUS:
			return true
		RelicResource.EffectType.BOMB_SCORE_BONUS:
			return true
		RelicResource.EffectType.RAINBOW_CELL_BONUS:
			return true
		RelicResource.EffectType.GLASS_CELL_BONUS:
			return true
		RelicResource.EffectType.SPECIAL_CELL_EXTRA:
			return true
	return false
