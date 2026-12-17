class_name LeaderboardScreen
extends CanvasLayer

signal closed

const TAB_FILTERS: Array[String] = ["all", "daily", "wins"]
const TAB_LABELS := {
	"all": "ВСЕ",
	"daily": "ИСПЫТАНИЕ ДНЯ",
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
var _detail_panel: PanelContainer
var _detail_body: RichTextLabel
var _detail_seed_label: Label
var _detail_status_label: Label
var _selected_entry: Dictionary = {}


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
	columns.add_child(_make_column_label("ДЕТАЛИ", 92.0))
	box.add_child(columns)
	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_list_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 5)
	_list_scroll.add_child(_list_box)
	_detail_panel = PanelContainer.new()
	_detail_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 10))
	_detail_panel.visible = false
	box.add_child(_detail_panel)
	var detail_box := VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 4)
	_detail_panel.add_child(detail_box)
	var detail_header := HBoxContainer.new()
	detail_header.add_theme_constant_override("separation", 8)
	detail_box.add_child(detail_header)
	var detail_title := UiStyle.make_label("ПОДРОБНОСТИ ЗАБЕГА", 15, UiStyle.COLOR_CYAN)
	detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_header.add_child(detail_title)
	var close_detail := Button.new()
	close_detail.text = "СКРЫТЬ"
	close_detail.custom_minimum_size = Vector2(110.0, 0.0)
	UiStyle.style_secondary_button(close_detail, 12)
	close_detail.pressed.connect(_hide_details)
	detail_header.add_child(close_detail)
	_detail_body = ColorText.make_label("", 12, UiStyle.COLOR_WHITE)
	_detail_body.custom_minimum_size.y = 36.0
	_detail_body.fit_content = true
	detail_box.add_child(_detail_body)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	detail_box.add_child(seed_row)
	_detail_seed_label = UiStyle.make_label("СИД: 0", 14, UiStyle.COLOR_YELLOW)
	_detail_seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_seed_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_row.add_child(_detail_seed_label)
	_detail_status_label = UiStyle.make_label("", 11, UiStyle.COLOR_GREEN)
	_detail_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seed_row.add_child(_detail_status_label)
	var copy_seed_button := Button.new()
	copy_seed_button.text = "КОПИРОВАТЬ СИД"
	copy_seed_button.custom_minimum_size = Vector2(190.0, 0.0)
	UiStyle.style_secondary_button(copy_seed_button, 13)
	copy_seed_button.pressed.connect(_on_copy_seed_pressed)
	seed_row.add_child(copy_seed_button)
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
	_subtitle_label.text = "ЛОКАЛЬНЫЙ РЕЙТИНГ ЗАВЕРШЁННЫХ ЗАБЕГОВ / ПОБЕД: %d / ЛУЧШАЯ СЕРИЯ ПОБЕД: %d / ЛУЧШАЯ СЕРИЯ ИСПЫТАНИЙ ДНЯ: %d" % [
		int(meta.wins),
		int(meta.best_win_streak),
		int(meta.best_daily_streak),
	]
	_footer_label.text = "НАЖМИ «ОТКРЫТЬ» В СТРОКЕ ЗАБЕГА: ПОДРОБНОСТИ, СИД И КОПИРОВАНИЕ / РЕЙТИНГ ХРАНИТСЯ ЛОКАЛЬНО"
	_hide_details()
	_refresh()
	visible = true
	_list_scroll.scroll_vertical = 0


func hide_screen() -> void:
	visible = false


func _hide_details() -> void:
	_selected_entry = {}
	if _detail_panel != null:
		_detail_panel.visible = false
	if _detail_status_label != null:
		_detail_status_label.text = ""


