class_name WorkshopScreen
extends CanvasLayer

signal buy_requested(upgrade_id: String)
signal cosmetic_buy_requested(category: String, item_id: String)
signal cosmetic_equip_requested(category: String, item_id: String)
signal ascension_changed(level: int)
signal sound_toggled
signal closed

const UPGRADE_ORDER: Array[String] = [
	"start_gold",
	"extra_gravity_charge",
	"shop_discount",
]
const UPGRADE_NAMES := {
	"start_gold": "Стартовый капитал",
	"extra_gravity_charge": "Запасной заряд рычага",
	"shop_discount": "Скидка в магазине",
}
const UPGRADE_DESCRIPTIONS := {
	"start_gold": "Каждый уровень даёт +10 золота на старте забега",
	"extra_gravity_charge": "Каждый уровень даёт +1 к максимуму зарядов рычага",
	"shop_discount": "Каждый уровень снижает цены в магазине на 5%",
}
const ASCENSION_MAX_LEVEL := 7
const UPGRADE_MAX_LEVELS := {
	"start_gold": 3,
	"extra_gravity_charge": 2,
	"shop_discount": 3,
}

var _currency_label: Label
var _upgrades_box: VBoxContainer
var _cosmetics_box: VBoxContainer
var _ascension_label: Label
var _ascension_minus: Button
var _ascension_plus: Button
var _sound_button: Button
var _ascension_value: Label
var _current_ascension := 0
var _ascension_is_unlocked := false
var _sound_muted := false


