class_name ShopScreen
extends CanvasLayer

signal buy_requested(offer_index: int)
signal reroll_requested
signal continue_requested
signal card_remove_requested(card_id: StringName)
signal card_merge_requested(card_id: StringName)
signal card_sell_requested(card_index: int)
signal card_move_requested(from_index: int, to_index: int)
signal offer_pin_requested(offer_index: int)

const REROLL_COST := 5

var _panel: PanelContainer
var _title_label: Label
var _gold_label: Label
var _slots_label: Label
var _deck_summary_label: RichTextLabel
var _offers_row: HBoxContainer
var _deck_row: HBoxContainer
var _deck_scroll: ScrollContainer
var _deck_header_label: Label
var _deck_pips: HBoxContainer
var _run_score_label: Label
var _free_slots_label: Label
var _cleanup_scroll: ScrollContainer
var _cleanup_box: VBoxContainer
var _cleanup_entries: Array[Dictionary] = []
var _deck_entries: Array[Dictionary] = []
var _deck_limit := RunState.MAX_DECK_SIZE
var _reroll_button: Button
var _continue_button: Button
var _offers_header_label: Label
var _hint_label: RichTextLabel


func _ready() -> void:
	layer = 20
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(UiStyle.make_dim_rect())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(1160.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 18, 12))
	center.add_child(_panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	_panel.add_child(layout)
	layout.add_child(columns)
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size = Vector2(226.0, 0.0)
	sidebar.add_theme_constant_override("separation", 5)
	columns.add_child(sidebar)
	var sign_panel := PanelContainer.new()
	sign_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 8))
	sidebar.add_child(sign_panel)
	var sign_box := VBoxContainer.new()
	sign_box.add_theme_constant_override("separation", 0)
	sign_panel.add_child(sign_box)
	_title_label = UiStyle.make_label("МАГАЗИН", 30, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_box.add_child(_title_label)
	var sign_sub := UiStyle.make_label("УЛУЧШИ КОЛОДУ!", 11, UiStyle.COLOR_MUTED)
	sign_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_box.add_child(sign_sub)
	var gold_panel := PanelContainer.new()
	gold_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 8))
	sidebar.add_child(gold_panel)
	_gold_label = UiStyle.make_label("ЗОЛОТО: 0", 22, UiStyle.COLOR_YELLOW)
	_gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold_panel.add_child(_gold_label)
	var deck_panel := PanelContainer.new()
	deck_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 8))
	sidebar.add_child(deck_panel)
	var deck_box := VBoxContainer.new()
	deck_box.add_theme_constant_override("separation", 3)
	deck_panel.add_child(deck_box)
	_slots_label = UiStyle.make_label("КОЛОДА: 0 / %d" % _deck_limit, 15, UiStyle.COLOR_CYAN)
	_slots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_box.add_child(_slots_label)
	_deck_summary_label = ColorText.make_label("", 11, UiStyle.COLOR_MUTED)
	_deck_summary_label.custom_minimum_size = Vector2(190.0, 0.0)
	_deck_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	deck_box.add_child(_deck_summary_label)
	var hint_panel := PanelContainer.new()
	hint_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_PINK, 8))
	sidebar.add_child(hint_panel)
	_hint_label = ColorText.make_label(
		"СЛОТЫ КАРТ ОГРАНИЧЕНЫ\nПОКУПАЙ, ПРОДАВАЙ И МЕНЯЙ ПОРЯДОК КАРТ, ЧТОБЫ СОБРАТЬ БИЛД",
		10,
		UiStyle.COLOR_MUTED
	)
	_hint_label.custom_minimum_size = Vector2(190.0, 0.0)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_panel.add_child(_hint_label)
	var sidebar_spacer := Control.new()
	sidebar_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(sidebar_spacer)
	_reroll_button = Button.new()
	_reroll_button.text = "ПЕРЕКРУТИТЬ (%d)" % REROLL_COST
	_reroll_button.custom_minimum_size = Vector2(0.0, 44.0)
	UiStyle.style_secondary_button(_reroll_button, 15)
	_reroll_button.pressed.connect(_on_reroll_pressed)

	_continue_button = Button.new()
	_continue_button.text = "СЛЕДУЮЩИЙ ЭТАЖ"
	_continue_button.custom_minimum_size = Vector2(0.0, 50.0)
	UiStyle.style_button(_continue_button, 20, UiStyle.COLOR_YELLOW)
	_continue_button.pressed.connect(_on_continue_pressed)

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 6)
	columns.add_child(main)
	_offers_header_label = UiStyle.make_label("ТОВАРЫ: КАРТЫ, РЕЛИКВИИ И УЛУЧШЕНИЯ", 14, UiStyle.COLOR_CYAN)
	main.add_child(_offers_header_label)
	_offers_row = HBoxContainer.new()
	_offers_row.custom_minimum_size.y = 292.0
	_offers_row.add_theme_constant_override("separation", 10)
	_offers_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(_offers_row)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.58, 0.86, 1.0, 0.22)
	main.add_child(divider)
	var deck_header_row := HBoxContainer.new()
	deck_header_row.add_theme_constant_override("separation", 8)
	main.add_child(deck_header_row)
	_deck_header_label = UiStyle.make_label("КОЛОДА (0 / %d)" % _deck_limit, 15, UiStyle.COLOR_YELLOW)
	_deck_header_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_header_row.add_child(_deck_header_label)
	_deck_pips = HBoxContainer.new()
	_deck_pips.add_theme_constant_override("separation", 4)
	_deck_pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_header_row.add_child(_deck_pips)
	_run_score_label = UiStyle.make_label("ОЧКИ ЗАБЕГА: 0", 12, UiStyle.COLOR_YELLOW)
	_run_score_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_header_row.add_child(_run_score_label)
	_free_slots_label = UiStyle.make_label("СВОБОДНО СЛОТОВ: %d" % _deck_limit, 12, UiStyle.COLOR_GREEN)
	_free_slots_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_header_row.add_child(_free_slots_label)
	var deck_hint := UiStyle.make_label("НАВЕДИ: ЭФФЕКТ / НАЖМИ: ЗАКРЕПИТЬ", 10, UiStyle.COLOR_MUTED)
	deck_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	deck_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	deck_hint.clip_text = true
	deck_header_row.add_child(deck_hint)
	_deck_scroll = ScrollContainer.new()
	_deck_scroll.custom_minimum_size = Vector2(0.0, 224.0)
	_deck_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main.add_child(_deck_scroll)
	_deck_row = HBoxContainer.new()
	_deck_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_row.add_theme_constant_override("separation", 4)
	_deck_scroll.add_child(_deck_row)
	_cleanup_scroll = ScrollContainer.new()
	_cleanup_scroll.visible = false
	_cleanup_scroll.custom_minimum_size = Vector2(0.0, 0.0)
	_cleanup_box = VBoxContainer.new()
	_cleanup_scroll.add_child(_cleanup_box)
	main.add_child(_cleanup_scroll)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	layout.add_child(footer)
	_reroll_button.custom_minimum_size = Vector2(304, 42)
	footer.add_child(_reroll_button)
	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)
	_continue_button.custom_minimum_size = Vector2(304, 42)
	UiStyle.style_button(_continue_button, 18, UiStyle.COLOR_YELLOW)
	footer.add_child(_continue_button)
	UiStyle.attach_viewport_fit(_panel, 10.0)