func _show_details(entry: Dictionary) -> void:
	_selected_entry = entry
	var deck := _strings(entry.get("deck", []))
	var relics := _strings(entry.get("relics", []))
	var deck_names: Array[String] = _card_names(deck)
	var relic_names: Array[String] = _relic_names(relics)
	var mode_text := _mode_text(entry)
	var deck_info := RunSetupCatalog.deck_by_id(StringName(str(entry.get("deck_id", "base"))))
	var lines: Array[String] = []
	lines.append("РЕЗУЛЬТАТ: %s ОЧКОВ / ЭТАЖЕЙ: %d / %s / %s" % [
		UiStyle.format_number(int(entry.get("score", 0))),
		int(entry.get("floors", 0)),
		mode_text,
		str(entry.get("time", "")),
	])
	lines.append("СТАРТОВАЯ КОЛОДА: %s / СИД: %d" % [
		str(deck_info.get("title", "БАЗОВАЯ")),
		int(entry.get("seed", 0)),
	])
	if bool(entry.get("daily", false)) and not str(entry.get("daily_date", "")).is_empty():
		lines.append("ИСПЫТАНИЕ ДНЯ: %s / МОДИФИКАТОР: %s" % [
			str(entry.get("daily_date", "")),
			str(entry.get("daily_modifier", "")),
		])
	if bool(entry.get("weekly", false)):
		lines.append("НЕДЕЛЯ: %s" % str(entry.get("weekly_key", "")))
	if bool(entry.get("puzzle", false)):
		var puzzle := PuzzleCatalog.puzzle_by_id(StringName(str(entry.get("puzzle_id", ""))))
		lines.append("ГОЛОВОЛОМКА: %s" % str(puzzle.get("title", entry.get("puzzle_id", ""))))
	lines.append("КАРТЫ: " + (", ".join(deck_names) if not deck_names.is_empty() else "-"))
	lines.append("РЕЛИКВИИ: " + (", ".join(relic_names) if not relic_names.is_empty() else "-"))
	ColorText.set_plain_text(_detail_body, "\n".join(lines))
	_detail_seed_label.text = "СИД: %d" % int(entry.get("seed", 0))
	_detail_status_label.text = ""
	_detail_panel.visible = true
	UiStyle.apply_viewport_fit(_detail_panel)


func copy_seed() -> void:
	var seed_value := int(_selected_entry.get("seed", 0))
	DisplayServer.clipboard_set(str(seed_value))
	if _detail_status_label != null:
		_detail_status_label.text = "СКОПИРОВАНО"


func _on_copy_seed_pressed() -> void:
	if not _selected_entry.is_empty():
		copy_seed()


func _card_names(deck: Array[String]) -> Array[String]:
	var order: Array[String] = []
	var counts: Dictionary = {}
	for card_id in deck:
		if not counts.has(card_id):
			order.append(card_id)
		counts[card_id] = int(counts.get(card_id, 0)) + 1
	var names: Array[String] = []
	for card_id in order:
		var card := CardCatalog.get_card(StringName(card_id))
		var name := card.display_name if card != null else card_id
		var count := int(counts.get(card_id, 1))
		if count > 1:
			name += " x%d" % count
		names.append(name)
	return names


func _relic_names(relics: Array[String]) -> Array[String]:
	var names: Array[String] = []
	for relic_id in relics:
		var relic := RelicEffects.get_relic(StringName(relic_id))
		names.append(relic.display_name if relic != null else relic_id)
	return names


func _mode_text(entry: Dictionary) -> String:
	var mode_text := "ЗАБЕГ"
	if bool(entry.get("puzzle", false)):
		mode_text = "ГОЛОВОЛОМКА"
	elif bool(entry.get("weekly", false)):
		mode_text = "НЕДЕЛЯ"
	elif bool(entry.get("daily", false)):
		mode_text = "ИСПЫТАНИЕ ДНЯ"
	elif bool(entry.get("victory", false)):
		mode_text = "ПОБЕДА"
	var ascension := int(entry.get("ascension", 0))
	if ascension > 0:
		mode_text += " A%d" % ascension
	return mode_text


func _refresh() -> void:
	if _meta == null:
		return
	_rebuild_tabs()
	UiStyle.clear_children(_list_box)
	var entries: Array[Dictionary] = _meta.get_leaderboard(_filter)
	if entries.is_empty():
		var empty_text := "ПОКА НЕТ ЗАВЕРШЁННЫХ ЗАБЕГОВ - СЫГРАЙ ПЕРВЫЙ!"
		if _filter == "daily":
			empty_text = "ИСПЫТАНИЕ ДНЯОВ ПОКА НЕТ - НАЧНИ СЕГОДНЯШНИЙ!"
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
	_hide_details()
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
	var mode_text := _mode_text(entry)
	var mode_color := UiStyle.COLOR_MUTED
	if bool(entry.get("puzzle", false)):
		mode_color = UiStyle.COLOR_CYAN
	elif bool(entry.get("weekly", false)):
		mode_color = UiStyle.COLOR_YELLOW
	elif bool(entry.get("daily", false)):
		mode_color = UiStyle.COLOR_PINK
		if str(entry.get("daily_date", "")) == _today_key:
			mode_text = "ИСПЫТАНИЕ ДНЯ СЕГОДНЯ"
	elif bool(entry.get("victory", false)):
		mode_color = UiStyle.COLOR_GREEN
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
	var details_button := Button.new()
	details_button.text = "ОТКРЫТЬ"
	details_button.custom_minimum_size = Vector2(92.0, 0.0)
	details_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.style_secondary_button(details_button, 11)
	details_button.pressed.connect(_show_details.bind(entry))
	row.add_child(details_button)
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
	var relic_names := _relic_names(relics)
	var card_names := _card_names(_strings(entry.get("deck", [])))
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
