class_name NewRunScreen
extends CanvasLayer

signal start_requested(config: Dictionary)
signal daily_requested
signal weekly_requested
signal back_requested

const ARROW_LEFT := "<"
const ARROW_RIGHT := ">"

var _panel: PanelContainer
var _meta
var _deck_title_label: Label
var _deck_description_label: RichTextLabel
var _deck_passive_label: RichTextLabel
var _deck_status_label: RichTextLabel
var _deck_cards_row: HFlowContainer
var _deck_icon: CardIcon
var _deck_badge: PanelContainer
var _deck_badge_label: Label
var _deck_dots: HBoxContainer
var _stake_title_label: Label
var _stake_description_label: RichTextLabel
var _stake_rule_label: RichTextLabel
var _stake_status_label: Label
var _stake_record_label: RichTextLabel
var _stake_badge: PanelContainer
var _stake_badge_label: Label
var _stake_level_label: Label
var _stake_dots: HBoxContainer
var _stake_context: Label
var _seed_button: Button
var _seed_edit: LineEdit
var _endless_button: Button
var _endless_enabled := false
var _mode_info_label: Label
var _play_button: Button
var _decks: Array[Dictionary] = []
var _stakes: Array[Dictionary] = []
var _deck_index := 0
var _stake_index := 0
var _seed_enabled := false


func _ready() -> void:
	layer = 26
	visible = false
	_decks = RunSetupCatalog.all_decks()
	_stakes = RunSetupCatalog.all_stakes()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.012, 0.01, 0.035, 0.48)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	root.add_child(margin)
	var center := CenterContainer.new()
	margin.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(1080.0, 650.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 16))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	_panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	box.add_child(header)
	var title := UiStyle.make_label("НОВАЯ ПАРТИЯ", 30, UiStyle.COLOR_YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var record_hint := UiStyle.make_label("ВЫБЕРИ КОЛОДУ И СТАВКУ", 12, UiStyle.COLOR_MUTED)
	record_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(record_hint)
	var selection := PanelContainer.new()
	selection.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 10))
	box.add_child(selection)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	selection.add_child(columns)
	var deck_column := VBoxContainer.new()
	deck_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_column.add_theme_constant_override("separation", 5)
	columns.add_child(deck_column)
	deck_column.custom_minimum_size.x = 560.0
	deck_column.add_child(UiStyle.make_label("01   КОЛОДА", 13, UiStyle.COLOR_CYAN))
	deck_column.add_child(_build_deck_carousel())
	var stake_column := VBoxContainer.new()
	stake_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stake_column.add_theme_constant_override("separation", 5)
	columns.add_child(stake_column)
	_stake_context = UiStyle.make_label("02   СТАВКА ЭТОЙ КОЛОДЫ", 13, UiStyle.COLOR_CYAN)
	stake_column.add_child(_stake_context)
	stake_column.add_child(_build_stake_carousel())
	var options_row := HBoxContainer.new()
	options_row.add_theme_constant_override("separation", 6)
	box.add_child(options_row)
	_seed_button = Button.new()
	_seed_button.toggle_mode = true
	_seed_button.text = "СИД: ВЫКЛ"
	_seed_button.custom_minimum_size = Vector2(142.0, 38.0)
	UiStyle.style_secondary_button(_seed_button, 13)
	_seed_button.toggled.connect(_on_seed_toggled)
	options_row.add_child(_seed_button)
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "ВВЕДИ СИД"
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.editable = false
	_seed_edit.custom_minimum_size = Vector2(0.0, 36.0)
	options_row.add_child(_seed_edit)
	_endless_button = Button.new()
	_endless_button.toggle_mode = true
	_endless_button.text = "БЕСКОНЕЧНЫЙ РЕЖИМ: ВЫКЛ"
	_endless_button.tooltip_text = "После 12-го этажа забег продолжится с растущей целью"
	_endless_button.custom_minimum_size = Vector2(250.0, 38.0)
	UiStyle.style_secondary_button(_endless_button, 13)
	_endless_button.toggled.connect(_on_endless_toggled)
	options_row.add_child(_endless_button)
	_mode_info_label = UiStyle.make_label("", 11, UiStyle.COLOR_PINK)
	_mode_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_mode_info_label)
	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 6)
	box.add_child(buttons_row)
	var back_button := Button.new()
	back_button.text = "НАЗАД"
	back_button.custom_minimum_size = Vector2(120.0, 48.0)
	UiStyle.style_secondary_button(back_button, 17)
	back_button.pressed.connect(func() -> void: back_requested.emit())
	buttons_row.add_child(back_button)
	var daily_button := Button.new()
	daily_button.text = "ИСПЫТАНИЕ ДНЯ"
	daily_button.custom_minimum_size = Vector2(86.0, 48.0)
	UiStyle.style_secondary_button(daily_button, 14)
	daily_button.pressed.connect(func() -> void: daily_requested.emit())
	buttons_row.add_child(daily_button)
	var weekly_button := Button.new()
	weekly_button.text = "НЕДЕЛЯ"
	weekly_button.custom_minimum_size = Vector2(96.0, 48.0)
	UiStyle.style_secondary_button(weekly_button, 14)
	weekly_button.pressed.connect(func() -> void: weekly_requested.emit())
	buttons_row.add_child(weekly_button)
	var random_button := Button.new()
	random_button.text = "СЛУЧАЙНО"
	random_button.custom_minimum_size = Vector2(112.0, 48.0)
	UiStyle.style_secondary_button(random_button, 13)
	random_button.pressed.connect(_on_random_pressed)
	buttons_row.add_child(random_button)
	_play_button = Button.new()
	_play_button.text = "ИГРАТЬ"
	_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_button.custom_minimum_size = Vector2(0.0, 52.0)
	UiStyle.style_button(_play_button, 26, UiStyle.COLOR_YELLOW)
	_play_button.pressed.connect(_on_play_pressed)
	buttons_row.add_child(_play_button)
	UiStyle.attach_viewport_fit(_panel, 16.0)
	for pair in [[_deck_description_label, 46.0], [_deck_passive_label, 64.0], [_deck_status_label, 54.0], [_stake_description_label, 64.0], [_stake_rule_label, 96.0], [_stake_record_label, 58.0]]:
		var label: RichTextLabel = pair[0]
		label.fit_content = false
		label.custom_minimum_size.y = pair[1]
		label.scroll_active = true
	_stake_status_label.custom_minimum_size.y = 44.0
	_mode_info_label.custom_minimum_size.y = 34.0
	_mode_info_label.max_lines_visible = 2
	_render()