func show_shop(
	offers: Array[Dictionary],
	gold: int,
	can_reroll: bool,
	deck_summary_text: String,
	reroll_cost: int = REROLL_COST,
	cleanup_entries: Array[Dictionary] = [],
	deck_entries: Array[Dictionary] = [],
	deck_limit: int = RunState.MAX_DECK_SIZE,
	header_title: String = "МАГАЗИН",
	continue_text: String = "СЛЕДУЮЩИЙ ЭТАЖ",
	run_score: int = 0
) -> void:
	var first_open := not visible
	_deck_limit = deck_limit
	var free_slots := maxi(_deck_limit - deck_entries.size(), 0)
	_title_label.text = header_title
	_continue_button.text = continue_text
	_gold_label.text = "ЗОЛОТО: %d" % gold
	_slots_label.text = "КАРТЫ: %d / %d" % [deck_entries.size(), _deck_limit]
	_slots_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_PINK if free_slots <= 0 else UiStyle.COLOR_CYAN
	)
	_deck_header_label.text = "КОЛОДА (%d / %d)" % [deck_entries.size(), _deck_limit]
	_run_score_label.text = "ОЧКИ ЗАБЕГА: " + UiStyle.format_number(run_score)
	_free_slots_label.text = "СВОБОДНО СЛОТОВ: %d" % free_slots
	_free_slots_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_GREEN if free_slots > 0 else UiStyle.COLOR_PINK
	)
	_render_deck_pips(deck_entries)
	if deck_entries.size() >= _deck_limit:
		ColorText.set_plain_text(
			_hint_label,
			"СЛОТЫ КАРТ ЗАНЯТЫ (%d/%d)\nСВОБОДНО СЛОТОВ: 0\nНОВЫЕ КАРТЫ КУПИТЬ НЕЛЬЗЯ\nРЕЛИКВИИ И УЛУЧШЕНИЯ ДОСТУПНЫ" % [deck_entries.size(), _deck_limit]
		)
	else:
		ColorText.set_plain_text(
			_hint_label,
			"СЛОТЫ КАРТ: %d/%d\nСВОБОДНО СЛОТОВ: %d\nКАРТЫ ЗАНИМАЮТ СЛОТ, РЕЛИКВИИ - НЕТ" % [deck_entries.size(), _deck_limit, free_slots]
		)
	ColorText.set_plain_text(_deck_summary_label, deck_summary_text)
	_cleanup_entries = cleanup_entries
	_deck_entries = deck_entries
	if reroll_cost <= 0:
		_reroll_button.text = "ПЕРЕКРУТИТЬ БЕСПЛАТНО"
	else:
		_reroll_button.text = "ПЕРЕКРУТИТЬ (%d)" % reroll_cost
	_reroll_button.disabled = not can_reroll
	UiStyle.clear_children(_offers_row)
	for index in offers.size():
		_offers_row.add_child(_build_offer_card(offers[index], index))
	if offers.is_empty():
		_offers_row.add_child(UiStyle.make_label("ТОВАРЫ РАСКУПЛЕНЫ", 19, UiStyle.COLOR_MUTED))
	_render_deck_cards()
	visible = true
	UiStyle.apply_viewport_fit(_panel)
	if first_open:
		UiStyle.play_panel_intro(_panel)