func _ready() -> void:
	layer = 26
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
	panel.custom_minimum_size = Vector2(820.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 18))
	center.add_child(panel)
	UiStyle.attach_viewport_fit(panel, 16.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	box.add_child(top_row)
	var title := UiStyle.make_label("МАСТЕРСКАЯ", 32, UiStyle.COLOR_YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title)
	_currency_label = UiStyle.make_label("МОНЕТЫ МАСТЕРСКОЙ: 0", 22, UiStyle.COLOR_CYAN)
	_currency_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(_currency_label)
	var subtitle := UiStyle.make_label("ПОСТОЯННЫЕ УЛУЧШЕНИЯ НА ВСЕ БУДУЩИЕ ЗАБЕГИ", 14, UiStyle.COLOR_MUTED)
	box.add_child(subtitle)
	_upgrades_box = VBoxContainer.new()
	_upgrades_box.add_theme_constant_override("separation", 8)
	_upgrades_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_upgrades_box)
	box.add_child(UiStyle.make_label("КОСМЕТИКА И ТИТУЛЫ", 15, UiStyle.COLOR_CYAN))
	var cosmetics_scroll := ScrollContainer.new()
	cosmetics_scroll.custom_minimum_size = Vector2(0.0, 160.0)
	cosmetics_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cosmetics_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(cosmetics_scroll)
	_cosmetics_box = VBoxContainer.new()
	_cosmetics_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cosmetics_box.add_theme_constant_override("separation", 5)
	cosmetics_scroll.add_child(_cosmetics_box)
	var ascension_panel := PanelContainer.new()
	ascension_panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_PINK, 10))
	box.add_child(ascension_panel)
	var ascension_row := HBoxContainer.new()
	ascension_row.add_theme_constant_override("separation", 8)
	ascension_panel.add_child(ascension_row)
	_ascension_label = UiStyle.make_label("", 15, UiStyle.COLOR_WHITE)
	_ascension_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ascension_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ascension_row.add_child(_ascension_label)
	_ascension_minus = Button.new()
	_ascension_minus.text = "-"
	UiStyle.style_secondary_button(_ascension_minus, 20)
	_ascension_minus.pressed.connect(_on_ascension_minus)
	ascension_row.add_child(_ascension_minus)
	_ascension_value = UiStyle.make_label("0", 20, UiStyle.COLOR_YELLOW)
	_ascension_value.custom_minimum_size = Vector2(28.0, 0.0)
	_ascension_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ascension_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ascension_row.add_child(_ascension_value)
	_ascension_plus = Button.new()
	_ascension_plus.text = "+"
	UiStyle.style_secondary_button(_ascension_plus, 20)
	_ascension_plus.pressed.connect(_on_ascension_plus)
	ascension_row.add_child(_ascension_plus)
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	box.add_child(bottom_row)
	_sound_button = Button.new()
	_sound_button.text = "ЗВУК: ВКЛ"
	UiStyle.style_secondary_button(_sound_button, 18)
	_sound_button.pressed.connect(func() -> void: sound_toggled.emit())
	bottom_row.add_child(_sound_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ (M)"
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(close_button, 22)
	close_button.pressed.connect(_on_close_pressed)
	bottom_row.add_child(close_button)


func show_workshop(meta, muted: bool = false) -> void:
	if meta == null:
		return
	_sound_muted = muted
	if _sound_button != null:
		_sound_button.text = "ЗВУК: ВЫКЛ" if muted else "ЗВУК: ВКЛ"
	_currency_label.text = "МОНЕТЫ МАСТЕРСКОЙ: %d" % int(meta.meta_currency)
	for child in _upgrades_box.get_children():
		_upgrades_box.remove_child(child)
		child.queue_free()
	for upgrade_id in UPGRADE_ORDER:
		_upgrades_box.add_child(_build_upgrade_row(meta, upgrade_id))
	_render_cosmetics(meta)
	_current_ascension = int(meta.ascension_level)
	_ascension_is_unlocked = bool(meta.ascension_unlocked())
	_ascension_value.text = "%d / %d" % [_current_ascension, ASCENSION_MAX_LEVEL]
	if _ascension_is_unlocked:
		_ascension_label.text = "СТАВКА ПО УМОЛЧАНИЮ: A%d; ЧЕМ ВЫШЕ СТАВКА, ТЕМ СЛОЖНЕЕ: РАСТЁТ ЦЕЛЬ И ДОБАВЛЯЮТСЯ ШТРАФЫ КОЛОДЫ; ЛУЧШИЙ РЕЗУЛЬТАТ: %d ОЧКОВ" % [_current_ascension, int(meta.best_run_score)]
	else:
		_ascension_label.text = "СТАВКИ ОТКРЫВАЮТСЯ ПОСЛЕ ПОБЕДЫ НА ПРЕДЫДУЩЕЙ СТАВКЕ КОЛОДЫ; ЛУЧШИЙ РЕЗУЛЬТАТ: %d ОЧКОВ" % int(meta.best_run_score)
	_ascension_minus.disabled = not _ascension_is_unlocked or _current_ascension <= 0
	_ascension_plus.disabled = not _ascension_is_unlocked or _current_ascension >= ASCENSION_MAX_LEVEL
	visible = true


func _build_upgrade_row(meta, upgrade_id: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.make_card_style(UiStyle.COLOR_CYAN, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	row.add_child(info)
	var level: int = int(meta.upgrade_level(upgrade_id))
	var max_level: int = int(meta.upgrade_max_level(upgrade_id))
	info.add_child(UiStyle.make_label(
		"%s  %d / %d" % [str(UPGRADE_NAMES.get(upgrade_id, upgrade_id)).to_upper(), level, max_level],
		19,
		UiStyle.COLOR_WHITE
	))
	var desc := UiStyle.make_label(
		"%s (сейчас: %s)" % [
			str(UPGRADE_DESCRIPTIONS.get(upgrade_id, "")),
			_upgrade_effect_text(upgrade_id, level),
		],
		14,
		UiStyle.COLOR_MUTED
	)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	var button := Button.new()
	button.custom_minimum_size = Vector2(150.0, 0.0)
	UiStyle.style_button(button, 18)
	if level >= max_level:
		button.text = "МАКСИМУМ"
		button.disabled = true
	else:
		var cost: int = int(meta.upgrade_cost(upgrade_id))
		button.text = "КУПИТЬ %d" % cost
		button.disabled = int(meta.meta_currency) < cost
		button.tooltip_text = "Сейчас: %s; после покупки: %s" % [
			_upgrade_effect_text(upgrade_id, level),
			_upgrade_effect_text(upgrade_id, level + 1),
		]
	button.pressed.connect(func() -> void: buy_requested.emit(upgrade_id))
	row.add_child(button)
	return panel


func _upgrade_effect_text(upgrade_id: String, level: int) -> String:
	match upgrade_id:
		"start_gold":
			return "+%d золота на старте" % (level * 10)
		"extra_gravity_charge":
			return "+%d к максимуму зарядов" % level
		"shop_discount":
			return "-%d%% к ценам" % (level * 5)
	return "уровень %d" % level


func _render_cosmetics(meta) -> void:
	for child in _cosmetics_box.get_children():
		_cosmetics_box.remove_child(child)
		child.queue_free()
	for category in CosmeticCatalog.CATEGORIES:
		var header := UiStyle.make_label(_cosmetic_category_title(category), 12, UiStyle.COLOR_YELLOW)
		_cosmetics_box.add_child(header)
		var row := HFlowContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 4)
		_cosmetics_box.add_child(row)
		for item in CosmeticCatalog.all_items(category):
			row.add_child(_build_cosmetic_button(meta, category, item))
		_cosmetics_box.add_child(HSeparator.new())


func _build_cosmetic_button(meta, category: String, item: Dictionary) -> Button:
	var item_id := str(item.get("id", ""))
	var title := str(item.get("title", item_id))
	var price := int(item.get("price", 0))
	var owned := bool(meta.is_cosmetic_owned(category, item_id))
	var equipped := str(meta.get_equipped_cosmetic(category)) == item_id
	var button := Button.new()
	button.tooltip_text = str(item.get("description", ""))
	if equipped:
		button.text = "%s (ВЫБРАНО)" % title
		button.disabled = true
		UiStyle.style_secondary_button(button, 12)
	elif owned:
		button.text = title
		UiStyle.style_secondary_button(button, 12)
		button.pressed.connect(func() -> void: cosmetic_equip_requested.emit(category, item_id))
	else:
		button.text = "%s - %d" % [title, price]
		UiStyle.style_button(button, 12, UiStyle.COLOR_CYAN)
		button.disabled = int(meta.meta_currency) < price
		button.pressed.connect(func() -> void: cosmetic_buy_requested.emit(category, item_id))
	return button


func _cosmetic_category_title(category: String) -> String:
	match category:
		"palette":
			return "ПАЛИТРЫ ФИШЕК"
		"board":
			return "СКИНЫ ДОСКИ"
		"theme":
			return "ТЕМЫ ФОНА"
		"music":
			return "МУЗЫКА"
		"title":
			return "ТИТУЛЫ"
	return category.to_upper()


func hide_screen() -> void:
	visible = false


func _on_ascension_minus() -> void:
	if _ascension_is_unlocked and _current_ascension > 0:
		ascension_changed.emit(_current_ascension - 1)


func _on_ascension_plus() -> void:
	if _ascension_is_unlocked and _current_ascension < ASCENSION_MAX_LEVEL:
		ascension_changed.emit(_current_ascension + 1)


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