func _build_deck_carousel() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var left := _carousel_button(ARROW_LEFT)
	left.pressed.connect(func() -> void: _cycle_deck(-1))
	row.add_child(left)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 420.0
	card.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 10))
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	_deck_icon = CardIcon.new()
	top.add_child(_deck_icon)
	_deck_title_label = UiStyle.make_label("БАЗОВАЯ", 18, UiStyle.COLOR_WHITE)
	_deck_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_deck_title_label.clip_text = true
	_deck_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_deck_title_label)
	_deck_badge = PanelContainer.new()
	_deck_badge_label = UiStyle.make_label("", 11, UiStyle.COLOR_GREEN)
	_deck_badge.add_child(_deck_badge_label)
	top.add_child(_deck_badge)
	_deck_description_label = ColorText.make_label("", 13, UiStyle.COLOR_MUTED)
	box.add_child(_deck_description_label)
	_deck_passive_label = ColorText.make_label("", 12, UiStyle.COLOR_CYAN)
	box.add_child(_deck_passive_label)
	_deck_status_label = ColorText.make_label("", 12, UiStyle.COLOR_GREEN)
	box.add_child(_deck_status_label)
	_deck_cards_row = HFlowContainer.new()
	_deck_cards_row.add_theme_constant_override("h_separation", 5)
	_deck_cards_row.add_theme_constant_override("v_separation", 4)
	_deck_cards_row.custom_minimum_size.y = 160.0
	box.add_child(_deck_cards_row)
	_deck_dots = HBoxContainer.new()
	_deck_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_deck_dots.add_theme_constant_override("separation", 4)
	box.add_child(_deck_dots)
	var right := _carousel_button(ARROW_RIGHT)
	right.pressed.connect(func() -> void: _cycle_deck(1))
	row.add_child(right)
	return row