func _render_deck_pips(deck_entries: Array[Dictionary]) -> void:
	UiStyle.clear_children(_deck_pips)
	var color_counts: Dictionary = {}
	for entry in deck_entries:
		var color := int(entry.get("color", -1))
		if color < 0:
			continue
		color_counts[color] = int(color_counts.get(color, 0)) + 1
	for piece_type in GridManager.PIECE_TYPES:
		if not color_counts.has(piece_type):
			continue
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(11.0, 11.0)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.tooltip_text = "КАРТ ЭТОГО ЦВЕТА: %d" % int(color_counts[piece_type])
		var pip_style := StyleBoxFlat.new()
		pip_style.bg_color = PieceVisual.color_for(piece_type)
		pip_style.corner_radius_top_left = 6
		pip_style.corner_radius_top_right = 6
		pip_style.corner_radius_bottom_right = 6
		pip_style.corner_radius_bottom_left = 6
		pip.add_theme_stylebox_override("panel", pip_style)
		_deck_pips.add_child(pip)


func _render_deck_cards() -> void:
	UiStyle.clear_children(_deck_row)
	for entry in _deck_entries:
		_deck_row.add_child(_build_deck_card(entry))
	for index in range(_deck_entries.size(), _deck_limit):
		_deck_row.add_child(_build_empty_deck_slot(index))


