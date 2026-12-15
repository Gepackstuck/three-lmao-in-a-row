class_name LeaderboardScreen
extends CanvasLayer

signal closed

const TAB_FILTERS: Array[String] = ["all", "daily", "wins"]
const TAB_LABELS := {
	"all": "ВСЕ",
	"daily": "ДЕЙЛИ",
	"wins": "ПОБЕДЫ",
}

var _meta
var _filter := "all"
var _today_key := ""
var _summary_label: Label
var _subtitle_label: Label
var _tabs_row: HBoxContainer
var _list_box: VBoxContainer
var _list_scroll: ScrollContainer
var _footer_label: Label


func _ready() -> void:
	layer = 27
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
	panel.custom_minimum_size = Vector2(1060.0, 600.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 16))
	center.add_child(panel)
	UiStyle.attach_viewport_fit(panel, 14.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)
	var title := UiStyle.make_label("РЕЙТИНГ ЗАБЕГОВ", 34, UiStyle.COLOR_YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_summary_label = UiStyle.make_label("ЛУЧШИЙ РЕЗУЛЬТАТ: 0", 21, UiStyle.COLOR_CYAN)
	_summary_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(_summary_label)
	_subtitle_label = UiStyle.make_label("", 13, UiStyle.COLOR_MUTED)
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_subtitle_label)
	_tabs_row = HBoxContainer.new()
	_tabs_row.add_theme_constant_override("separation", 8)
	box.add_child(_tabs_row)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 10)
	columns.add_child(_make_column_label("МЕСТО", 62.0))
	columns.add_child(_make_column_label("ОЧКИ", 124.0))
	columns.add_child(_make_column_label("ЭТАЖ", 72.0))
	columns.add_child(_make_column_label("РЕЖИМ", 156.0))
	var build_header := _make_column_label("КОЛОДА / РЕЛИКВИИ", 200.0)
	build_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(build_header)
	columns.add_child(_make_column_label("КОГДА", 108.0))
	box.add_child(columns)
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_list_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 5)
	_list_scroll.add_child(_list_box)
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 12)
	box.add_child(footer_row)
	_footer_label = UiStyle.make_label("", 13, UiStyle.COLOR_MUTED)
	_footer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer_row.add_child(_footer_label)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ (ESC)"
	close_button.custom_minimum_size = Vector2(190.0, 0.0)
	UiStyle.style_button(close_button, 20)
	close_button.pressed.connect(_on_close_pressed)
	footer_row.add_child(close_button)


func show_leaderboard(meta) -> void:
	if meta == null:
		return
	_meta = meta
	_filter = "all"
	_today_key = str(meta.get_daily_date_key())
	_summary_label.text = "ЛУЧШИЙ РЕЗУЛЬТАТ: %s" % UiStyle.format_number(int(meta.best_run_score))
	_subtitle_label.text = "ЛОКАЛЬНЫЙ РЕЙТИНГ ЗАВЕРШЁННЫХ ЗАБЕГОВ / ПОБЕД: %d / ЛУЧШАЯ СЕРИЯ ПОБЕД: %d / ЛУЧШАЯ ДЕЙЛИ-СЕРИЯ: %d" % [
		int(meta.wins),
		int(meta.best_win_streak),
		int(meta.best_daily_streak),
	]
	_footer_label.text = "РЕЙТИНГ ХРАНИТСЯ ЛОКАЛЬНО. СЫГРАЙ ЗАБЕГ, ЧТОБЫ ПОДНЯТЬСЯ ВЫШЕ."
	_refresh()
	visible = true
	_list_scroll.scroll_vertical = 0


func hide_screen() -> void:
	visible = false


func _refresh() -> void:
	if _meta == null:
		return
	_rebuild_tabs()
	UiStyle.clear_children(_list_box)
	var entries: Array[Dictionary] = _meta.get_leaderboard(_filter)
	if entries.is_empty():
		var empty_text := "ПОКА НЕТ ЗАВЕРШЁННЫХ ЗАБЕГОВ - СЫГРАЙ ПЕРВЫЙ!"
		if _filter == "daily":
			empty_text = "ДЕЙЛИ-ЗАБЕГОВ ПОКА НЕТ - НАЧНИ СЕГОДНЯШНИЙ!"
		elif _filter == "wins":
			empty_text = "ПОБЕД ПОКА НЕТ - СОБЕРИ СИЛЬНУЮ КОЛОДУ И ПРОЙДИ ВСЕ 12 ЭТАЖЕЙ!"
		var empty_label := UiStyle.make_label(empty_text, 19, UiStyle.COLOR_MUTED)
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_label.custom_minimum_size = Vector2(0.0, 220.0)
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_list_box.add_child(empty_label)
		return
	var rank := 0
	for entry in entries:
		rank += 1
		_list_box.add_child(_build_row(rank, entry))
		if rank >= 50:
			break


func _rebuild_tabs() -> void:
	UiStyle.clear_children(_tabs_row)
	if _meta == null:
		return
	for filter_name in TAB_FILTERS:
		var count := int(_meta.get_leaderboard(filter_name).size())
		var tab := Button.new()
		tab.text = "%s (%d)" % [str(TAB_LABELS.get(filter_name, filter_name)), count]
		tab.custom_minimum_size = Vector2(150.0, 40.0)
		if filter_name == _filter:
			UiStyle.style_button(tab, 18, UiStyle.COLOR_YELLOW)
		else:
			UiStyle.style_secondary_button(tab, 18)
		tab.pressed.connect(_on_tab_pressed.bind(filter_name))
		_tabs_row.add_child(tab)


