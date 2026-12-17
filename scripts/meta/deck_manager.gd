class_name DeckManager
extends RefCounted

const FREEZE_TURNS := 2
const MAX_RAINBOW_CELLS := 4
const MAX_CARD_FROZEN_CELLS := 12
const MAX_ACTIVATIONS_PER_CARD_ID := 2

var _grid: GridManager
var _gravity: GravityController
var _run_state: RunState
var _event_rng: EventRNG
var _score_callback: Callable
var _mutation_manager: DeckMutationManager
var banned_color: int = -1
var min_group_size: int = MatchThreeLogic.MIN_MATCH_LENGTH
var weak_group_score_scale: float = 0.0


func _init(
	grid: GridManager = null,
	gravity: GravityController = null,
	run_state: RunState = null,
	event_rng: EventRNG = null,
	score_callback: Callable = Callable(),
	mutation_manager: DeckMutationManager = null
) -> void:
	_grid = grid
	_gravity = gravity
	_run_state = run_state
	_event_rng = event_rng if event_rng != null else EventRNG.new(0, 1)
	_score_callback = score_callback
	_mutation_manager = mutation_manager
	if _grid != null and _run_state != null:
		var callback := Callable(_run_state, "record_frozen_clear")
		if not _grid.frozen_piece_cleared.is_connected(callback):
			_grid.frozen_piece_cleared.connect(callback)


static func base_chips_for(match_group: MatchThreeLogic.MatchGroup) -> int:
	var chips := match_group.cells.size() * 10
	if match_group.tier == MatchThreeLogic.Tier.ENHANCED:
		chips += 20
	elif match_group.tier == MatchThreeLogic.Tier.RARE:
		chips += 50
	return chips


func preview_match_group(match_group: MatchThreeLogic.MatchGroup, cascade_step: int = 1) -> Dictionary:
	if match_group == null:
		return {
			"chips": 0, "mult": 0, "score": 0, "card_ids": [], "card_count": 0,
			"cards": [], "banned": false, "blocked": false,
		}
	var banned := banned_color >= 0 and match_group.piece_type == banned_color
	var weak_group := match_group.cells.size() < min_group_size
	if weak_group and weak_group_score_scale <= 0.0:
		return {
			"chips": 0, "mult": 0, "score": 0, "card_ids": [], "card_count": 0,
			"cards": [], "banned": false, "blocked": true,
		}
	var preview_ice := 0
	if _grid != null:
		for cell in match_group.cells:
			if _grid.is_frozen(cell):
				preview_ice += 1
	var deck_cards := _current_deck_cards(preview_ice)
	var activations: Array[CardResource] = _collect_activations(deck_cards, match_group)
	var group_size := match_group.cells.size()
	var special_counts := _special_counts_for_group(match_group)
	var rainbow_count := int(special_counts.get("rainbow", 0))
	var glass_count := int(special_counts.get("glass", 0))
	var total_chips := base_chips_for(match_group) + RelicEffects.flat_chips_bonus(_run_state, cascade_step)
	total_chips += RelicEffects.color_chips_bonus(_run_state, match_group.piece_type, group_size)
	total_chips += glass_count * RelicEffects.glass_cell_bonus(_run_state)
	var total_mult := 1 + RelicEffects.global_mult_bonus(_run_state, cascade_step)
	total_mult += RelicEffects.color_mult_bonus(_run_state, match_group.piece_type, group_size)
	total_mult += rainbow_count * (1 + RelicEffects.rainbow_cell_bonus(_run_state))
	var card_ids: Array[StringName] = []
	var cards: Array[Dictionary] = []
	for card in activations:
		var contribution := _card_contribution(card, match_group, cascade_step, deck_cards)
		var card_chips := int(contribution["chips"])
		var card_mult := int(contribution["mult"])
		total_chips += card_chips
		total_mult += card_mult
		card_ids.append(card.id)
		cards.append({
			"card_id": card.id,
			"name": card.display_name,
			"color": card.color,
			"chips": card_chips,
			"mult": card_mult,
		})
	var color_bonus := _color_set_bonus(match_group.piece_type, deck_cards)
	total_chips += int(color_bonus.get("chips", 0))
	total_mult += int(color_bonus.get("mult", 0))
	var alternation_bonus := _alternation_bonus(activations)
	total_chips += int(alternation_bonus.get("chips", 0))
	total_mult += int(alternation_bonus.get("mult", 0))
	var engine_scale := _run_state.engine_score_multiplier(cascade_step) if _run_state != null else 1.0
	var effective_mult := float(total_mult) * engine_scale
	var total_score := floori(float(total_chips) * effective_mult + 0.0000001)
	if glass_count > 0:
		total_score *= 2
	if banned:
		total_score = floori(float(total_score) * 0.5)
	if weak_group and weak_group_score_scale > 0.0:
		total_score = floori(float(total_score) * weak_group_score_scale)
	total_score = floori(float(total_score) * cascade_score_scale(cascade_step))
	return {
		"chips": total_chips,
		"mult": effective_mult,
		"engine_scale": engine_scale,
		"score": total_score,
		"card_ids": card_ids,
		"card_count": activations.size(),
		"cards": cards,
		"color_set_count": int(color_bonus.get("count", 0)),
		"alternations": int(alternation_bonus.get("alternations", 0)),
		"banned": banned,
		"blocked": false,
	}