func _build_stake_carousel() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var left := _carousel_button(ARROW_LEFT)
	left.pressed.connect(func() -> void: _cycle_stake(-1))
	row.add_child(left)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 420.0
	card.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 10))
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	_stake_level_label = UiStyle.make_label("A0", 22, UiStyle.COLOR_YELLOW)
	top.add_child(_stake_level_label)
	_stake_title_label = UiStyle.make_label("РАЗМИНКА", 16, UiStyle.COLOR_WHITE)
	_stake_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stake_title_label.clip_text = true
	_stake_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_stake_title_label)
	_stake_badge = PanelContainer.new()
	_stake_badge_label = UiStyle.make_label("", 11, UiStyle.COLOR_GREEN)
	_stake_badge.add_child(_stake_badge_label)
	top.add_child(_stake_badge)
	_stake_description_label = ColorText.make_label("", 13, UiStyle.COLOR_MUTED)
	box.add_child(_stake_description_label)
	_stake_rule_label = ColorText.make_label("", 12, UiStyle.COLOR_YELLOW)
	box.add_child(_stake_rule_label)
	_stake_status_label = UiStyle.make_label("", 12, UiStyle.COLOR_RED)
	_stake_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_stake_status_label)
	_stake_record_label = ColorText.make_label("", 11, UiStyle.COLOR_MUTED)
	box.add_child(_stake_record_label)
	_stake_dots = HBoxContainer.new()
	_stake_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_stake_dots.add_theme_constant_override("separation", 4)
	box.add_child(_stake_dots)
	var right := _carousel_button(ARROW_RIGHT)
	right.pressed.connect(func() -> void: _cycle_stake(1))
	row.add_child(right)
	return row


func _carousel_button(text: String) -> Button:
	var button := Button.new()
	button.icon = load("res://assets/ui/arrow_left.svg" if text == ARROW_LEFT else "res://assets/ui/arrow_right.svg")
	button.tooltip_text = "Предыдущая" if text == ARROW_LEFT else "Следующая"
	button.custom_minimum_size = Vector2(32.0, 100.0)
	UiStyle.style_secondary_button(button, 18)
	var arrow_style: StyleBoxFlat = button.get_theme_stylebox("normal").duplicate()
	arrow_style.content_margin_left = 4
	arrow_style.content_margin_right = 4
	button.add_theme_stylebox_override("normal", arrow_style)
	return button


