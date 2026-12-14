class_name DeathScreen
extends CanvasLayer

signal restart_requested
signal workshop_requested
signal daily_requested

var _title_label: Label
var _body_label: Label
var _workshop_button: Button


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
	panel.custom_minimum_size = Vector2(620.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(UiStyle.COLOR_YELLOW, 18, 24))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	_title_label = UiStyle.make_label("ЗАБЕГ ОКОНЧЕН", 32, UiStyle.COLOR_YELLOW)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_title_label)
	_body_label = UiStyle.make_label("", 18, UiStyle.COLOR_WHITE)
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_body_label)
	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 12)
	box.add_child(buttons_row)
	_workshop_button = Button.new()
	_workshop_button.text = "МАСТЕРСКАЯ"
	UiStyle.style_secondary_button(_workshop_button, 18)
	_workshop_button.pressed.connect(func() -> void: workshop_requested.emit())
	buttons_row.add_child(_workshop_button)
	var daily_button := Button.new()
	daily_button.text = "ДЕЙЛИ-ЗАБЕГ"
	UiStyle.style_secondary_button(daily_button, 18)
	daily_button.pressed.connect(func() -> void: daily_requested.emit())
	buttons_row.add_child(daily_button)
	var button := Button.new()
	button.text = "НОВЫЙ ЗАБЕГ"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.style_button(button, 22)
	button.pressed.connect(_on_restart_pressed)
	buttons_row.add_child(button)


func show_result(result: RunResult) -> void:
	if result == null:
		return
	_title_label.text = "ПОБЕДА!" if result.victory else "ЦЕЛЬ НЕ ВЗЯТА"
	_title_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_GREEN if result.victory else UiStyle.COLOR_PINK
	)
	var lines: Array[String] = []
	lines.append("ЭТАЖЕЙ ПРОЙДЕНО: %d" % result.floors_cleared)
	lines.append("ОЧКОВ ЗА ЗАБЕГ: %d" % result.final_score)
	lines.append("ЗОЛОТО В КАЗНЕ: %d" % result.final_gold)
	lines.append("МЕТА-ВАЛЮТА: +%d" % result.meta_currency_gained)
	var deck_names: Array[String] = []
	var final_deck: Array = result.final_state.get("deck", [])
	for card_id in final_deck:
		var card := CardCatalog.get_card(StringName(str(card_id)))
		if card != null and not deck_names.has(card.display_name):
			deck_names.append(card.display_name)
	if not deck_names.is_empty():
		lines.append("КОЛОДА: " + ", ".join(deck_names))
	var relic_names: Array[String] = []
	var final_relics: Array = result.final_state.get("relic_ids", [])
	for relic_id in final_relics:
		var relic := RelicEffects.get_relic(StringName(str(relic_id)))
		if relic != null:
			relic_names.append(relic.display_name)
	if not relic_names.is_empty():
		lines.append("РЕЛИКВИИ: " + ", ".join(relic_names))
	_body_label.text = "\n".join(lines)
	visible = true


func hide_screen() -> void:
	visible = false


func _on_restart_pressed() -> void:
	restart_requested.emit()
