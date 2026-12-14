class_name DeathScreen
extends CanvasLayer

signal restart_requested

var _title_label: Label
var _body_label: Label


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
	panel.custom_minimum_size = Vector2(560.0, 0.0)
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
	var button := Button.new()
	button.text = "НОВЫЙ ЗАБЕГ"
	UiStyle.style_button(button, 24)
	button.pressed.connect(_on_restart_pressed)
	box.add_child(button)


func show_result(result: RunResult) -> void:
	if result == null:
		return
	_title_label.text = "ПОБЕДА!" if result.victory else "ТЫ СДОХ"
	_title_label.add_theme_color_override(
		"font_color",
		UiStyle.COLOR_GREEN if result.victory else UiStyle.COLOR_PINK
	)
	var lines: Array[String] = []
	lines.append("ЭТАЖЕЙ ПРОЙДЕНО: %d" % result.floors_cleared)
	lines.append("ЗОЛОТО В КАЗНЕ: %d" % result.final_gold)
	lines.append("МЕТА-ВАЛЮТА: +%d" % result.meta_currency_gained)
	if result.unlocked_ids.is_empty():
		lines.append("НОВЫХ РАЗБЛОКИРОВОК НЕТ")
	else:
		var unlocked_names: Array[String] = []
		for unlocked_id in result.unlocked_ids:
			var card := CardCatalog.get_card(unlocked_id)
			if card != null:
				unlocked_names.append(card.display_name.to_upper())
			else:
				unlocked_names.append(String(unlocked_id).to_upper())
		lines.append("РАЗБЛОКИРОВАНО: " + ", ".join(unlocked_names))
	if not result.discovered_mutations.is_empty():
		lines.append("ОТКРЫТО МУТАЦИЙ: %d" % result.discovered_mutations.size())
	_body_label.text = "\n".join(lines)
	visible = true


func hide_screen() -> void:
	visible = false


func _on_restart_pressed() -> void:
	restart_requested.emit()
