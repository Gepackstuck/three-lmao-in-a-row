class_name CardView
extends PanelContainer

signal reorder_requested(from_index: int, to_index: int)

## A physical card: both faces share one fixed rectangle. Flipping cannot reflow a hand.
var _accent: Color
var _compact := false
var _narrow := false
var _face: Control
var _front: VBoxContainer
var _back: VBoxContainer
var _back_hint: Label
var _flipped := false
var _flipping := false
var _flip_tween: Tween
var _hover_fx: CardHoverFx
var _drag_index := -1
var _drag_group := ""
var _title := ""
var _data: Dictionary
var _pinned := false
var _hovered := false
var _hover_flip_enabled := true
var _hover_flip_suppressed := false


func setup(data: Dictionary) -> CardView:
	_data = data
	_drag_index = int(data.get("drag_index", -1))
	_drag_group = str(data.get("drag_group", ""))
	_compact = bool(data.get("compact", false))
	var small := bool(data.get("small", false))
	_accent = data.get("accent", UiStyle.COLOR_YELLOW)
	var default_width := 112.0 if small else (146.0 if _compact else 208.0)
	var default_height := 154.0 if small else (210.0 if _compact else 286.0)
	var width := float(data.get("width", default_width))
	var height := float(data.get("height", default_height))
	_narrow = width <= 116.0
	custom_minimum_size = Vector2(width, height)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL if bool(data.get("expand", false)) else Control.SIZE_SHRINK_CENTER
	var style := UiStyle.make_card_style(_accent, 6)
	style.bg_color = Color("eee2ca")
	style.border_color = _accent.lightened(0.35)
	style.border_width_left = 3
	style.border_width_right = 3
	style.border_width_top = 3
	style.border_width_bottom = 3
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.6)
	style.shadow_size = 3
	style.shadow_offset = Vector2(2, 5)
	add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2 if _narrow else 3)
	add_child(box)
	_face = Control.new()
	_face.custom_minimum_size = Vector2(width - 18.0, 0.0)
	_face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_face)
	_front = VBoxContainer.new()
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.add_theme_constant_override("separation", 2 if _narrow else 3)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_child(_front)
	var ink := Color("252139")
	var kind_text := str(data.get("kind", ""))
	if not kind_text.is_empty():
		var kind_panel := PanelContainer.new()
		kind_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kind_style := StyleBoxFlat.new()
		kind_style.bg_color = Color(0.08, 0.07, 0.16, 0.94)
		kind_style.border_color = Color(_accent.r, _accent.g, _accent.b, 0.85)
		kind_style.border_width_left = 2
		kind_style.border_width_right = 2
		kind_style.border_width_top = 1
		kind_style.border_width_bottom = 1
		kind_style.corner_radius_top_left = 5
		kind_style.corner_radius_top_right = 5
		kind_style.corner_radius_bottom_left = 5
		kind_style.corner_radius_bottom_right = 5
		kind_style.content_margin_left = 4.0
		kind_style.content_margin_right = 4.0
		kind_style.content_margin_top = 1.0
		kind_style.content_margin_bottom = 1.0
		kind_panel.add_theme_stylebox_override("panel", kind_style)
		var kind_size := 8 if _narrow else (8 if _compact else 10)
		var kind_label := UiStyle.make_label(kind_text, kind_size, _accent.lightened(0.5))
		kind_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kind_label.add_theme_constant_override("outline_size", 0)
		kind_label.add_theme_constant_override("shadow_offset_x", 0)
		kind_label.add_theme_constant_override("shadow_offset_y", 0)
		kind_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
		kind_panel.add_child(kind_label)
		_front.add_child(kind_panel)
	var title := str(data.get("title", "КАРТА"))
	_title = title
	var heading_size := 9 if _narrow else (10 if small else (11 if _compact else 14))
	var heading := UiStyle.make_label(title, heading_size, ink)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.custom_minimum_size.y = 24.0 if _narrow else (25.0 if small else (32.0 if _compact else 42.0))
	heading.max_lines_visible = 2
	heading.add_theme_font_override("font", UiStyle.body_font())
	heading.add_theme_constant_override("outline_size", 0)
	heading.add_theme_constant_override("shadow_offset_x", 0)
	heading.add_theme_constant_override("shadow_offset_y", 0)
	heading.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	_front.add_child(heading)
	var art_height := 40.0 if _narrow else 40.0
	var art := CardArt.new().setup(StringName(str(data.get("card_id", ""))), int(data.get("icon_color", -1)), int(data.get("tier", 0)), StringName(str(data.get("effect_type", ""))), _accent, art_height)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_front.add_child(art)
	var face_min_height := heading.custom_minimum_size.y + art_height
	var face_items := 2
	if not kind_text.is_empty():
		face_min_height += 14.0 if _narrow else (16.0 if _compact else 20.0)
		face_items += 1
	face_min_height += float(maxi(face_items - 1, 0)) * (2.0 if _narrow else 3.0)
	_face.custom_minimum_size = Vector2(width - 18.0, face_min_height)
	_back = VBoxContainer.new()
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.add_theme_constant_override("separation", 3 if _narrow else 5)
	_back.visible = false
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.add_child(_back)
	var back_caption := "ЭФФЕКТ КАРТЫ"
	if kind_text.contains("РЕЛИКВИЯ"):
		back_caption = "ЭФФЕКТ РЕЛИКВИИ"
	elif kind_text.contains("УЛУЧШЕНИЕ"):
		back_caption = "УЛУЧШЕНИЕ КАРТЫ"
	var back_title := UiStyle.make_label(back_caption, 9 if _narrow else (10 if _compact else 14), ink)
	back_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	back_title.clip_text = true
	back_title.add_theme_constant_override("outline_size", 0)
	back_title.add_theme_constant_override("shadow_offset_x", 0)
	back_title.add_theme_constant_override("shadow_offset_y", 0)
	_back.add_child(back_title)
	var text_scroll := ScrollContainer.new()
	text_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	text_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_back.add_child(text_scroll)
	var body := _description_body(data)
	var description_size := 8 if _narrow else (9 if small else (10 if _compact else 12))
	var description := ColorText.make_label(body, description_size, ink, true)
	description.add_theme_font_override("normal_font", UiStyle.body_font())
	description.add_theme_font_override("bold_font", UiStyle.body_font())
	description.add_theme_constant_override("outline_size", 0)
	description.add_theme_constant_override("shadow_offset_x", 0)
	description.add_theme_constant_override("shadow_offset_y", 0)
	description.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.0))
	description.add_theme_constant_override("line_separation", 2 if _narrow else 3)
	text_scroll.add_child(description)
	var flip_button := Button.new()
	flip_button.name = "FlipCard"
	flip_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for state in ["normal", "hover", "pressed", "focus"]:
		flip_button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	flip_button.focus_mode = Control.FOCUS_NONE
	flip_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flip_button.pressed.connect(flip)
	flip_button.set_drag_forwarding(_get_drag_data, _can_drop_data, _drop_data)
	flip_button.gui_input.connect(func(event: InputEvent) -> void:
		if _flipped and event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				text_scroll.scroll_vertical += 28
				flip_button.accept_event()
			elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
				text_scroll.scroll_vertical -= 28
				flip_button.accept_event()
	)
	_face.add_child(flip_button)
	# Scroll gestures reach the description; clicks anywhere on the face turn it over.
	var count := int(data.get("count", 0))
	if count > 1:
		var count_label := UiStyle.make_label("КОПИЙ: %d" % count, 10, ink)
		count_label.add_theme_constant_override("outline_size", 0)
		box.add_child(count_label)
	var top_actions: Array = data.get("top_actions", [])
	if not top_actions.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		box.add_child(row)
		for action in top_actions:
			row.add_child(_build_action_button(action, true))
	var actions: Array = data.get("actions", [])
	for action in actions:
		box.add_child(_build_action_button(action, false))
	if bool(data.get("hover", true)):
		_hover_fx = CardHoverFx.new()
		add_child(_hover_fx)
		_hover_fx.setup(self, _accent, bool(data.get("foil", false)), float(data.get("intro_delay", 0.0)))
	_hover_flip_enabled = bool(data.get("hover_flip", true))
	set_process(_hover_flip_enabled)
	return self


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		if _hovered:
			_hovered = false
			_hover_flip_suppressed = false
			_refresh_face()
		return
	var inside := get_global_rect().has_point(get_global_mouse_position())
	if inside == _hovered:
		return
	_hovered = inside
	if not inside:
		_hover_flip_suppressed = false
	_refresh_face()


