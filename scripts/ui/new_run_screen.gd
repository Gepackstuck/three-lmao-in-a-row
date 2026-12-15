class_name NewRunScreen
extends CanvasLayer

signal start_requested(config: Dictionary)
signal daily_requested
signal weekly_requested
signal back_requested

var _panel: PanelContainer
var _meta
var _deck_title_label: Label
var _deck_description_label: Label
var _deck_passive_label: Label
var _deck_status_label: Label
var _deck_cards_row: HBoxContainer
var _deck_icon: CardIcon
var _deck_accent_bar: ColorRect
var _deck_dots: HBoxContainer
var _stake_title_label: Label
var _stake_description_label: Label
var _stake_rule_label: Label
var _stake_status_label: Label
var _stake_level_label: Label
var _stake_dots: HBoxContainer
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
	dim.color = Color(0.012, 0.01, 0.035, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(920.0, 0.0)
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 20, 22))
	center.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var title := UiStyle.make_label("НОВАЯ ПАРТИЯ", 34, UiStyle.COLOR_YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(UiStyle.make_label("ВЫБЕРИ КОЛОДУ", 14, UiStyle.COLOR_CYAN))
	box.add_child(_build_deck_carousel())
	box.add_child(UiStyle.make_label("ВЫБЕРИ СТАВКУ", 14, UiStyle.COLOR_CYAN))
	box.add_child(_build_stake_carousel())
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 10)
	box.add_child(seed_row)
	_seed_button = Button.new()
	_seed_button.toggle_mode = true
	_seed_button.text = "ПАРТИЯ С СИДОМ"
	UiStyle.style_secondary_button(_seed_button, 16)
	_seed_button.toggled.connect(_on_seed_toggled)
	seed_row.add_child(_seed_button)
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "ВВЕДИ СИД"
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.editable = false
	seed_row.add_child(_seed_edit)
	_endless_button = Button.new()
	_endless_button.toggle_mode = true
	_endless_button.text = "БЕСКОНЕЧНЫЙ РЕЖИМ: ВЫКЛ"
	_endless_button.tooltip_text = "После 12-го этажа забег продолжится с растущей целью."
	UiStyle.style_secondary_button(_endless_button, 15)
	_endless_button.toggled.connect(_on_endless_toggled)
	box.add_child(_endless_button)
	_mode_info_label = UiStyle.make_label("", 11, UiStyle.COLOR_PINK)
	_mode_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_mode_info_label)
	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 10)
	box.add_child(buttons_row)
	var back_button := Button.new()
	back_button.text = "НАЗАД"
	back_button.custom_minimum_size = Vector2(170.0, 54.0)
	UiStyle.style_secondary_button(back_button, 19)
	back_button.pressed.connect(func() -> void: back_requested.emit())
	buttons_row.add_child(back_button)
	var daily_button := Button.new()
	daily_button.text = "ДЕЙЛИ"
	daily_button.custom_minimum_size = Vector2(110.0, 54.0)
	UiStyle.style_secondary_button(daily_button, 16)
	daily_button.pressed.connect(func() -> void: daily_requested.emit())
	buttons_row.add_child(daily_button)
	var weekly_button := Button.new()
	weekly_button.text = "НЕДЕЛЯ"
	weekly_button.custom_minimum_size = Vector2(120.0, 54.0)
	UiStyle.style_secondary_button(weekly_button, 16)
	weekly_button.pressed.connect(func() -> void: weekly_requested.emit())
	buttons_row.add_child(weekly_button)
	var random_button := Button.new()
	random_button.text = "СЛУЧАЙНО"
	random_button.custom_minimum_size = Vector2(130.0, 54.0)
	UiStyle.style_secondary_button(random_button, 15)
	random_button.pressed.connect(_on_random_pressed)
	buttons_row.add_child(random_button)
	_play_button = Button.new()
	_play_button.text = "ИГРАТЬ"
	_play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_button.custom_minimum_size = Vector2(0.0, 60.0)
	UiStyle.style_button(_play_button, 28, UiStyle.COLOR_YELLOW)
	_play_button.pressed.connect(_on_play_pressed)
	buttons_row.add_child(_play_button)
	_render()


