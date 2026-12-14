class_name UiStyle
extends RefCounted

const COLOR_BG := Color(0.075, 0.03, 0.16, 0.97)
const COLOR_CYAN := Color(0.0, 0.88, 1.0, 1.0)
const COLOR_PINK := Color(1.0, 0.12, 0.9, 1.0)
const COLOR_YELLOW := Color(1.0, 0.94, 0.16, 1.0)
const COLOR_GREEN := Color(0.3, 1.0, 0.4, 1.0)
const COLOR_RED := Color(1.0, 0.3, 0.4, 1.0)
const COLOR_WHITE := Color(0.95, 0.93, 1.0, 1.0)
const COLOR_MUTED := Color(0.7, 0.66, 0.86, 1.0)
const COLOR_DARK := Color(0.07, 0.03, 0.15, 1.0)


static func make_panel_style(border_color: Color, radius: int = 16, margin: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_BG
	style.border_color = border_color
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = 6
	style.shadow_color = Color(0.01, 0.0, 0.04, 0.85)
	style.shadow_size = 1
	style.shadow_offset = Vector2(7, 7)
	style.content_margin_left = float(margin)
	style.content_margin_right = float(margin)
	style.content_margin_top = float(margin)
	style.content_margin_bottom = float(margin)
	return style


static func make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func style_button(button: Button, font_size: int = 24) -> void:
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", COLOR_DARK)
	button.add_theme_color_override("font_hover_color", COLOR_DARK)
	button.add_theme_color_override("font_pressed_color", COLOR_DARK)
	button.add_theme_color_override("font_focus_color", COLOR_DARK)
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.5, 0.68, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = COLOR_YELLOW
	normal.border_color = COLOR_DARK
	normal.border_width_left = 2
	normal.border_width_top = 2
	normal.border_width_right = 2
	normal.border_width_bottom = 2
	normal.corner_radius_top_left = 12
	normal.corner_radius_top_right = 12
	normal.corner_radius_bottom_right = 12
	normal.corner_radius_bottom_left = 12
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0
	normal.shadow_color = Color(0.01, 0.0, 0.04, 0.85)
	normal.shadow_size = 1
	normal.shadow_offset = Vector2(4, 4)
	var hover := normal.duplicate()
	hover.bg_color = COLOR_CYAN
	var pressed := normal.duplicate()
	pressed.bg_color = COLOR_GREEN
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.24, 0.2, 0.38, 1.0)
	disabled.border_color = Color(0.42, 0.36, 0.58, 1.0)
	disabled.shadow_size = 0
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", empty)


static func make_dim_rect() -> ColorRect:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.01, 0.07, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	return dim


static func clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