func _refresh_face() -> void:
	var show_back := _pinned or (_hovered and not _hover_flip_suppressed)
	if _back_hint != null:
		_back_hint.text = "НАЖМИ: ИЛЛЮСТРАЦИЯ" if _pinned else "НАЖМИ: ЗАКРЕПИТЬ"
	_set_flipped_state(show_back)


func flip() -> void:
	_pinned = not _pinned
	_hover_flip_suppressed = not _pinned and _hovered
	_refresh_face()


func _set_flipped_state(show_back: bool) -> void:
	if _flipped == show_back and not _flipping:
		return
	if _flipping:
		if _flip_tween != null and _flip_tween.is_valid():
			_flip_tween.kill()
		_flipping = false
		_face.scale.x = 1.0
		_front.visible = not _flipped
		_back.visible = _flipped
	if _flipped == show_back:
		return
	_flipping = true
	_face.pivot_offset = _face.size * 0.5
	_flip_tween = create_tween()
	_flip_tween.tween_property(_face, "scale:x", 0.0, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(func() -> void:
		_flipped = show_back
		_front.visible = not _flipped
		_back.visible = _flipped
	)
	_flip_tween.tween_property(_face, "scale:x", 1.0, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_callback(func() -> void: _flipping = false)


static func _description_body(data: Dictionary) -> String:
	var description := str(data.get("description", ""))
	var details: Array[String] = []
	for key in ["synergy", "impact"]:
		var line := str(data.get(key, ""))
		if not line.is_empty():
			details.append(line)
	if details.is_empty():
		return description
	if description.is_empty():
		return "\n".join(details)
	return description + "\n\n" + "\n".join(details)


func _build_action_button(action: Dictionary, compact_button: bool) -> Button:
	var button := Button.new()
	button.text = str(action.get("text", ""))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	var font_size := int(action.get("font_size", 11 if _compact else 14))
	UiStyle.style_button(button, font_size, action.get("accent", _accent))
	if compact_button:
		UiStyle.style_secondary_button(button, font_size)
	if action.has("padding_x") or action.has("padding_y"):
		var padding_x := float(action.get("padding_x", 6.0))
		var padding_y := float(action.get("padding_y", 4.0))
		for state in ["normal", "hover", "pressed", "disabled"]:
			var box := button.get_theme_stylebox(state)
			if box is StyleBoxFlat:
				var flat: StyleBoxFlat = box.duplicate()
				flat.content_margin_left = padding_x
				flat.content_margin_right = padding_x
				flat.content_margin_top = padding_y
				flat.content_margin_bottom = padding_y
				button.add_theme_stylebox_override(state, flat)
	button.disabled = bool(action.get("disabled", false))
	var callback: Callable = action.get("callback", Callable())
	if callback.is_valid():
		button.pressed.connect(callback)
	return button


func _get_drag_data(_position: Vector2) -> Variant:
	if _drag_index < 0 or _drag_group.is_empty():
		return null
	var preview := CardView.new().setup({
		"small": true, "compact": true, "hover": false, "hover_flip": false,
		"title": _title, "card_id": _data.get("card_id", ""),
		"accent": _accent, "icon_color": _data.get("icon_color", -1),
	})
	preview.rotation = -0.08
	set_drag_preview(preview)
	return {"card_index": _drag_index, "card_group": _drag_group}


func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return _drag_index >= 0 and data is Dictionary and data.get("card_group", "") == _drag_group and int(data.get("card_index", -1)) >= 0 and int(data.get("card_index", -1)) != _drag_index


func _drop_data(_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_position, data):
		reorder_requested.emit(int(data["card_index"]), _drag_index)