func _on_tab_pressed(filter_name: String) -> void:
	_filter = filter_name
	_refresh()
	_list_scroll.scroll_vertical = 0


func _build_row(rank: int, entry: Dictionary) -> PanelContainer:
	var accent := Color(0.66, 0.62, 0.86, 1.0)
	if rank == 1:
		accent = UiStyle.COLOR_YELLOW
	elif rank <= 3:
		accent = UiStyle.COLOR_CYAN
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(accent, 8))
	panel.custom_minimum_size = Vector2(0.0, 48.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var rank_label := UiStyle.make_label(str(rank), 24, accent)
	rank_label.custom_minimum_size = Vector2(62.0, 0.0)
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(rank_label)
	var score_label := UiStyle.make_label(UiStyle.format_number(int(entry.get("score", 0))), 22, accent)
	score_label.custom_minimum_size = Vector2(124.0, 0.0)
	score_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(score_label)
	var floor_label := UiStyle.make_label("%d/12" % int(entry.get("floors", 0)), 17, UiStyle.COLOR_WHITE)
	floor_label.custom_minimum_size = Vector2(72.0, 0.0)
	floor_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(floor_label)
	var mode_text := "ЗАБЕГ"
	var mode_color := UiStyle.COLOR_MUTED
	if bool(entry.get("puzzle", false)):
		mode_text = "ГОЛОВОЛОМКА"
		mode_color = UiStyle.COLOR_CYAN
	elif bool(entry.get("weekly", false)):
		mode_text = "НЕДЕЛЯ"
		mode_color = UiStyle.COLOR_YELLOW
	elif bool(entry.get("daily", false)):
		mode_text = "ДЕЙЛИ"
		mode_color = UiStyle.COLOR_PINK
		if str(entry.get("daily_date", "")) == _today_key:
			mode_text = "ДЕЙЛИ СЕГОДНЯ"
	elif bool(entry.get("victory", false)):
		mode_text = "ПОБЕДА"
		mode_color = UiStyle.COLOR_GREEN
	var ascension := int(entry.get("ascension", 0))
	if ascension > 0:
		mode_text += " A%d" % ascension
	var mode_label := UiStyle.make_label(mode_text, 15, mode_color)
	mode_label.custom_minimum_size = Vector2(156.0, 0.0)
	mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_label.clip_text = true
	row.add_child(mode_label)
	var build_label := UiStyle.make_label(_build_summary(entry), 13, UiStyle.COLOR_MUTED)
	build_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	build_label.clip_text = true
	build_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	build_label.tooltip_text = _build_tooltip(entry)
	row.add_child(build_label)
	var time_label := UiStyle.make_label(str(entry.get("time", "")), 12, UiStyle.COLOR_MUTED)
	time_label.custom_minimum_size = Vector2(108.0, 0.0)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(time_label)
	return panel


func _build_summary(entry: Dictionary) -> String:
	var deck := _strings(entry.get("deck", []))
	var relics := _strings(entry.get("relics", []))
	var relic_names: Array[String] = []
	for relic_id in relics:
		var relic := RelicEffects.get_relic(StringName(relic_id))
		if relic != null:
			relic_names.append(relic.display_name)
	if not relic_names.is_empty():
		return "КОЛОДА %d / РЕЛИКВИИ: %s" % [deck.size(), ", ".join(relic_names)]
	var deck_counts: Dictionary = {}
	for card_id in deck:
		var card := CardCatalog.get_card(StringName(card_id))
		if card == null:
			continue
		var color_key := card.color
		deck_counts[color_key] = int(deck_counts.get(color_key, 0)) + 1
	var color_parts: Array[String] = []
	for piece_type in GridManager.PIECE_TYPES:
		if not deck_counts.has(piece_type):
			continue
		var color_text := RewardScreen._color_name(piece_type)
		color_parts.append("%s %d" % [color_text, int(deck_counts[piece_type])])
	var deck_part := "КОЛОДА %d" % deck.size()
	if not color_parts.is_empty():
		deck_part += " (" + ", ".join(color_parts) + ")"
	return deck_part + " / БЕЗ РЕЛИКВИЙ"


func _build_tooltip(entry: Dictionary) -> String:
	var relics := _strings(entry.get("relics", []))
	var relic_names: Array[String] = []
	for relic_id in relics:
		var relic := RelicEffects.get_relic(StringName(relic_id))
		if relic != null:
			relic_names.append(relic.display_name)
	var card_names: Array[String] = []
	var deck := _strings(entry.get("deck", []))
	for card_id in deck:
		var card := CardCatalog.get_card(StringName(card_id))
		if card != null:
			card_names.append(card.display_name)
	var lines: Array[String] = []
	lines.append("СИД: %d" % int(entry.get("seed", 0)))
	lines.append("КАРТЫ: " + (", ".join(card_names) if not card_names.is_empty() else "-"))
	lines.append("РЕЛИКВИИ: " + (", ".join(relic_names) if not relic_names.is_empty() else "-"))
	return "\n".join(lines)


static func _strings(raw: Variant) -> Array[String]:
	var result: Array[String] = []
	if raw is Array:
		var items: Array = raw
		for value in items:
			result.append(str(value))
	return result


static func _make_column_label(text: String, width: float) -> Label:
	var label := UiStyle.make_label(text, 12, UiStyle.COLOR_MUTED)
	label.custom_minimum_size = Vector2(width, 0.0)
	return label


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
