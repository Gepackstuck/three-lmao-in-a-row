class_name DeathScreen
extends CanvasLayer

signal restart_requested
signal workshop_requested
signal daily_requested
signal continue_endless_requested
signal menu_requested

var _title_label: Label
var _body_label: Label
var _deck_header_label: Label
var _deck_flow: HFlowContainer
var _relic_header_label: Label
var _relic_flow: HFlowContainer
var _summary_scroll: ScrollContainer
var _workshop_button: Button
var _continue_endless_button: Button
var _seed_label: Label
var _copy_seed_button: Button
var _seed_copied_label: Label
var _run_seed := 0


func _ready() -> void:
	layer = 20
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(UiStyle.make_dim_rect())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 18))
	center.add_child(panel)
	UiStyle.attach_viewport_fit(panel, 16.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	panel.add_child(box)
	_title_label = UiStyle.make_label("ЗАБЕГ ОКОНЧЕН", 32, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)
	_body_label = UiStyle.make_label("", 16, UiStyle.COLOR_WHITE)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_body_label)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	box.add_child(seed_row)
	_seed_label = UiStyle.make_label("СИД: 0", 14, UiStyle.COLOR_CYAN)
	_seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_row.add_child(_seed_label)
	_seed_copied_label = UiStyle.make_label("", 12, UiStyle.COLOR_GREEN)
	_seed_copied_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_row.add_child(_seed_copied_label)
	_copy_seed_button = Button.new()
	_copy_seed_button.text = "КОПИРОВАТЬ СИД"
	_copy_seed_button.custom_minimum_size = Vector2(180.0, 0.0)
	UiStyle.style_secondary_button(_copy_seed_button, 14)
	_copy_seed_button.pressed.connect(_on_copy_seed_pressed)
	seed_row.add_child(_copy_seed_button)
	_summary_scroll = ScrollContainer.new()
	_summary_scroll.custom_minimum_size = Vector2(0.0, 150.0)
	_summary_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_summary_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(_summary_scroll)
	var summary_box := VBoxContainer.new()
	summary_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_box.add_theme_constant_override("separation", 5)
	_summary_scroll.add_child(summary_box)
	_deck_header_label = UiStyle.make_label("КОЛОДА (0)", 14, UiStyle.COLOR_CYAN)
	summary_box.add_child(_deck_header_label)
	_deck_flow = HFlowContainer.new()
	_deck_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_flow.add_theme_constant_override("h_separation", 6)
	_deck_flow.add_theme_constant_override("v_separation", 6)
	summary_box.add_child(_deck_flow)
	_relic_header_label = UiStyle.make_label("РЕЛИКВИИ (0)", 14, UiStyle.COLOR_YELLOW)
	summary_box.add_child(_relic_header_label)
	_relic_flow = HFlowContainer.new()
	_relic_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_relic_flow.add_theme_constant_override("h_separation", 6)
	_relic_flow.add_theme_constant_override("v_separation", 6)
	summary_box.add_child(_relic_flow)
	_continue_endless_button = Button.new()
	_continue_endless_button.text = "ПРОДОЛЖИТЬ В БЕСКОНЕЧНОМ"
	_continue_endless_button.custom_minimum_size = Vector2(0.0, 48.0)
	_continue_endless_button.visible = false
	UiStyle.style_button(_continue_endless_button, 20, UiStyle.COLOR_GREEN)
	_continue_endless_button.pressed.connect(func() -> void: continue_endless_requested.emit())
	box.add_child(_continue_endless_button)
	var secondary_row := HBoxContainer.new()
	secondary_row.add_theme_constant_override("separation", 10)
	box.add_child(secondary_row)
	var menu_button := Button.new()
	menu_button.text = "В МЕНЮ"
	menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(menu_button, 18)
	menu_button.pressed.connect(func() -> void: menu_requested.emit())
	secondary_row.add_child(menu_button)
	_workshop_button = Button.new()
	_workshop_button.text = "МАСТЕРСКАЯ"
	_workshop_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(_workshop_button, 18)
	_workshop_button.pressed.connect(func() -> void: workshop_requested.emit())
	secondary_row.add_child(_workshop_button)
	var daily_button := Button.new()
	daily_button.text = "ДЕЙЛИ-ЗАБЕГ"
	daily_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_secondary_button(daily_button, 18)
	daily_button.pressed.connect(func() -> void: daily_requested.emit())
	secondary_row.add_child(daily_button)
	var button := Button.new()
	button.text = "НОВЫЙ ЗАБЕГ"
	button.custom_minimum_size = Vector2(0.0, 48.0)
	UiStyle.style_button(button, 22)
	button.pressed.connect(_on_restart_pressed)
	box.add_child(button)


