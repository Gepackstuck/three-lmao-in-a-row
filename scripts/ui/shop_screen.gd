class_name ShopScreen
extends CanvasLayer

signal buy_requested(offer_index: int)
signal reroll_requested
signal continue_requested
signal card_remove_requested(card_id: StringName)
signal card_merge_requested(card_id: StringName)

const REROLL_COST := 5

var _panel: PanelContainer
var _title_label: Label
var _gold_label: Label
var _deck_summary_label: Label
var _offers_row: HBoxContainer
var _cleanup_scroll: ScrollContainer
var _cleanup_box: VBoxContainer
var _cleanup_button: Button
var _cleanup_mode := false
var _cleanup_entries: Array[Dictionary] = []
var _reroll_button: Button
var _continue_button: Button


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
	margin.add_theme_constant_override("margin_left", 50)
	margin.add_theme_constant_override("margin_right", 50)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(980.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_CYAN, 20, 20))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	box.add_child(top_row)
	_title_label = UiStyle.make_label("МАГАЗИН", 30, UiStyle.COLOR_CYAN)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_title_label)
	_gold_label = UiStyle.make_label("ЗОЛОТО: 0", 24, UiStyle.COLOR_YELLOW)
	_gold_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_gold_label)
	_deck_summary_label = UiStyle.make_label("", 13, UiStyle.COLOR_MUTED)
	_deck_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_deck_summary_label)
	_offers_row = HBoxContainer.new()
	_offers_row.add_theme_constant_override("separation", 14)
	box.add_child(_offers_row)
	_cleanup_scroll = ScrollContainer.new()
	_cleanup_scroll.custom_minimum_size = Vector2(0.0, 290.0)
	_cleanup_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cleanup_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cleanup_scroll.visible = false
	box.add_child(_cleanup_scroll)
	_cleanup_box = VBoxContainer.new()
	_cleanup_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cleanup_box.add_theme_constant_override("separation", 6)
	_cleanup_scroll.add_child(_cleanup_box)
	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 10)
	box.add_child(buttons_row)
	_reroll_button = Button.new()
	_reroll_button.text = "ОБНОВИТЬ ТОВАРЫ (%d)" % REROLL_COST
	UiStyle.style_secondary_button(_reroll_button, 18)
	_reroll_button.pressed.connect(_on_reroll_pressed)
	buttons_row.add_child(_reroll_button)
	_cleanup_button = Button.new()
	_cleanup_button.text = "ОЧИСТКА КОЛОДЫ"
	_cleanup_button.tooltip_text = "Убрать ненужную карту или слить две одинаковые в усиленную"
	UiStyle.style_secondary_button(_cleanup_button, 16)
	_cleanup_button.pressed.connect(_on_cleanup_pressed)
	buttons_row.add_child(_cleanup_button)
	_continue_button = Button.new()
	_continue_button.text = "ВЫБРАТЬ ДВЕРЬ"
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continue_button.custom_minimum_size = Vector2(0.0, 46.0)
	UiStyle.style_button(_continue_button, 22)
	_continue_button.pressed.connect(_on_continue_pressed)
	buttons_row.add_child(_continue_button)


func show_shop(
	offers: Array[Dictionary],
	gold: int,
	can_reroll: bool,
	deck_summary_text: String,
	reroll_cost: int = REROLL_COST,
	cleanup_entries: Array[Dictionary] = []
) -> void:
	_gold_label.text = "ЗОЛОТО: %d" % gold
	_deck_summary_label.text = deck_summary_text
	_cleanup_entries = cleanup_entries
	if reroll_cost <= 0:
		_reroll_button.text = "ОБНОВИТЬ ТОВАРЫ БЕСПЛАТНО"
	else:
		_reroll_button.text = "ОБНОВИТЬ ТОВАРЫ (%d)" % reroll_cost
	_reroll_button.disabled = not can_reroll
	_cleanup_button.disabled = _cleanup_entries.is_empty()
	if _cleanup_entries.is_empty():
		_cleanup_mode = false
	UiStyle.clear_children(_offers_row)
	for index in offers.size():
		_offers_row.add_child(_build_offer_card(offers[index], index))
	if offers.is_empty():
		_offers_row.add_child(UiStyle.make_label("ТОВАРЫ ЗАКОНЧИЛИСЬ", 20, UiStyle.COLOR_MUTED))
	_render_cleanup()
	_apply_cleanup_mode()
	visible = true
	UiStyle.play_panel_intro(_panel)


func _render_cleanup() -> void:
	UiStyle.clear_children(_cleanup_box)
	if _cleanup_entries.is_empty():
		_cleanup_box.add_child(UiStyle.make_label("ОЧИЩАТЬ НЕЧЕГО", 18, UiStyle.COLOR_MUTED))
		return
	for entry in _cleanup_entries:
		_cleanup_box.add_child(_build_cleanup_row(entry))