func _render() -> void:
	if _decks.is_empty() or _stakes.is_empty():
		return
	var deck: Dictionary = _decks[_deck_index]
	var deck_id: StringName = deck.get("id", &"base")
	var deck_unlocked := _is_deck_unlocked(deck_id)
	var deck_accent: Color = deck.get("accent", UiStyle.COLOR_CYAN)
	if not deck_unlocked:
		deck_accent = deck_accent.lerp(Color(0.4, 0.37, 0.56, 1.0), 0.65)
	_stake_context.text = "02   СТАВКА ДЛЯ: " + str(deck.get("title", ""))
	_stake_context.clip_text = true
	_deck_title_label.text = str(deck.get("title", ""))
	_deck_title_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_WHITE if deck_unlocked else UiStyle.COLOR_MUTED
	)
	ColorText.set_plain_text(_deck_description_label, str(deck.get("description", "")))
	ColorText.set_plain_text(
		_deck_passive_label,
		"ОСОБЕННОСТЬ КОЛОДЫ: " + RunSetupCatalog.deck_passive_text(deck_id)
	)
	_deck_passive_label.add_theme_color_override(
		"default_color",
		UiStyle.COLOR_CYAN if deck_unlocked else UiStyle.COLOR_MUTED
	)
	ColorText.set_plain_text(_deck_status_label, _deck_status_text(deck_id, deck_unlocked))
	_deck_status_label.add_theme_color_override(
		"default_color",
		UiStyle.COLOR_GREEN if deck_unlocked else UiStyle.COLOR_PINK
	)
	var cleared := _deck_cleared_level(deck_id)
	if deck_unlocked and cleared >= 0:
		_deck_badge.visible = true
		_deck_badge_label.text = "ПРОЙДЕНО A%d" % cleared
		_deck_badge.add_theme_stylebox_override("panel", _badge_style(UiStyle.COLOR_GREEN))
		_deck_badge_label.add_theme_color_override("font_color", UiStyle.COLOR_GREEN)
	elif deck_unlocked:
		_deck_badge.visible = true
		_deck_badge_label.text = "ДОСТУПНО"
		_deck_badge.add_theme_stylebox_override("panel", _badge_style(UiStyle.COLOR_CYAN))
		_deck_badge_label.add_theme_color_override("font_color", UiStyle.COLOR_CYAN)
	else:
		_deck_badge.visible = true
		_deck_badge_label.text = "ЗАКРЫТО"
		_deck_badge.add_theme_stylebox_override("panel", _badge_style(UiStyle.COLOR_PINK))
		_deck_badge_label.add_theme_color_override("font_color", UiStyle.COLOR_PINK)
	_deck_icon.setup(-1, 30.0)
	_deck_icon.modulate = deck_accent
	UiStyle.clear_children(_deck_cards_row)
	var cards_value: Variant = deck.get("cards", [])
	if cards_value is Array:
		var cards: Array = cards_value
		for card_id_value in cards:
			var card_id := StringName(str(card_id_value))
			var card := CardCatalog.get_card(card_id)
			if card == null:
				continue
			var card_accent := UiStyle.card_accent(card.color, deck_accent)
			var chip := CardView.new().setup({
				"compact": true, "expand": false, "hover": false,
				"title": card.display_name, "card_id": card.id,
				"icon_color": card.color, "tier": card.tier,
				"accent": card_accent, "description": card.description,
				"badges": Hud._card_badges(card), "small": true,
			})
			_deck_cards_row.add_child(chip)
	UiStyle.clear_children(_deck_dots)
	_build_dots(_deck_dots, _decks.size(), _deck_index, deck_accent)
	var stake: Dictionary = _stakes[_stake_index]
	var stake_level := int(stake.get("level", 0))
	var stake_unlocked := _is_stake_unlocked(deck_id, stake_level, deck_unlocked)
	var stake_accent: Color = stake.get("accent", UiStyle.COLOR_YELLOW)
	if not stake_unlocked:
		stake_accent = stake_accent.lerp(Color(0.4, 0.37, 0.56, 1.0), 0.65)
	_stake_level_label.text = "A%d" % stake_level
	_stake_level_label.add_theme_color_override("font_color", stake_accent)
	_stake_title_label.text = str(stake.get("title", ""))
	_stake_title_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_WHITE if stake_unlocked else UiStyle.COLOR_MUTED
	)
	ColorText.set_plain_text(_stake_description_label, str(stake.get("description", "")))
	ColorText.set_plain_text(_stake_rule_label, RunSetupCatalog.stake_rule_text(deck_id, stake_level))
	_stake_status_label.text = _stake_status_text(deck_id, stake_level, stake_unlocked, deck_unlocked)
	_stake_status_label.visible = true
	var passed := deck_unlocked and cleared >= stake_level
	var is_next_target := deck_unlocked and stake_level == cleared + 1 and stake_unlocked
	_stake_badge.visible = true
	if passed:
		_stake_badge_label.text = "ПРОЙДЕНО"
		_stake_badge.add_theme_stylebox_override("panel", _badge_style(UiStyle.COLOR_GREEN))
		_stake_badge_label.add_theme_color_override("font_color", UiStyle.COLOR_GREEN)
	elif is_next_target:
		_stake_badge_label.text = "СЛЕДУЮЩАЯ ЦЕЛЬ"
		_stake_badge.add_theme_stylebox_override("panel", _badge_style(UiStyle.COLOR_YELLOW))
		_stake_badge_label.add_theme_color_override("font_color", UiStyle.COLOR_YELLOW)
	elif not stake_unlocked:
		_stake_badge_label.text = "ЗАКРЫТО"
		_stake_badge.add_theme_stylebox_override("panel", _badge_style(UiStyle.COLOR_RED))
		_stake_badge_label.add_theme_color_override("font_color", UiStyle.COLOR_RED)
	else:
		_stake_badge_label.text = "ДОСТУПНО"
		_stake_badge.add_theme_stylebox_override("panel", _badge_style(UiStyle.COLOR_CYAN))
		_stake_badge_label.add_theme_color_override("font_color", UiStyle.COLOR_CYAN)
	var record_parts: Array[String] = []
	if cleared >= 0:
		record_parts.append("ЛУЧШАЯ ПРОЙДЕННАЯ СТАВКА: A%d" % cleared)
	else:
		record_parts.append("КОЛОДА ЕЩЁ НЕ ПРОЙДЕНА")
	record_parts.append("ЛУЧШИЙ РЕЗУЛЬТАТ КОЛОДЫ: %s" % UiStyle.format_number(_deck_best_score(deck_id)))
	ColorText.set_plain_text(_stake_record_label, " / ".join(record_parts))
	_build_stake_dots(_stake_dots, _stake_index, cleared, _unlocked_stake_level(deck_id), deck_unlocked)
	_update_play_button(deck_unlocked and stake_unlocked)
	_render_mode_info()