func resolve_match_group(
	match_group: MatchThreeLogic.MatchGroup,
	cascade_step: int = 1,
	apply_score: bool = true,
	specials: Dictionary = {}
) -> Array[Dictionary]:
	var log: Array[Dictionary] = []
	if match_group == null:
		return log
	var banned := banned_color >= 0 and match_group.piece_type == banned_color
	var weak_group := match_group.cells.size() < min_group_size
	var blocked := weak_group and weak_group_score_scale <= 0.0
	if blocked:
		log.append({
			"event": "score_calculated",
			"base_chips": 0,
			"base_mult": 0,
			"chips": 0,
			"mult": 0,
			"score": 0,
			"banned": false,
			"blocked": true,
			"card_count": 0,
			"cascade_step": cascade_step,
		})
		return log
	var deck_cards := _current_deck_cards()
	var activation_feedback: Dictionary = {}
	var activations: Array[CardResource] = _collect_activations(deck_cards, match_group, activation_feedback)
	var group_size := match_group.cells.size()
	var special_counts := _special_counts_for_group(match_group, specials)
	var rainbow_count := int(special_counts.get("rainbow", 0))
	var glass_count := int(special_counts.get("glass", 0))
	var relic_chips := RelicEffects.flat_chips_bonus(_run_state, cascade_step)
	relic_chips += RelicEffects.color_chips_bonus(_run_state, match_group.piece_type, group_size)
	relic_chips += glass_count * RelicEffects.glass_cell_bonus(_run_state)
	var base_chips := base_chips_for(match_group) + relic_chips
	var base_mult := 1 + RelicEffects.global_mult_bonus(_run_state, cascade_step)
	base_mult += RelicEffects.color_mult_bonus(_run_state, match_group.piece_type, group_size)
	base_mult += rainbow_count * (1 + RelicEffects.rainbow_cell_bonus(_run_state))
	var total_chips := base_chips
	var total_mult := base_mult
	# Report the exact source without adding its bonus a second time.
	if _run_state != null:
		for relic_id in _run_state.relic_ids:
			var relic := RelicEffects.get_relic(relic_id)
			if relic == null or not RelicEffects.condition_met(relic, cascade_step, group_size): continue
			var value := relic.effect_value
			var bonus := ""
			match relic.effect_type:
				RelicResource.EffectType.FLAT_CHIPS_BONUS:
					bonus = "+%d СИЛЫ" % value
				RelicResource.EffectType.GLOBAL_MULT_BONUS:
					bonus = "+%d МНОЖ." % value
				RelicResource.EffectType.COLOR_CHIPS_BONUS:
					if relic.color == match_group.piece_type: bonus = "+%d СИЛЫ" % value
				RelicResource.EffectType.COLOR_MULT_BONUS:
					if relic.color == match_group.piece_type: bonus = "+%d МНОЖ." % value
				RelicResource.EffectType.GLASS_CELL_BONUS:
					if glass_count > 0: bonus = "+%d СИЛЫ" % (value * glass_count)
				RelicResource.EffectType.RAINBOW_CELL_BONUS:
					if rainbow_count > 0: bonus = "+%d МНОЖ." % (value * rainbow_count)
				RelicResource.EffectType.DOUBLE_CARD_COLOR:
					if activation_feedback.has(RelicEffects.target_color(relic)): bonus = "ПЕРВАЯ КАРТА ×2"
				RelicResource.EffectType.RAINBOW_BRIDGE_DOUBLE:
					if activation_feedback.has("rainbow"): bonus = "РАДУЖНЫЙ МОСТ ×2"
			if not bonus.is_empty():
				log.append({"event": "relic_triggered", "relic_id": relic_id, "text": bonus})
	var triggered_effects: Dictionary = {}
	for card in activations:
		var contribution := _card_contribution(card, match_group, cascade_step, deck_cards)
		var chips := int(contribution["chips"])
		var mult := int(contribution["mult"])
		total_chips += chips
		total_mult += mult
		log.append({
			"event": "card_triggered",
			"card_id": card.id,
			"display_name": card.display_name,
			"color": card.color,
			"effect_type": card.effect_type,
			"chips": chips,
			"mult": mult,
		})
		if card.effect_type != &"none" and card.effect_type != &"score_bonus" \
				and not triggered_effects.has(card.id):
			triggered_effects[card.id] = true
			_apply_non_score_effect(card, match_group, log)
	var color_bonus := _color_set_bonus(match_group.piece_type, deck_cards)
	var color_bonus_chips := int(color_bonus.get("chips", 0))
	var color_bonus_mult := int(color_bonus.get("mult", 0))
	total_chips += color_bonus_chips
	total_mult += color_bonus_mult
	if color_bonus_chips > 0 or color_bonus_mult > 0:
		log.append({
			"event": "color_set_bonus",
			"color": match_group.piece_type,
			"count": int(color_bonus.get("count", 0)),
			"chips": color_bonus_chips,
			"mult": color_bonus_mult,
		})
	var alternation_bonus := _alternation_bonus(activations)
	var alternation_chips := int(alternation_bonus.get("chips", 0))
	var alternation_mult := int(alternation_bonus.get("mult", 0))
	total_chips += alternation_chips
	total_mult += alternation_mult
	if alternation_chips > 0 or alternation_mult > 0:
		log.append({
			"event": "alternation_bonus",
			"alternations": int(alternation_bonus.get("alternations", 0)),
			"chips": alternation_chips,
			"mult": alternation_mult,
		})
	var engine_scale := _run_state.engine_score_multiplier(cascade_step) if _run_state != null else 1.0
	var effective_mult := float(total_mult) * engine_scale
	if engine_scale > 1.0:
		if cascade_step >= 4:
			_run_state.sync_card_progress()
			for index in _run_state.deck.size():
				if _run_state.deck[index] == &"thermal_reactor":
					var progress: Dictionary = _run_state.card_progress[index]
					progress["peak_wave"] = maxi(int(progress.get("peak_wave", 0)), cascade_step)
					progress["amplified_groups"] = int(progress.get("amplified_groups", 0)) + 1
		log.append({"event": "engine_multiplier", "factor": engine_scale, "mult": effective_mult,
			"thermal": _run_state.deck.has(&"thermal_reactor"),
			"discharge": _run_state.discharge_multiplier})
	var total_score := floori(float(total_chips) * effective_mult + 0.0000001)
	if glass_count > 0:
		total_score *= 2
	if banned:
		total_score = floori(float(total_score) * 0.5)
	if weak_group and weak_group_score_scale > 0.0:
		total_score = floori(float(total_score) * weak_group_score_scale)
	var cascade_scale := cascade_score_scale(cascade_step)
	total_score = floori(float(total_score) * cascade_scale)
	if glass_count > 0 and _grid != null:
		for cell in match_group.cells:
			if _grid.is_glass_cell(cell):
				_grid.clear_special_cell(cell)
	if apply_score and total_score > 0:
		_add_score(total_score)
	log.append({
		"event": "score_calculated",
		"base_chips": base_chips,
		"base_mult": base_mult,
		"chips": total_chips,
		"mult": effective_mult,
		"engine_scale": engine_scale,
		"score": total_score,
		"banned": banned,
		"blocked": false,
		"card_count": activations.size(),
		"cascade_step": cascade_step,
		"cascade_scale": cascade_scale,
		"weak_group": weak_group,
		"group_scale": weak_group_score_scale if weak_group else 1.0,
		"glass_scale": 2 if glass_count > 0 else 1,
	})
	if not activations.is_empty():
		log.append({
			"event": "cards_activated",
			"count": activations.size(),
			"color": match_group.piece_type,
			"cascade_step": cascade_step,
		})
	return log


