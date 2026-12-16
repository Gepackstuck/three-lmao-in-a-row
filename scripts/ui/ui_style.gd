class_name UiStyle
extends RefCounted

const COLOR_BG := Color(0.035, 0.03, 0.08, 0.98)
const COLOR_PANEL := Color(0.045, 0.04, 0.105, 0.58)
const COLOR_CARD := Color(0.075, 0.062, 0.155, 0.54)
const COLOR_CYAN := Color(0.58, 0.86, 1.0, 1.0)
const COLOR_PINK := Color(1.0, 0.52, 0.84, 1.0)
const COLOR_YELLOW := Color(1.0, 0.81, 0.46, 1.0)
const COLOR_GOLD_BRIGHT := Color(1.0, 0.9, 0.65, 1.0)
const COLOR_GREEN := Color(0.66, 0.96, 0.7, 1.0)
const COLOR_RED := Color(1.0, 0.5, 0.54, 1.0)
const COLOR_WHITE := Color(0.98, 0.97, 1.0, 1.0)
const COLOR_MUTED := Color(0.78, 0.76, 0.93, 1.0)
const COLOR_DARK := Color(0.07, 0.045, 0.11, 1.0)


static func make_panel_style(border_color: Color, radius: int = 16, margin: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_PANEL
	style.border_color = Color(border_color.r, border_color.g, border_color.b, 0.62)
	style.border_width_left = 1
	style.border_width_top = 2
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	style.shadow_color = Color(0.0, 0.0, 0.025, 0.62)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 5)
	style.content_margin_left = float(margin)
	style.content_margin_right = float(margin)
	style.content_margin_top = float(margin - 2)
	style.content_margin_bottom = float(margin - 2)
	return style


static func make_card_style(accent_color: Color, margin: int = 14) -> StyleBoxFlat:
	var style := make_panel_style(accent_color, 14, margin)
	style.bg_color = COLOR_CARD
	style.border_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.72)
	style.border_width_top = 2
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 4)
	return style