func _build_empty_deck_slot(index: int) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(132.0, 178.0)
	var style := UiStyle.make_panel_style(Color(0.45, 0.42, 0.64, 0.5), 8, 6)
	style.bg_color = Color(0.06, 0.055, 0.12, 0.4)
	style.shadow_size = 0
	style.shadow_offset = Vector2.ZERO
	slot.add_theme_stylebox_override("panel", style)
	var label := UiStyle.make_label("СЛОТ %d\n\nСВОБОДЕН" % (index + 1), 11, Color(0.5, 0.48, 0.66, 1.0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot.add_child(label)
	return slot


func _build_deck_card(entry: Dictionary) -> CardView:
	var index := int(entry.get("index", 0))
	var card_id := StringName(str(entry.get("card_id", &"")))
	var card := CardCatalog.get_card(card_id)
	var piece_color := int(entry.get("color", -1))
	var accent: Color = entry.get("accent", UiStyle.COLOR_CYAN)
	var tier := 0
	var effect_type: StringName = &""
	if card != null:
		tier = card.tier
		effect_type = card.effect_type
	var actions: Array = []
	var sell_price := int(entry.get("sell_price", 1))
	actions.append({
		"text": "ПРОДАТЬ +%d" % sell_price,
		"accent": UiStyle.COLOR_YELLOW,
		"font_size": 10,
		"padding_x": 5.0,
		"padding_y": 4.0,
		"disabled": not bool(entry.get("can_sell", true)),
		"callback": Callable(self, "_on_sell_pressed").bind(index),
	})
	var merge_entry := _cleanup_entry_for(card_id)
	if not merge_entry.is_empty() and bool(merge_entry.get("mergeable", false)):
		actions.append({
			"text": "СЛИТЬ %d" % int(merge_entry.get("merge_price", 0)),
			"accent": UiStyle.COLOR_CYAN,
			"font_size": 10,
			"padding_x": 5.0,
			"padding_y": 4.0,
			"disabled": not bool(merge_entry.get("can_merge", false)),
			"callback": Callable(self, "_on_merge_pressed").bind(card_id),
		})
	var view := CardView.new()
	view.setup({
		"compact": true,
		"width": 132.0,
		"height": 178.0,
		"drag_index": index,
		"drag_group": "shop_deck",
		"kind": "КАРТА",
		"title": str(entry.get("name", "")),
		"card_id": card_id,
		"icon_color": piece_color,
		"tier": tier,
		"effect_type": String(effect_type),
		"accent": accent,
		"name_color": entry.get("name_color", accent.lightened(0.25)),
		"badges": str(entry.get("badges", "")),
		"description": str(entry.get("description", "")),
		"art_height": 78.0,
		"actions": actions,
	})
	view.reorder_requested.connect(_on_move_pressed)
	return view


func _cleanup_entry_for(card_id: StringName) -> Dictionary:
	for entry in _cleanup_entries:
		if StringName(str(entry.get("card_id", ""))) == card_id:
			return entry
	return {}


func _build_offer_card(entry: Dictionary, index: int) -> CardView:
	var accent: Color = entry.get("accent", UiStyle.COLOR_YELLOW)
	var icon_color := int(entry.get("icon_color", -1))
	var card_id := StringName(str(entry.get("card_id", "")))
	var tier := int(entry.get("tier", 0))
	var effect_type := StringName(str(entry.get("effect_type", "")))
	var price := int(entry.get("price", 0))
	var can_buy := bool(entry.get("can_buy", false))
	var button_text := str(entry.get("buy_text", ""))
	if button_text.is_empty():
		button_text = "КУПИТЬ %d" % price
	var actions: Array = [
		{
			"text": button_text,
			"accent": UiStyle.COLOR_YELLOW,
			"font_size": 17,
			"disabled": not can_buy,
			"callback": Callable(self, "_on_buy_pressed").bind(index),
		},
	]
	var pinned := bool(entry.get("pinned", false))
	var can_pin := bool(entry.get("can_pin", true))
	var pin_text := str(entry.get("pin_text", "ОТКРЕПИТЬ" if pinned else "ЗАКРЕПИТЬ"))
	var top_actions: Array = [
		{
			"text": pin_text,
			"secondary": true,
			"font_size": 10,
			"padding_x": 6.0,
			"padding_y": 4.0,
			"disabled": not can_pin,
			"tooltip": "Закреплённый товар останется в магазине на следующий этаж" if pinned else "Оставить товар в магазине на следующий этаж",
			"callback": Callable(self, "_on_pin_pressed").bind(index),
		},
	]
	var synergy := str(entry.get("synergy", ""))
	var synergy_color := UiStyle.COLOR_CYAN
	if synergy.contains("ОСНОВНОЙ ЦВЕТ") or synergy.contains("УСИЛИВАЕТ"):
		synergy_color = UiStyle.COLOR_YELLOW
	var view := CardView.new()
	view.setup({
		"width": 208.0,
		"height": 286.0,
		"kind": str(entry.get("kind", "ТОВАР")),
		"title": str(entry.get("name", "")),
		"card_id": entry.get("art_id", card_id if card_id != &"" else StringName(str(entry.get("name", "")))),
		"icon_color": icon_color,
		"tier": tier,
		"effect_type": String(effect_type),
		"accent": accent,
		"name_color": entry.get("name_color", accent.lightened(0.24)),
		"badges": str(entry.get("badges", "")),
		"description": str(entry.get("description", "")),
		"synergy": synergy,
		"synergy_color": synergy_color,
		"impact": str(entry.get("impact", "")),
		"price": price,
		"hide_price": true,
		"foil": bool(entry.get("foil", false)),
		"intro_delay": float(index) * 0.06,
		"top_actions": top_actions,
		"actions": actions,
	})
	return view


func hide_screen() -> void:
	visible = false


func _on_reroll_pressed() -> void:
	reroll_requested.emit()


func _on_continue_pressed() -> void:
	continue_requested.emit()


func _on_buy_pressed(index: int) -> void:
	buy_requested.emit(index)


func _on_pin_pressed(index: int) -> void:
	offer_pin_requested.emit(index)


func _on_sell_pressed(index: int) -> void:
	card_sell_requested.emit(index)


func _on_merge_pressed(card_id: StringName) -> void:
	card_merge_requested.emit(card_id)


func _on_move_pressed(from_index: int, to_index: int) -> void:
	card_move_requested.emit(from_index, to_index)
