class_name CollectionScreen
extends CanvasLayer

signal closed

var _meta
var _summary_label: Label
var _content: VBoxContainer


func _ready() -> void:
	layer = 28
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
	panel.custom_minimum_size = Vector2(1060.0, 620.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 20))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)
	var title := UiStyle.make_label("КОЛЛЕКЦИЯ", 34, UiStyle.COLOR_YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_summary_label = UiStyle.make_label("", 14, UiStyle.COLOR_CYAN)
	_summary_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_summary_label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_content)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ (ESC)"
	close_button.custom_minimum_size = Vector2(200.0, 0.0)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	UiStyle.style_button(close_button, 20)
	close_button.pressed.connect(_on_close_pressed)
	box.add_child(close_button)


func show_collection(meta) -> void:
	if meta == null:
		return
	_meta = meta
	_rebuild()
	visible = true


func hide_screen() -> void:
	visible = false


func _rebuild() -> void:
	UiStyle.clear_children(_content)
	if _meta == null:
		return
	var seen_cards := 0
	for card in CardCatalog.all_cards():
		if bool(_meta.is_card_seen(card.id)):
			seen_cards += 1
	var relics := RelicEffects.all_relics()
	var seen_relics := 0
	for relic in relics:
		if bool(_meta.is_relic_seen(relic.id)):
			seen_relics += 1
	_summary_label.text = "КАРТЫ: %d / %d   РЕЛИКВИИ: %d / %d" % [
		seen_cards,
		CardCatalog.all_cards().size(),
		seen_relics,
		relics.size(),
	]
	for piece_type in GridManager.PIECE_TYPES:
		var cards: Array[CardResource] = []
		for card in CardCatalog.all_cards():
			if card.color == piece_type:
				cards.append(card)
		if cards.is_empty():
			continue
		var header_color := PieceVisual.color_for(piece_type).lightened(0.25)
		_content.add_child(UiStyle.make_label(
			"%s КАРТЫ" % RewardScreen._color_name(piece_type),
			20,
			header_color
		))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 6)
		_content.add_child(grid)
		for card in cards:
			grid.add_child(_build_card_tile(card))
	var rainbow_cards: Array[CardResource] = []
	for card in CardCatalog.all_cards():
		if card.color == CardResource.ANY_COLOR:
			rainbow_cards.append(card)
	if not rainbow_cards.is_empty():
		_content.add_child(UiStyle.make_label("РАДУЖНЫЕ КАРТЫ", 20, UiStyle.COLOR_WHITE))
		var rainbow_grid := GridContainer.new()
		rainbow_grid.columns = 2
		rainbow_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rainbow_grid.add_theme_constant_override("h_separation", 8)
		rainbow_grid.add_theme_constant_override("v_separation", 6)
		_content.add_child(rainbow_grid)
		for card in rainbow_cards:
			rainbow_grid.add_child(_build_card_tile(card))
	_content.add_child(UiStyle.make_label("РЕЛИКВИИ", 20, UiStyle.COLOR_CYAN))
	var relic_grid := GridContainer.new()
	relic_grid.columns = 2
	relic_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	relic_grid.add_theme_constant_override("h_separation", 8)
	relic_grid.add_theme_constant_override("v_separation", 6)
	_content.add_child(relic_grid)
	for relic in relics:
		relic_grid.add_child(_build_relic_tile(relic))


func _build_card_tile(card: CardResource) -> PanelContainer:
	var seen := bool(_meta.is_card_seen(card.id))
	var stats: Dictionary = _meta.card_stats(card.id)
	var usage := int(stats.get("usage", 0))
	var accent := Color(0.66, 0.62, 0.86, 1.0)
	if card.color >= 0:
		accent = PieceVisual.color_for(card.color).lightened(0.24)
	if not seen:
		accent = accent.lerp(Color(0.4, 0.37, 0.56, 1.0), 0.55)
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	tile.add_child(row)
	var icon := CardIcon.new().setup(card.color, 30.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not seen:
		icon.modulate = Color(0.7, 0.68, 0.85, 0.85)
	row.add_child(icon)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	info.add_child(name_row)
	var name_label := UiStyle.make_label(card.display_name.to_upper(), 15, accent)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	var status_text := "ВЫБОР: %d / ЗАБЕГОВ: %d / ПОБЕД: %d" % [
		int(stats.get("choices", 0)),
		usage,
		int(stats.get("wins", 0)),
	] if seen else "НЕ ВСТРЕЧАЛАСЬ"
	var status_label := UiStyle.make_label(status_text, 11, UiStyle.COLOR_MUTED)
	status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(status_label)
	var badges := Hud._card_badges(card)
	if not badges.is_empty():
		info.add_child(UiStyle.make_label(badges, 11, UiStyle.COLOR_CYAN))
	var description := UiStyle.make_label(card.description, 12, UiStyle.COLOR_WHITE)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not seen:
		description.add_theme_color_override("font_color", UiStyle.COLOR_MUTED)
	info.add_child(description)
	return tile


func _build_relic_tile(relic: RelicResource) -> PanelContainer:
	var seen := bool(_meta.is_relic_seen(relic.id))
	var stats: Dictionary = _meta.relic_stats(relic.id)
	var usage := int(stats.get("usage", 0))
	var accent := UiStyle.COLOR_CYAN
	if not seen:
		accent = accent.lerp(Color(0.4, 0.37, 0.56, 1.0), 0.55)
	var tile := PanelContainer.new()
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 8))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	tile.add_child(info)
	var name_row := HBoxContainer.new()
	info.add_child(name_row)
	var name_label := UiStyle.make_label(relic.display_name.to_upper(), 14, accent)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_label)
	var status_text := "ВЫБОР: %d / ЗАБЕГОВ: %d / ПОБЕД: %d" % [
		int(stats.get("choices", 0)),
		usage,
		int(stats.get("wins", 0)),
	] if seen else "НЕ ВСТРЕЧАЛАСЬ"
	name_row.add_child(UiStyle.make_label(status_text, 11, UiStyle.COLOR_MUTED))
	var description := UiStyle.make_label(relic.description, 12, UiStyle.COLOR_WHITE)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not seen:
		description.add_theme_color_override("font_color", UiStyle.COLOR_MUTED)
	info.add_child(description)
	return tile


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