func _badge_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(color.r * 0.16, color.g * 0.16, color.b * 0.16, 0.96)
	style.border_color = Color(color.r, color.g, color.b, 0.72)
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = 7
	style.corner_radius_top_right = 7
	style.corner_radius_bottom_right = 7
	style.corner_radius_bottom_left = 7
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	return style


func _render_mode_info() -> void:
	if _mode_info_label == null:
		return
	var date_key := ""
	if _meta != null and _meta.has_method("get_daily_date_key"):
		date_key = str(_meta.get_daily_date_key())
	var daily := GameModes.daily_modifier_for_date(date_key)
	var weekly_key := GameModes.current_weekly_key()
	var weekly := GameModes.weekly_challenge(weekly_key)
	_mode_info_label.text = "ИСПЫТАНИЕ ДНЯ: %s - %s / НЕДЕЛЯ %s: %s - %s" % [
		str(daily.get("title", "")),
		str(daily.get("description", "")),
		weekly_key,
		str(weekly.get("title", "")),
		str(weekly.get("description", "")),
	]


func _on_random_pressed() -> void:
	var unlocked_indices: Array[int] = []
	for index in _decks.size():
		var deck_id: StringName = _decks[index].get("id", &"base")
		if _is_deck_unlocked(deck_id):
			unlocked_indices.append(index)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if not unlocked_indices.is_empty():
		_deck_index = unlocked_indices[rng.randi_range(0, unlocked_indices.size() - 1)]
	var chosen_deck: Dictionary = _decks[_deck_index]
	var chosen_id: StringName = chosen_deck.get("id", &"base")
	var max_stake := _stakes.size() - 1
	if _meta != null and _meta.has_method("unlocked_stake_level"):
		var unlocked_stake := int(_meta.unlocked_stake_level(chosen_id))
		if unlocked_stake >= 0:
			max_stake = mini(unlocked_stake, max_stake)
	_stake_index = rng.randi_range(0, maxi(max_stake, 0))
	_render()


func _is_deck_unlocked(deck_id: StringName) -> bool:
	if _meta == null:
		return true
	return bool(_meta.is_deck_unlocked(deck_id))


func _is_stake_unlocked(deck_id: StringName, level: int, deck_unlocked: bool) -> bool:
	if _meta == null:
		return true
	if not deck_unlocked:
		return false
	return bool(_meta.is_stake_unlocked(deck_id, level))


func _deck_cleared_level(deck_id: StringName) -> int:
	if _meta == null or not _meta.has_method("deck_cleared_level"):
		return -1
	return int(_meta.deck_cleared_level(deck_id))


func _deck_best_score(deck_id: StringName) -> int:
	if _meta == null:
		return 0
	if _meta.has_method("deck_best_score"):
		return int(_meta.deck_best_score(deck_id))
	return int(_meta.best_run_score)