func _card_contribution(
	card: CardResource,
	match_group: MatchThreeLogic.MatchGroup,
	cascade_step: int,
	deck_cards: Array[CardResource]
) -> Dictionary:
	var chips := maxi(card.chips_bonus, 0)
	var mult := maxi(card.mult_bonus, 0)
	if card.color >= 0 and (card.scale_chips != 0 or card.scale_mult != 0):
		var same_color := 0
		for deck_card in deck_cards:
			if deck_card.color == card.color:
				same_color += 1
		chips += maxi(card.scale_chips, 0) * same_color
		mult += maxi(card.scale_mult, 0) * same_color
	if cascade_step >= 2:
		chips += maxi(card.cascade_chips, 0)
		mult += maxi(card.cascade_mult, 0)
	if match_group.cells.size() >= 4:
		mult += maxi(card.enhanced_mult, 0)
	if card.synergy_color >= 0:
		var partner_cards := 0
		for deck_card in deck_cards:
			if deck_card.color == card.synergy_color:
				partner_cards += 1
		if partner_cards >= maxi(card.synergy_count, 1):
			chips += maxi(card.synergy_chips, 0)
			mult += maxi(card.synergy_mult, 0)
	return {"chips": chips, "mult": mult}


static func _color_set_bonus(color: int, deck_cards: Array[CardResource]) -> Dictionary:
	if color < 0:
		return {"chips": 0, "mult": 0, "count": 0}
	var count := 0
	for deck_card in deck_cards:
		if deck_card.color == color:
			count += 1
	var chips := 0
	var mult := 0
	var is_mult_color := color == GridManager.PieceType.RED or color == GridManager.PieceType.PURPLE
	if count >= 3:
		if is_mult_color:
			mult += 1
		else:
			chips += 15
	if count >= 5:
		if is_mult_color:
			mult += 1
		else:
			chips += 20
	return {"chips": chips, "mult": mult, "count": count}


