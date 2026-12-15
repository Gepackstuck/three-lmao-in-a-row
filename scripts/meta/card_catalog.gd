class_name CardCatalog
extends RefCounted

const CARD_PATHS: Array[String] = [
	"res://resources/cards/red_orb.tres",
	"res://resources/cards/red_laser.tres",
	"res://resources/cards/blue_ice.tres",
	"res://resources/cards/blue_glacier.tres",
	"res://resources/cards/green_growth.tres",
	"res://resources/cards/green_forest.tres",
	"res://resources/cards/yellow_spark.tres",
	"res://resources/cards/yellow_bolt.tres",
	"res://resources/cards/purple_vortex.tres",
	"res://resources/cards/purple_maelstrom.tres",
	"res://resources/cards/orange_ram.tres",
	"res://resources/cards/orange_avalanche.tres",
	"res://resources/cards/rainbow_bridge.tres",
	"res://resources/cards/red_ember.tres",
	"res://resources/cards/red_mirror.tres",
	"res://resources/cards/yellow_coin.tres",
	"res://resources/cards/yellow_storm.tres",
	"res://resources/cards/blue_tide.tres",
	"res://resources/cards/blue_storm.tres",
	"res://resources/cards/green_spore.tres",
	"res://resources/cards/green_vine.tres",
	"res://resources/cards/purple_echo.tres",
	"res://resources/cards/purple_battery.tres",
	"res://resources/cards/orange_slam.tres",
	"res://resources/cards/orange_barrel.tres",
	"res://resources/cards/chromatic_bomb.tres",
	"res://resources/cards/blue_deluge.tres",
	"res://resources/cards/green_bloom.tres",
	"res://resources/cards/red_harvest.tres",
	"res://resources/cards/yellow_clockwork.tres",
	"res://resources/cards/purple_collapse.tres",
	"res://resources/cards/orange_meteor.tres",
	"res://resources/cards/red_frenzy.tres",
	"res://resources/cards/yellow_cascade.tres",
	"res://resources/cards/blue_prism.tres",
	"res://resources/cards/green_cycle.tres",
	"res://resources/cards/purple_surge.tres",
	"res://resources/cards/orange_riot.tres",
	"res://resources/cards/gold_fever.tres",
	"res://resources/cards/golden_touch.tres",
	"res://resources/cards/bomb_shell.tres",
	"res://resources/cards/demolition.tres",
	"res://resources/cards/rainbow_cell.tres",
	"res://resources/cards/rainbow_weave.tres",
	"res://resources/cards/glass_edge.tres",
	"res://resources/cards/glass_cannon.tres",
	"res://resources/cards/fragile_genius.tres",
	"res://resources/cards/shatter_blast.tres",
	"res://resources/cards/gilded_vein.tres",
	"res://resources/cards/molten_core.tres",
	"res://resources/cards/cursed_jackpot.tres",
	"res://resources/cards/thermal_reactor.tres",
	"res://resources/cards/ice_bank.tres",
	"res://resources/cards/condenser.tres",
	"res://resources/cards/red_overload.tres",
	"res://resources/cards/blessed_jackpot.tres",
]

static var _cards_by_id: Dictionary = {}
static var _cards: Array[CardResource] = []
static var _loaded := false


static func load_catalog() -> void:
	if _loaded:
		return
	_loaded = true
	for path in CARD_PATHS:
		var resource: Resource = load(path)
		if resource is CardResource:
			var card: CardResource = resource
			_cards.append(card)
			_cards_by_id[card.id] = card
		else:
			push_error("Failed to load card: %s" % path)


static func all_cards() -> Array[CardResource]:
	load_catalog()
	return _cards


static func get_card(card_id: StringName) -> CardResource:
	load_catalog()
	if _cards_by_id.has(card_id):
		return _cards_by_id[card_id]
	return null


static func get_card_ids() -> Array[StringName]:
	load_catalog()
	var ids: Array[StringName] = []
	for card in _cards:
		ids.append(card.id)
	return ids


static func cards_for_ids(card_ids: Array[StringName]) -> Array[CardResource]:
	var result: Array[CardResource] = []
	for card_id in card_ids:
		var card := get_card(card_id)
		if card != null:
			result.append(card)
	return result


static func card_for_match(piece_type: int, tier: MatchThreeLogic.Tier) -> CardResource:
	load_catalog()
	if tier == MatchThreeLogic.Tier.RARE:
		return get_card(&"rainbow_bridge")
	var wanted_tier := CardResource.TierValue.BASE
	if tier == MatchThreeLogic.Tier.ENHANCED:
		wanted_tier = CardResource.TierValue.ENHANCED
	for card in _cards:
		if card.color == piece_type and card.tier == wanted_tier:
			return card
	return get_card(&"rainbow_bridge")