func _unlocked_stake_level(deck_id: StringName) -> int:
	if _meta == null:
		return _stakes.size() - 1
	if not _meta.has_method("unlocked_stake_level"):
		return _stakes.size() - 1
	return int(_meta.unlocked_stake_level(deck_id))


func _default_stake_for_deck(deck_id: StringName) -> int:
	if _meta == null:
		return 0
	if _meta.has_method("default_stake_for_deck"):
		return int(_meta.default_stake_for_deck(deck_id))
	var cleared := _deck_cleared_level(deck_id)
	var unlocked := _unlocked_stake_level(deck_id)
	if unlocked < 0:
		return 0
	if cleared < 0:
		return 0
	return clampi(cleared + 1, 0, unlocked)


func _deck_status_text(deck_id: StringName, unlocked: bool) -> String:
	if not unlocked:
		var decks := RunSetupCatalog.all_decks()
		var index := RunSetupCatalog.deck_index(deck_id)
		if index > 0:
			var previous_id: StringName = decks[index - 1].get("id", &"base")
			return "ЗАКРЫТО: ПРОЙДИ КОЛОДУ %s ХОТЯ БЫ НА A0" % str(
				decks[index - 1].get("title", str(previous_id))
			)
		return "ЗАКРЫТО"
	if _meta == null:
		return ""
	var cleared := int(_meta.deck_cleared_level(deck_id))
	if cleared >= 0:
		return "ЛУЧШАЯ ПРОЙДЕННАЯ СТАВКА: A%d / ЛУЧШИЙ РЕЗУЛЬТАТ: %s" % [
			cleared,
			UiStyle.format_number(_deck_best_score(deck_id)),
		]
	return "НЕ ПРОЙДЕНА: ПОБЕДИ НА СТАВКЕ A0, ЧТОБЫ ОТКРЫТЬ СЛЕДУЮЩУЮ КОЛОДУ"


func _stake_status_text(
	deck_id: StringName,
	level: int,
	unlocked: bool,
	deck_unlocked: bool
) -> String:
	if unlocked:
		return ""
	if not deck_unlocked:
		return "СНАЧАЛА ОТКРОЙ КОЛОДУ"
	return "ЗАКРЫТО: ПРОЙДИ СТАВКУ A%d НА КОЛОДЕ %s" % [
		maxi(level - 1, 0),
		str(RunSetupCatalog.deck_by_id(deck_id).get("title", "")),
	]


func _update_play_button(can_play: bool) -> void:
	if _play_button == null:
		return
	_play_button.disabled = not can_play
	_play_button.text = "ИГРАТЬ" if can_play else "ЗАКРЫТО"


func _build_dots(container: HBoxContainer, count: int, active_index: int, accent: Color) -> void:
	for index in count:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(18.0, 6.0)
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 3
		style.corner_radius_top_right = 3
		style.corner_radius_bottom_right = 3
		style.corner_radius_bottom_left = 3
		style.bg_color = accent if index == active_index else Color(0.28, 0.25, 0.42, 0.9)
		dot.add_theme_stylebox_override("panel", style)
		container.add_child(dot)


func _build_stake_dots(
	container: HBoxContainer,
	active_index: int,
	cleared_level: int,
	unlocked_level: int,
	deck_unlocked: bool
) -> void:
	UiStyle.clear_children(container)
	for index in _stakes.size():
		var passed := deck_unlocked and cleared_level >= index
		var unlocked := deck_unlocked and index <= unlocked_level
		var chip := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 7
		style.corner_radius_top_right = 7
		style.corner_radius_bottom_right = 7
		style.corner_radius_bottom_left = 7
		style.border_width_left = 1
		style.border_width_top = 2 if index == active_index else 1
		style.border_width_right = 1
		style.border_width_bottom = 1
		style.content_margin_left = 6.0
		style.content_margin_right = 6.0
		style.content_margin_top = 1.0
		style.content_margin_bottom = 1.0
		if passed:
			style.bg_color = Color(0.11, 0.24, 0.17, 0.96)
			style.border_color = UiStyle.COLOR_GREEN
		elif unlocked:
			style.bg_color = Color(0.1, 0.09, 0.2, 0.96)
			style.border_color = Color(0.62, 0.58, 0.86, 0.72)
		else:
			style.bg_color = Color(0.055, 0.05, 0.11, 0.94)
			style.border_color = Color(0.24, 0.21, 0.38, 0.72)
		if index == active_index:
			style.border_color = UiStyle.COLOR_YELLOW
		chip.add_theme_stylebox_override("panel", style)
		var text := "A%d" % index
		if passed:
			text += " +"
		var text_color := Color(0.5, 0.47, 0.66, 1.0)
		if passed:
			text_color = UiStyle.COLOR_GREEN
		elif unlocked:
			text_color = UiStyle.COLOR_WHITE
		if index == active_index:
			text_color = UiStyle.COLOR_YELLOW
		var label := UiStyle.make_label(text, 10, text_color)
		label.tooltip_text = str(RunSetupCatalog.stake_by_level(index).get("title", ""))
		chip.add_child(label)
		container.add_child(chip)