static func _alternation_bonus(activations: Array[CardResource]) -> Dictionary:
	if activations.size() < 2:
		return {"chips": 0, "mult": 0, "alternations": 0}
	var alternations := 0
	var previous_role := ""
	for card in activations:
		var role := ""
		if card.color == GridManager.PieceType.RED or card.color == GridManager.PieceType.PURPLE:
			role = "mult"
		elif card.color == GridManager.PieceType.YELLOW \
				or card.color == GridManager.PieceType.GREEN \
				or card.color == GridManager.PieceType.BLUE \
				or card.color == GridManager.PieceType.ORANGE:
			role = "chips"
		if role.is_empty():
			continue
		if not previous_role.is_empty() and role != previous_role:
			alternations += 1
		previous_role = role
	if alternations < 2:
		return {"chips": 0, "mult": 0, "alternations": alternations}
	return {
		"chips": 15 * alternations,
		"mult": int((alternations + 1) / 2),
		"alternations": alternations,
	}


static func merge_factor(merge_level: int) -> int:
	return 1 << maxi(merge_level, 0)


static func card_with_progress(card: CardResource, progress: Dictionary, preview_ice: int = 0) -> CardResource:
	if card == null:
		return null
	var merge_level := maxi(int(progress.get("merge_level", 0)), 0)
	var ice_chips := int(progress.get("ice_chips", 0))
	if merge_level <= 0 and card.id != &"ice_bank":
		return card
	var duplicate_value: Resource = card.duplicate()
	if not duplicate_value is CardResource:
		return card
	var modified: CardResource = duplicate_value
	if card.id == &"ice_bank":
		modified.chips_bonus += ice_chips + preview_ice * 2
	if merge_level > 0:
		var factor := merge_factor(merge_level)
		modified.chips_bonus *= factor
		modified.mult_bonus *= factor
		modified.scale_chips *= factor
		modified.scale_mult *= factor
		modified.cascade_chips *= factor
		modified.cascade_mult *= factor
		modified.enhanced_mult *= factor
		modified.synergy_chips *= factor
		modified.synergy_mult *= factor
		if modified.effect_value > 0:
			modified.effect_value *= factor
	return modified