static func make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func style_button(button: Button, font_size: int = 24, accent_color: Color = COLOR_YELLOW) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", COLOR_DARK)
	button.add_theme_color_override("font_hover_color", COLOR_DARK)
	button.add_theme_color_override("font_pressed_color", COLOR_DARK)
	button.add_theme_color_override("font_focus_color", COLOR_DARK)
	button.add_theme_color_override("font_disabled_color", Color(0.52, 0.49, 0.68, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = accent_color
	var border := accent_color.lightened(0.55)
	border.a = 0.65
	normal.border_color = border
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.corner_radius_top_left = 10
	normal.corner_radius_top_right = 10
	normal.corner_radius_bottom_right = 10
	normal.corner_radius_bottom_left = 10
	normal.content_margin_left = 18.0
	normal.content_margin_right = 18.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0
	normal.shadow_color = Color(0.0, 0.0, 0.02, 0.6)
	normal.shadow_size = 2
	normal.shadow_offset = Vector2(0, 4)
	var hover := normal.duplicate()
	hover.bg_color = accent_color.lightened(0.2)
	hover.shadow_offset = Vector2(0, 5)
	var pressed := normal.duplicate()
	pressed.bg_color = accent_color.darkened(0.16)
	pressed.content_margin_top = 11.0
	pressed.content_margin_bottom = 9.0
	pressed.shadow_size = 1
	pressed.shadow_offset = Vector2(0, 2)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.145, 0.13, 0.245, 1.0)
	disabled.border_color = Color(0.3, 0.27, 0.44, 1.0)
	disabled.shadow_size = 0
	disabled.shadow_offset = Vector2.ZERO
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", empty)
	attach_hover_lift(button, 1.045)


static func attach_hover_lift(control: Control, scale_up: float = 1.045) -> void:
	if control == null:
		return
	control.mouse_entered.connect(func() -> void:
		_tween_control_scale(control, scale_up)
		_play_ui_sound(control, &"play_hover")
	)
	control.mouse_exited.connect(func() -> void: _tween_control_scale(control, 1.0))
	control.pressed.connect(func() -> void:
		_tween_control_scale(control, 1.0)
		_play_ui_sound(control, &"play_ui_click")
	)


static func attach_viewport_fit(panel: Control, margin: float = 18.0) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	if panel.has_meta("viewport_fit_base"):
		return
	panel.set_meta("viewport_fit_base", panel.custom_minimum_size)
	panel.set_meta("viewport_fit_margin", margin)
	panel.set_meta("viewport_fit_scale", 1.0)
	attach_glass_trim(panel, COLOR_CYAN)
	var proxy := ViewportFit.new()
	proxy.name = "ViewportFit"
	panel.add_child(proxy)
	proxy.setup(panel, margin)


static func apply_viewport_fit(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var proxy_value: Variant = panel.get_node_or_null("ViewportFit")
	if proxy_value is ViewportFit:
		var proxy: ViewportFit = proxy_value
		proxy.apply_now()


static func play_panel_intro(panel: Control) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var proxy_value: Variant = panel.get_node_or_null("ViewportFit")
	if proxy_value is ViewportFit:
		var proxy: ViewportFit = proxy_value
		proxy.play_intro()
		return
	panel.pivot_offset = panel.size * 0.5
	panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	panel.scale = Vector2(0.94, 0.94)
	var tween := panel.create_tween()
	tween.set_parallel(true)
	tween.tween_property(panel, "modulate", Color.WHITE, 0.22) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


static func _play_ui_sound(control: Control, method_name: StringName) -> void:
	if control == null or not control.is_inside_tree():
		return
	var main := control.get_tree().root.get_node_or_null("Main")
	if main == null:
		return
	var sfx := main.get_node_or_null("SfxDirector")
	if sfx != null and sfx.has_method(method_name):
		sfx.call(method_name)


static func _tween_control_scale(control: Control, target_scale: float) -> void:
	if control == null or not is_instance_valid(control):
		return
	control.pivot_offset = control.size * 0.5
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE * target_scale, 0.16) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


static func style_secondary_button(button: Button, font_size: int = 16) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color(0.9, 0.88, 0.98, 1.0))
	button.add_theme_color_override("font_hover_color", COLOR_GOLD_BRIGHT)
	button.add_theme_color_override("font_pressed_color", COLOR_GOLD_BRIGHT)
	button.add_theme_color_override("font_focus_color", Color(0.9, 0.88, 0.98, 1.0))
	button.add_theme_color_override("font_disabled_color", Color(0.42, 0.4, 0.58, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.1, 0.085, 0.2, 1.0)
	normal.border_color = Color(0.45, 0.41, 0.72, 1.0)
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.corner_radius_top_left = 9
	normal.corner_radius_top_right = 9
	normal.corner_radius_bottom_right = 9
	normal.corner_radius_bottom_left = 9
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0
	normal.shadow_color = Color(0.0, 0.0, 0.02, 0.45)
	normal.shadow_size = 1
	normal.shadow_offset = Vector2(0, 2)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.14, 0.115, 0.27, 1.0)
	hover.border_color = Color(COLOR_YELLOW.r, COLOR_YELLOW.g, COLOR_YELLOW.b, 0.7)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.06, 0.05, 0.12, 1.0)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.075, 0.065, 0.145, 1.0)
	disabled.border_color = Color(0.27, 0.24, 0.42, 1.0)
	disabled.shadow_size = 0
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", empty)
	attach_hover_lift(button, 1.04)


static func make_dim_rect() -> ColorRect:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.012, 0.01, 0.035, 0.48)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	return dim


static func format_number(value: int) -> String:
	var text := str(absi(value))
	var result := ""
	var digits := 0
	for index in range(text.length() - 1, -1, -1):
		if digits > 0 and digits % 3 == 0:
			result = " " + result
		result = text.substr(index, 1) + result
		digits += 1
	if value < 0:
		return "-" + result
	return result


static func clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


static func body_font() -> Font:
	return preload("res://assets/ui/body_font.tres")


static func brand_font() -> Font:
	return preload("res://assets/ui/brand_font.tres")


static func card_accent(piece_type: int, fallback: Color = COLOR_YELLOW) -> Color:
	if piece_type >= 0:
		return PieceVisual.color_for(piece_type).lightened(0.18)
	if piece_type == CardResource.ANY_COLOR:
		return Color(0.72, 0.58, 1.0, 1.0)
	return fallback


static func relic_accent(relic: RelicResource, fallback: Color = COLOR_CYAN) -> Color:
	var piece_type := RelicEffects.target_color(relic)
	if piece_type >= 0:
		return PieceVisual.color_for(piece_type).lightened(0.18)
	return fallback


static func attach_glass_trim(panel: Control, accent: Color) -> void:
	if panel.has_node("GlassTrim"):
		return
	var trim := preload("res://scripts/ui/glass_trim.gd").new()
	trim.name = "GlassTrim"
	trim.accent = accent
	panel.add_child(trim)


static func format_multiplier(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return format_number(int(value))
	return ("%.2f" % value).trim_suffix("0").trim_suffix("0").trim_suffix(".")