func _build_cleanup_row(entry: Dictionary) -> PanelContainer:
	var card_id := StringName(str(entry.get("card_id", "")))
	var piece_color := int(entry.get("color", -1))
	var accent := Color(0.66, 0.62, 0.86, 1.0)
	if piece_color >= 0:
		accent = PieceVisual.color_for(piece_color).lightened(0.24)
	var row_panel := PanelContainer.new()
	row_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row_panel.add_child(row)
	row.add_child(CardIcon.new().setup(piece_color, 24.0))
	var name_label := UiStyle.make_label(
		"%s x%d" % [str(entry.get("name", "")).to_upper(), int(entry.get("count", 1))],
		15,
		accent
	)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var remove_button := Button.new()
	remove_button.text = "УБРАТЬ %d" % int(entry.get("remove_price", 0))
	UiStyle.style_secondary_button(remove_button, 13)
	remove_button.disabled = not bool(entry.get("can_remove", false))
	remove_button.pressed.connect(func() -> void: card_remove_requested.emit(card_id))
	row.add_child(remove_button)
	if bool(entry.get("can_merge", false)):
		var merge_button := Button.new()
		merge_button.text = "СЛИТЬ %d" % int(entry.get("merge_price", 0))
		UiStyle.style_button(merge_button, 13, UiStyle.COLOR_CYAN)
		merge_button.pressed.connect(func() -> void: card_merge_requested.emit(card_id))
		row.add_child(merge_button)
	return row_panel


func _apply_cleanup_mode() -> void:
	if _offers_row != null:
		_offers_row.visible = not _cleanup_mode
	if _cleanup_scroll != null:
		_cleanup_scroll.visible = _cleanup_mode
	if _cleanup_button != null:
		_cleanup_button.text = "К ТОВАРАМ" if _cleanup_mode else "ОЧИСТКА КОЛОДЫ"


func _on_cleanup_pressed() -> void:
	if _cleanup_entries.is_empty():
		return
	_cleanup_mode = not _cleanup_mode
	_apply_cleanup_mode()


func _build_offer_card(entry: Dictionary, index: int) -> PanelContainer:
	var accent: Color = entry.get("accent", UiStyle.COLOR_YELLOW)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0.0, 290.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 14))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	box.add_child(top_row)
	var icon_color := int(entry.get("icon_color", -1))
	top_row.add_child(CardIcon.new().setup(icon_color, 44.0))
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	top_row.add_child(title_box)
	title_box.add_child(UiStyle.make_label(str(entry.get("kind", "")), 13, accent.lightened(0.2)))
	var name_color := accent.lightened(0.2)
	if icon_color >= 0:
		name_color = PieceVisual.color_for(icon_color).lightened(0.28)
	var name_label := UiStyle.make_label(str(entry.get("name", "")).to_upper(), 21, name_color)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(name_label)
	box.add_child(UiStyle.make_label("ЦЕНА: %d" % int(entry.get("price", 0)), 13, UiStyle.COLOR_YELLOW))
	var badges := str(entry.get("badges", ""))
	if not badges.is_empty():
		box.add_child(UiStyle.make_label(badges, 15, UiStyle.COLOR_CYAN))
	var synergy := str(entry.get("synergy", ""))
	if not synergy.is_empty():
		var synergy_color := UiStyle.COLOR_YELLOW if synergy.contains("ОСНОВНОЙ ЦВЕТ") \
			or synergy.contains("УСИЛИВАЕТ") else UiStyle.COLOR_CYAN
		var synergy_label := UiStyle.make_label(synergy, 11, synergy_color)
		synergy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(synergy_label)
	var description := UiStyle.make_label(str(entry.get("description", "")), 13, UiStyle.COLOR_MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(description)
	var impact := str(entry.get("impact", ""))
	if not impact.is_empty():
		var impact_label := UiStyle.make_label(impact, 12, UiStyle.COLOR_GREEN)
		impact_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(impact_label)
	var price := int(entry.get("price", 0))
	var buy_button := Button.new()
	buy_button.text = "КУПИТЬ %d" % price
	UiStyle.style_button(buy_button, 19)
	buy_button.disabled = not bool(entry.get("can_buy", false))
	buy_button.pressed.connect(func() -> void: buy_requested.emit(index))
	box.add_child(buy_button)
	var fx := CardHoverFx.new()
	panel.add_child(fx)
	fx.setup(panel, accent, bool(entry.get("foil", false)), float(index) * 0.06)
	return panel


func hide_screen() -> void:
	visible = false


func _on_reroll_pressed() -> void:
	reroll_requested.emit()


func _on_continue_pressed() -> void:
	continue_requested.emit()