static func card_description_with_progress(card: CardResource, progress: Dictionary) -> String:
	if card == null:
		return ""
	var merge_level := maxi(int(progress.get("merge_level", 0)), 0)
	if merge_level <= 0:
		return card.description
	return "%s\nСЛИЯНИЕ x%d: БОНУСЫ КАРТЫ x%d" % [
		card.description,
		merge_level,
		merge_factor(merge_level),
	]


func _current_deck_cards(preview_ice: int = 0) -> Array[CardResource]:
	if _run_state == null:
		return []
	_run_state.sync_card_progress()
	var cards: Array[CardResource] = []
	for index in _run_state.deck.size():
		var card := CardCatalog.get_card(_run_state.deck[index])
		if card == null:
			continue
		cards.append(card_with_progress(card, _run_state.card_progress[index], preview_ice))
	return cards


func _card_matches(card: CardResource, match_group: MatchThreeLogic.MatchGroup) -> bool:
	if card.color != CardResource.ANY_COLOR and card.color != match_group.piece_type:
		return false
	if card.tier <= CardResource.TierValue.BASE:
		return true
	return int(match_group.tier) >= card.tier


func _collect_activations(
	deck_before: Array[CardResource],
	match_group: MatchThreeLogic.MatchGroup,
	feedback: Dictionary = {}
) -> Array[CardResource]:
	var activations: Array[CardResource] = []
	var doubled_colors: Dictionary = {}
	var id_activations: Dictionary = {}
	for card in deck_before:
		if not _card_matches(card, match_group):
			continue
		if card.effect_type == &"activate_all":
			var rounds := 1
			if RelicEffects.is_rainbow_bridge_doubled(_run_state):
				rounds = 2
			for round_index in rounds:
				for other in deck_before:
					if other.color == CardResource.ANY_COLOR:
						continue
					var other_key := String(other.id)
					var other_used := int(id_activations.get(other_key, 0))
					if other_used >= MAX_ACTIVATIONS_PER_CARD_ID:
						continue
					activations.append(other)
					if round_index == 1: feedback["rainbow"] = true
					id_activations[other_key] = other_used + 1
		else:
			var key := String(card.id)
			var used := int(id_activations.get(key, 0))
			if used >= MAX_ACTIVATIONS_PER_CARD_ID:
				continue
			var repeats := 1
			if RelicEffects.is_color_doubled(_run_state, card.color) \
					and not doubled_colors.has(card.color):
				repeats = 2
				doubled_colors[card.color] = true
			for repeat_index in repeats:
				if used >= MAX_ACTIVATIONS_PER_CARD_ID:
					break
				activations.append(card)
				if repeat_index == 1: feedback[card.color] = true
				used += 1
			id_activations[key] = used
	return activations


func _special_counts_for_group(
	match_group: MatchThreeLogic.MatchGroup,
	specials: Dictionary = {}
) -> Dictionary:
	if specials.has("rainbow") or specials.has("glass"):
		return {
			"rainbow": maxi(int(specials.get("rainbow", 0)), 0),
			"glass": maxi(int(specials.get("glass", 0)), 0),
		}
	var rainbow := 0
	var glass := 0
	if _grid != null:
		for cell in match_group.cells:
			if _grid.is_rainbow_cell(cell):
				rainbow += 1
			if _grid.is_glass_cell(cell):
				glass += 1
	return {"rainbow": rainbow, "glass": glass}