func _build_deck_carousel() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var left := _carousel_button("<")
	left.pressed.connect(func() -> void: _cycle_deck(-1))
	row.add_child(left)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 14))
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_deck_icon = CardIcon.new()
	top.add_child(_deck_icon)
	_deck_title_label = UiStyle.make_label("БАЗОВАЯ", 26, UiStyle.COLOR_WHITE)
	_deck_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_deck_title_label)
	_deck_description_label = UiStyle.make_label("", 15, UiStyle.COLOR_MUTED)
	_deck_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_deck_description_label)
	_deck_passive_label = UiStyle.make_label("", 13, UiStyle.COLOR_CYAN)
	_deck_passive_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_deck_passive_label)
	_deck_status_label = UiStyle.make_label("", 13, UiStyle.COLOR_GREEN)
	_deck_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_deck_status_label)
	_deck_cards_row = HBoxContainer.new()
	_deck_cards_row.add_theme_constant_override("separation", 6)
	box.add_child(_deck_cards_row)
	_deck_dots = HBoxContainer.new()
	_deck_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_deck_dots.add_theme_constant_override("separation", 5)
	box.add_child(_deck_dots)
	var right := _carousel_button(">")
	right.pressed.connect(func() -> void: _cycle_deck(1))
	row.add_child(right)
	return row


func _build_stake_carousel() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var left := _carousel_button("<")
	left.pressed.connect(func() -> void: _cycle_stake(-1))
	row.add_child(left)
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_YELLOW, 12))
	row.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	_stake_level_label = UiStyle.make_label("A0", 24, UiStyle.COLOR_YELLOW)
	top.add_child(_stake_level_label)
	_stake_title_label = UiStyle.make_label("РАЗМИНКА", 22, UiStyle.COLOR_WHITE)
	_stake_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_stake_title_label)
	_stake_description_label = UiStyle.make_label("", 14, UiStyle.COLOR_MUTED)
	_stake_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_stake_description_label)
	_stake_rule_label = UiStyle.make_label("", 13, UiStyle.COLOR_YELLOW)
	_stake_rule_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_stake_rule_label)
	_stake_status_label = UiStyle.make_label("", 12, UiStyle.COLOR_RED)
	_stake_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_stake_status_label)
	_stake_dots = HBoxContainer.new()
	_stake_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_stake_dots.add_theme_constant_override("separation", 5)
	box.add_child(_stake_dots)
	var right := _carousel_button(">")
	right.pressed.connect(func() -> void: _cycle_stake(1))
	row.add_child(right)
	return row


func _carousel_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(54.0, 150.0)
	UiStyle.style_secondary_button(button, 28)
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
	_deck_title_label.text = str(deck.get("title", ""))
	_deck_title_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_WHITE if deck_unlocked else UiStyle.COLOR_MUTED
	)
	_deck_description_label.text = str(deck.get("description", ""))
	_deck_passive_label.text = "ОСОБЕННОСТЬ КОЛОДЫ: " + RunSetupCatalog.deck_passive_text(deck_id)
	_deck_passive_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_CYAN if deck_unlocked else UiStyle.COLOR_MUTED
	)
	_deck_status_label.text = _deck_status_text(deck_id, deck_unlocked)
	_deck_status_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_GREEN if deck_unlocked else UiStyle.COLOR_PINK
	)
	_deck_icon.setup(-1, 34.0)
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
			var chip := PanelContainer.new()
			chip.add_theme_stylebox_override("panel", UiStyle.make_card_style(deck_accent, 6))
			var chip_row := HBoxContainer.new()
			chip_row.add_theme_constant_override("separation", 5)
			chip.add_child(chip_row)
			var chip_icon := CardIcon.new().setup(card.color, 18.0)
			chip_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chip_row.add_child(chip_icon)
			var name_color := UiStyle.COLOR_WHITE
			if card.color >= 0:
				name_color = PieceVisual.color_for(card.color).lightened(0.28)
			var chip_label := UiStyle.make_label(card.display_name.to_upper(), 13, name_color)
			chip_row.add_child(chip_label)
			_deck_cards_row.add_child(chip)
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
	_stake_description_label.text = str(stake.get("description", ""))
	_stake_rule_label.text = RunSetupCatalog.stake_rule_text(deck_id, stake_level)
	_stake_status_label.text = _stake_status_text(deck_id, stake_level, stake_unlocked, deck_unlocked)
	_build_dots(_stake_dots, _stakes.size(), _stake_index, stake_accent)
	_update_play_button(deck_unlocked and stake_unlocked)
	_render_mode_info()