func show_result(result: RunResult) -> void:
	if result == null:
		return
	if result.is_puzzle:
		_title_label.text = "ГОЛОВОЛОМКА ПРОЙДЕНА!" if result.victory else "ГОЛОВОЛОМКА НЕ ПРОЙДЕНА"
	else:
		_title_label.text = "ПОБЕДА!" if result.victory else "ЦЕЛЬ НЕ НАБРАНА"
	_title_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_GREEN if result.victory else UiStyle.COLOR_PINK
	)
	var lines: Array[String] = []
	lines.append("ЭТАЖЕЙ ПРОЙДЕНО: %d" % result.floors_cleared)
	lines.append("ОЧКИ ЗА ЗАБЕГ: %s" % UiStyle.format_number(result.final_score))
	if result.ascension_level > 0:
		lines.append("СТАВКА: A%d" % result.ascension_level)
	if result.is_daily:
		lines.append("РЕЖИМ: ДЕЙЛИ-ЗАБЕГ %s" % result.daily_date)
		if not result.daily_modifier_id == &"":
			var daily_mod := GameModes.daily_modifier_by_id(result.daily_modifier_id)
			lines.append("МОДИФИКАТОР ДНЯ: %s" % str(daily_mod.get("title", result.daily_modifier_id)))
	if result.is_weekly:
		lines.append("РЕЖИМ: НЕДЕЛЬНОЕ ИСПЫТАНИЕ %s" % result.weekly_key)
	if result.is_puzzle:
		var puzzle := PuzzleCatalog.puzzle_by_id(result.puzzle_id)
		lines.append("РЕЖИМ: ГОЛОВОЛОМКА %s" % str(puzzle.get("title", result.puzzle_id)))
	if result.is_new_best_score:
		lines.append("НОВЫЙ ЛИЧНЫЙ РЕКОРД!")
	if result.leaderboard_rank > 0:
		lines.append("МЕСТО В РЕЙТИНГЕ: %d" % result.leaderboard_rank)
	lines.append("ЗОЛОТО ЗА ЗАБЕГ: %d" % result.final_gold)
	lines.append("ВАЛЮТА МАСТЕРСКОЙ: +%d" % result.meta_currency_gained)
	var starter := RunSetupCatalog.deck_by_id(result.deck_id)
	if starter != null:
		lines.append("СТАРТОВАЯ КОЛОДА: %s" % str(starter.get("title", "")))
	lines.append("СИД: %d" % result.run_seed)
	_body_label.text = "\n".join(lines)
	_run_seed = result.run_seed
	if _seed_label != null:
		_seed_label.text = "СИД ЗАБЕГА: %d" % _run_seed
	if _seed_copied_label != null:
		_seed_copied_label.text = ""
	if _copy_seed_button != null:
		_copy_seed_button.text = "КОПИРОВАТЬ СИД"
	_rebuild_collection_summary(result)
	_continue_endless_button.visible = result.victory and not result.is_puzzle
	visible = true
	_summary_scroll.scroll_vertical = 0


func _rebuild_collection_summary(result: RunResult) -> void:
	UiStyle.clear_children(_deck_flow)
	UiStyle.clear_children(_relic_flow)
	var final_deck_value: Variant = result.final_state.get("deck", [])
	var deck_order: Array[StringName] = []
	var deck_counts: Dictionary = {}
	if final_deck_value is Array:
		var final_deck: Array = final_deck_value
		for card_value in final_deck:
			var card_id := StringName(str(card_value))
			if card_id == &"":
				continue
			if not deck_counts.has(card_id):
				deck_order.append(card_id)
			deck_counts[card_id] = int(deck_counts.get(card_id, 0)) + 1
	_deck_header_label.text = "КОЛОДА (%d)" % deck_order.size()
	if deck_order.is_empty():
		_deck_flow.add_child(UiStyle.make_label("КАРТ НЕ БЫЛО", 13, UiStyle.COLOR_MUTED))
	for card_id in deck_order:
		var card := CardCatalog.get_card(card_id)
		if card == null:
			continue
		_deck_flow.add_child(_build_card_chip(card, int(deck_counts[card_id])))
	var final_relics_value: Variant = result.final_state.get("relic_ids", [])
	var relic_ids: Array[StringName] = []
	if final_relics_value is Array:
		var final_relics: Array = final_relics_value
		for relic_value in final_relics:
			var relic_id := StringName(str(relic_value))
			if relic_id != &"" and not relic_ids.has(relic_id):
				relic_ids.append(relic_id)
	_relic_header_label.text = "РЕЛИКВИИ (%d)" % relic_ids.size()
	if relic_ids.is_empty():
		_relic_flow.add_child(UiStyle.make_label("РЕЛИКВИЙ НЕ БЫЛО", 13, UiStyle.COLOR_MUTED))
	for relic_id in relic_ids:
		var relic := RelicEffects.get_relic(relic_id)
		if relic == null:
			continue
		_relic_flow.add_child(_build_relic_chip(relic))


func _build_card_chip(card: CardResource, count: int) -> PanelContainer:
	var accent := Color(0.66, 0.62, 0.86, 1.0)
	if card.color >= 0:
		accent = PieceVisual.color_for(card.color).lightened(0.24)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 7))
	chip.tooltip_text = card.description
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	chip.add_child(row)
	var icon := CardIcon.new().setup(card.color, 18.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label_text := card.display_name.to_upper()
	if count > 1:
		label_text += " x%d" % count
	row.add_child(UiStyle.make_label(label_text, 12, accent))
	return chip


func _build_relic_chip(relic: RelicResource) -> PanelContainer:
	var accent := UiStyle.relic_accent(relic, UiStyle.COLOR_CYAN)
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 7))
	chip.tooltip_text = relic.description
	chip.add_child(UiStyle.make_label(relic.display_name.to_upper(), 12, accent))
	return chip


func copy_seed() -> void:
	DisplayServer.clipboard_set(str(_run_seed))
	if _seed_copied_label != null:
		_seed_copied_label.text = "СКОПИРОВАНО"


func _on_copy_seed_pressed() -> void:
	copy_seed()


func hide_screen() -> void:
	visible = false


func _on_restart_pressed() -> void:
	restart_requested.emit()