func _mark_special_cells(kind: StringName, count: int) -> Array[Vector2i]:
	var marked: Array[Vector2i] = []
	if _grid == null or count <= 0:
		return marked
	if kind == &"rainbow":
		var existing := _grid.get_special_cells_of_kind(&"rainbow").size()
		count = mini(count, maxi(MAX_RAINBOW_CELLS - existing, 0))
		if count <= 0:
			return marked
	var candidates: Array[Vector2i] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			if _grid.is_empty(cell) or _grid.is_immovable(cell):
				continue
			if _grid.has_special_cell(cell):
				continue
			candidates.append(cell)
	var mark_count := mini(count, candidates.size())
	for mark_index in mark_count:
		var pick := _event_rng.pick_index(candidates.size())
		var cell := candidates[pick]
		candidates.remove_at(pick)
		if _grid.set_special_cell(cell, kind):
			marked.append(cell)
	return marked


func _apply_non_score_effect(
	card: CardResource,
	match_group: MatchThreeLogic.MatchGroup,
	log: Array[Dictionary]
) -> void:
	var affected_cells: Array[Vector2i] = []
	var status_cells: Array[Vector2i] = []
	var special_kind: StringName = &""
	match card.effect_type:
		&"freeze_random":
			status_cells = _freeze_random(card.effect_value, affected_cells)
		&"spawn_pieces":
			affected_cells = _spawn_in_empty_cells(card.effect_value)
		&"laser_row":
			affected_cells = _clear_row(_row_of(match_group), log)
		&"clear_column":
			affected_cells = _clear_column(_column_of(match_group), log)
		&"remove_random":
			affected_cells = _remove_random(card.effect_value)
		&"spawn_gold_cells":
			special_kind = &"gold"
			affected_cells = _mark_special_cells(special_kind, card.effect_value)
		&"spawn_bomb_cells":
			special_kind = &"bomb"
			affected_cells = _mark_special_cells(special_kind, card.effect_value)
		&"spawn_rainbow_cells":
			special_kind = &"rainbow"
			affected_cells = _mark_special_cells(special_kind, card.effect_value)
		&"spawn_glass_cells":
			special_kind = &"glass"
			affected_cells = _mark_special_cells(special_kind, card.effect_value)
		&"restore_charge":
			var granted := _grant_charges(card.effect_value)
			log.append({
				"event": "card_charges",
				"card_id": card.id,
				"display_name": card.display_name,
				"charges": granted,
			})
			return
	log.append({
		"event": "card_effect",
		"card_id": card.id,
		"display_name": card.display_name,
		"effect_type": card.effect_type,
		"color": card.color,
		"affected_cells": affected_cells,
		"status_cells": status_cells,
		"special_kind": String(special_kind),
	})


func _row_of(match_group: MatchThreeLogic.MatchGroup) -> int:
	if match_group.cells.is_empty():
		return 0
	var best_row := match_group.cells[0].y
	var row_counts: Dictionary = {}
	for cell in match_group.cells:
		row_counts[cell.y] = int(row_counts.get(cell.y, 0)) + 1
	var best_count := 0
	for row in row_counts.keys():
		var count := int(row_counts[row])
		if count > best_count:
			best_count = count
			best_row = row
	return best_row


func _column_of(match_group: MatchThreeLogic.MatchGroup) -> int:
	if match_group.cells.is_empty():
		return 0
	var best_column := match_group.cells[0].x
	var column_counts: Dictionary = {}
	for cell in match_group.cells:
		column_counts[cell.x] = int(column_counts.get(cell.x, 0)) + 1
	var best_count := 0
	for column in column_counts.keys():
		var count := int(column_counts[column])
		if count > best_count:
			best_count = count
			best_column = column
	return best_column


func _clear_row(row: int, log: Array[Dictionary]) -> Array[Vector2i]:
	var cleared: Array[Vector2i] = []
	if _grid == null:
		return cleared
	for x in _grid.width:
		var cell := Vector2i(x, row)
		if _grid.is_empty(cell):
			continue
		_grid.set_piece(cell, GridManager.EMPTY)
		cleared.append(cell)
	if not cleared.is_empty():
		log.append({"event": "extra_clear", "cells": cleared})
	return cleared


func _clear_column(column: int, log: Array[Dictionary]) -> Array[Vector2i]:
	var cleared: Array[Vector2i] = []
	if _grid == null:
		return cleared
	for y in _grid.height:
		var cell := Vector2i(column, y)
		if _grid.is_empty(cell):
			continue
		_grid.set_piece(cell, GridManager.EMPTY)
		cleared.append(cell)
	if not cleared.is_empty():
		log.append({"event": "extra_clear", "cells": cleared})
	return cleared