func _cycle_deck(delta: int) -> void:
	_deck_index = posmod(_deck_index + delta, _decks.size())
	var deck: Dictionary = _decks[_deck_index]
	var deck_id: StringName = deck.get("id", &"base")
	_stake_index = _default_stake_for_deck(deck_id)
	_render()


func _cycle_stake(delta: int) -> void:
	_stake_index = clampi(_stake_index + delta, 0, _stakes.size() - 1)
	_render()


func _on_seed_toggled(enabled: bool) -> void:
	_seed_enabled = enabled
	_seed_button.text = "ПАРТИЯ С СИДОМ" if enabled else "СИД: ВЫКЛ"
	_seed_edit.editable = enabled


func _on_endless_toggled(enabled: bool) -> void:
	_endless_enabled = enabled
	_endless_button.text = "БЕСКОНЕЧНЫЙ РЕЖИМ: ВКЛ" if enabled else "БЕСКОНЕЧНЫЙ РЕЖИМ: ВЫКЛ"


func _on_play_pressed() -> void:
	if _decks.is_empty() or _stakes.is_empty():
		return
	var deck: Dictionary = _decks[_deck_index]
	var stake: Dictionary = _stakes[_stake_index]
	var deck_id: StringName = deck.get("id", &"base")
	if not _is_deck_unlocked(deck_id):
		return
	if not _is_stake_unlocked(deck_id, int(stake.get("level", 0)), true):
		return
	var cards: Array[StringName] = []
	var cards_value: Variant = deck.get("cards", [])
	if cards_value is Array:
		var raw_cards: Array = cards_value
		for card_id in raw_cards:
			cards.append(StringName(str(card_id)))
	var seed_value := -1
	if _seed_enabled:
		var text := _seed_edit.text.strip_edges()
		if text.is_valid_int():
			seed_value = int(text)
		elif not text.is_empty():
			seed_value = absi(hash(text))
	start_requested.emit({
		"deck_id": deck.get("id", &"base"),
		"cards": cards,
		"ascension": int(stake.get("level", 0)),
		"seed": seed_value,
		"is_daily": false,
		"daily_date": "",
		"is_weekly": false,
		"weekly_key": "",
		"endless": _endless_enabled,
	})


func show_setup(meta, current_ascension: int = 0) -> void:
	_meta = meta
	_deck_index = 0
	_stake_index = clampi(current_ascension, 0, _stakes.size() - 1)
	if meta != null and not _decks.is_empty():
		var base_deck: Dictionary = _decks[0]
		var deck_id: StringName = base_deck.get("id", &"base")
		_stake_index = _default_stake_for_deck(deck_id)
	_seed_enabled = false
	_seed_button.button_pressed = false
	_seed_button.text = "СИД: ВЫКЛ"
	_seed_edit.text = ""
	_seed_edit.editable = false
	_endless_enabled = false
	_endless_button.button_pressed = false
	_endless_button.text = "БЕСКОНЕЧНЫЙ РЕЖИМ: ВЫКЛ"
	_render()
	visible = true
	UiStyle.play_panel_intro(_panel)


func hide_screen() -> void:
	visible = false