func _render_mode_info() -> void:
	if _mode_info_label == null:
		return
	var date_key := ""
	if _meta != null and _meta.has_method("get_daily_date_key"):
		date_key = str(_meta.get_daily_date_key())
	var daily := GameModes.daily_modifier_for_date(date_key)
	var weekly_key := GameModes.current_weekly_key()
	var weekly := GameModes.weekly_challenge(weekly_key)
	_mode_info_label.text = "ДЕЙЛИ: %s - %s / НЕДЕЛЯ %s: %s - %s" % [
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


func _deck_status_text(deck_id: StringName, unlocked: bool) -> String:
	if not unlocked:
		var decks := RunSetupCatalog.all_decks()
		var index := RunSetupCatalog.deck_index(deck_id)
		if index > 0:
			var previous_id: StringName = decks[index - 1].get("id", &"base")
			return "ЗАКРЫТО: ПРОЙДИ КОЛОДУ %s ХОТЯ БЫ НА A0." % str(
				decks[index - 1].get("title", str(previous_id))
			)
		return "ЗАКРЫТО."
	if _meta == null:
		return ""
	var cleared := int(_meta.deck_cleared_level(deck_id))
	if cleared >= 0:
		return "ЛУЧШАЯ ПРОЙДЕННАЯ СТАВКА: A%d" % cleared
	return "НЕ ПРОЙДЕНА: ПОБЕДИ НА СТАВКЕ A0, ЧТОБЫ ОТКРЫТЬ СЛЕДУЮЩУЮ КОЛОДУ."


func _stake_status_text(
	deck_id: StringName,
	level: int,
	unlocked: bool,
	deck_unlocked: bool
) -> String:
	if unlocked:
		return ""
	if not deck_unlocked:
		return "СНАЧАЛА ОТКРОЙ КОЛОДУ."
	return "ЗАКРЫТО: ПРОЙДИ СТАВКУ A%d НА КОЛОДЕ %s." % [
		maxi(level - 1, 0),
		str(RunSetupCatalog.deck_by_id(deck_id).get("title", "")),
	]


func _update_play_button(can_play: bool) -> void:
	if _play_button == null:
		return
	_play_button.disabled = not can_play
	_play_button.text = "ИГРАТЬ" if can_play else "ЗАКРЫТО"


func _build_dots(container: HBoxContainer, count: int, active_index: int, accent: Color) -> void:
	UiStyle.clear_children(container)
	for index in count:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(9.0, 9.0)
		var style := StyleBoxFlat.new()
		style.corner_radius_top_left = 5
		style.corner_radius_top_right = 5
		style.corner_radius_bottom_right = 5
		style.corner_radius_bottom_left = 5
		style.bg_color = accent if index == active_index else Color(0.28, 0.25, 0.42, 0.9)
		dot.add_theme_stylebox_override("panel", style)
		container.add_child(dot)


func _cycle_deck(delta: int) -> void:
	_deck_index = posmod(_deck_index + delta, _decks.size())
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
	if meta != null:
		var level := clampi(int(meta.ascension_level), 0, _stakes.size() - 1)
		var max_unlocked := int(meta.unlocked_stake_level(&"base"))
		if max_unlocked >= 0:
			level = mini(level, max_unlocked)
		_stake_index = level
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