func _remove_random(count: int) -> Array[Vector2i]:
	var cleared: Array[Vector2i] = []
	if _grid == null or count <= 0:
		return cleared
	var candidates: Array[Vector2i] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			if not _grid.is_empty(cell):
				candidates.append(cell)
	var remove_count := mini(count, candidates.size())
	for remove_index in remove_count:
		var pick := _event_rng.pick_index(candidates.size())
		var cell := candidates[pick]
		candidates.remove_at(pick)
		_grid.set_piece(cell, GridManager.EMPTY)
		cleared.append(cell)
	return cleared


func _freeze_random(count: int, affected_cells: Array[Vector2i]) -> Array[Vector2i]:
	var frozen_cells: Array[Vector2i] = []
	if _grid == null or count <= 0:
		return frozen_cells
	var already_frozen := _grid.get_frosted_cells().size()
	var remaining_capacity := maxi(MAX_CARD_FROZEN_CELLS - already_frozen, 0)
	if remaining_capacity <= 0:
		return frozen_cells
	var candidates: Array[Vector2i] = []
	for y in _grid.height:
		for x in _grid.width:
			var cell := Vector2i(x, y)
			var piece_type := _grid.get_piece(cell)
			if piece_type == GridManager.EMPTY or _grid.is_immovable(cell) or _grid.is_frozen(cell):
				continue
			if _mutation_manager != null and _mutation_manager.is_freeze_protected(piece_type):
				continue
			candidates.append(cell)
	var freeze_count := mini(mini(count, candidates.size()), remaining_capacity)
	for freeze_index in freeze_count:
		var pick := _event_rng.pick_index(candidates.size())
		var cell := candidates[pick]
		candidates.remove_at(pick)
		if _grid.freeze_cell(cell, FREEZE_TURNS):
			frozen_cells.append(cell)
			affected_cells.append(cell)
	return frozen_cells


func _spawn_in_empty_cells(count: int) -> Array[Vector2i]:
	var spawned: Array[Vector2i] = []
	if _grid == null or count <= 0:
		return spawned
	var empty_cells := _grid.get_empty_cells()
	var spawn_count := mini(count, empty_cells.size())
	for spawn_index in spawn_count:
		var pick := _event_rng.pick_index(empty_cells.size())
		var cell := empty_cells[pick]
		empty_cells.remove_at(pick)
		var allowed: Array[int] = []
		for piece_type in GridManager.PIECE_TYPES:
			if not _spawn_forms_match(cell, piece_type):
				allowed.append(piece_type)
		var chosen_type: int
		if allowed.is_empty():
			chosen_type = GridManager.PIECE_TYPES[
				_event_rng.randi_range(0, GridManager.PIECE_TYPES.size() - 1)
			]
		else:
			chosen_type = allowed[_event_rng.randi_range(0, allowed.size() - 1)]
		_grid.set_piece(cell, chosen_type)
		spawned.append(cell)
	return spawned


func _spawn_forms_match(start: Vector2i, piece_type: int) -> bool:
	var visited: Dictionary = {start: true}
	var stack: Array[Vector2i] = [start]
	var count := 0
	while not stack.is_empty():
		var cell: Vector2i = stack.pop_back()
		count += 1
		if count >= MatchThreeLogic.MIN_MATCH_LENGTH:
			return true
		for offset in MatchThreeLogic.NEIGHBOR_OFFSETS:
			var neighbor := cell + offset
			if not _grid.is_valid_position(neighbor) or visited.has(neighbor):
				continue
			if _grid.get_piece(neighbor) != piece_type:
				continue
			visited[neighbor] = true
			stack.append(neighbor)
	return false


func _grant_charges(amount: int) -> int:
	if amount <= 0:
		return 0
	if _run_state != null:
		return _run_state.add_gravity_charges(amount)
	if _gravity != null:
		return _gravity.add_charges(amount)
	return 0


func _add_score(points: int) -> void:
	if points == 0 or not _score_callback.is_valid():
		return
	_score_callback.call(points)


static func cascade_score_scale(depth: int) -> float:
	return maxf(0.3, 1.0 - 0.12 * float(maxi(depth - 1, 0)))
