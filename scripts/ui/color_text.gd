class_name ColorText
extends RefCounted

const RAINBOW_COLORS: Array[Color] = [
	Color(1.0, 0.45, 0.5, 1.0),
	Color(1.0, 0.68, 0.34, 1.0),
	Color(1.0, 0.92, 0.46, 1.0),
	Color(0.56, 0.95, 0.58, 1.0),
	Color(0.46, 0.88, 1.0, 1.0),
	Color(0.68, 0.64, 1.0, 1.0),
	Color(0.96, 0.6, 0.98, 1.0),
]

const OUTLINE_COLOR := Color(0.02, 0.015, 0.05, 0.96)
const COLOR_CHIPS := Color(0.62, 0.88, 1.0, 1.0)
const COLOR_MULT := Color(1.0, 0.56, 0.58, 1.0)
const COLOR_GOLD := Color(1.0, 0.84, 0.48, 1.0)
const LIGHT_RAINBOW_COLORS: Array[Color] = [
	Color(0.68, 0.14, 0.24, 1.0),
	Color(0.78, 0.38, 0.08, 1.0),
	Color(0.58, 0.45, 0.05, 1.0),
	Color(0.1, 0.52, 0.28, 1.0),
	Color(0.1, 0.42, 0.66, 1.0),
	Color(0.38, 0.26, 0.68, 1.0),
	Color(0.58, 0.2, 0.56, 1.0),
]


static func make_label(
	text: String,
	font_size: int,
	base_color: Color = Color(0.98, 0.97, 1.0, 1.0),
	light_background: bool = false
) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size)
	label.add_theme_color_override("default_color", base_color)
	label.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.02, 0.65))
	label.text = colorize(text, light_background)
	return label


static func set_plain_text(label: RichTextLabel, text: String) -> void:
	if label == null:
		return
	label.text = colorize(text)


static func colorize(text: String, light_background: bool = false) -> String:
	if text.is_empty():
		return text
	var result := ""
	var word := ""
	var index := 0
	var length := text.length()
	while index < length:
		var code := text.unicode_at(index)
		if _is_word_char(code):
			word += text.substr(index, 1)
			index += 1
			continue
		if not word.is_empty():
			result += _colorize_word(word, light_background)
			word = ""
		result += _escape_char(text.substr(index, 1))
		index += 1
	if not word.is_empty():
		result += _colorize_word(word, light_background)
	return result


static func _is_word_char(code: int) -> bool:
	if code >= 0x410 and code <= 0x44F:
		return true
	if code == 0x401 or code == 0x451:
		return true
	if code >= 65 and code <= 90:
		return true
	if code >= 97 and code <= 122:
		return true
	if code >= 48 and code <= 57:
		return true
	return false


static func _escape_char(character: String) -> String:
	if character == "[":
		return "[lb]"
	return character


static func _colorize_word(word: String, light_background: bool = false) -> String:
	var upper := word.to_upper()
	var word_color := _word_color(upper, light_background)
	if word_color == Color(-1.0, -1.0, -1.0, 1.0):
		return word
	if upper.begins_with("РАДУЖ"):
		return _rainbow_word(word, light_background)
	return "[color=#%s]%s[/color]" % [word_color.to_html(false), word]


static func _word_color(upper: String, light_background: bool = false) -> Color:
	if light_background:
		return _light_word_color(upper)
	if upper.begins_with("КРАСН"):
		return PieceVisual.color_for(GridManager.PieceType.RED).lightened(0.32)
	if upper.begins_with("СИНИ") or upper.begins_with("СИНЯ") or upper.begins_with("СИНЕГ") \
			or upper.begins_with("СИНЮ") or upper.begins_with("СИНИМ"):
		return PieceVisual.color_for(GridManager.PieceType.BLUE).lightened(0.3)
	if upper.begins_with("ЗЕЛЕН") or upper.begins_with("ЗЕЛЁН"):
		return PieceVisual.color_for(GridManager.PieceType.GREEN).lightened(0.3)
	if upper.begins_with("ЖЕЛТ") or upper.begins_with("ЖЁЛТ"):
		return PieceVisual.color_for(GridManager.PieceType.YELLOW).lightened(0.22)
	if upper.begins_with("ФИОЛЕТ"):
		return PieceVisual.color_for(GridManager.PieceType.PURPLE).lightened(0.32)
	if upper.begins_with("ОРАНЖ"):
		return PieceVisual.color_for(GridManager.PieceType.ORANGE).lightened(0.26)
	if upper.begins_with("СИЛА") or upper.begins_with("СИЛЫ") or upper.begins_with("СИЛУ") \
			or upper.begins_with("ЧИП"):
		return COLOR_CHIPS
	if upper.begins_with("МНОЖ"):
		return COLOR_MULT
	if upper.begins_with("ЗОЛОТ"):
		return COLOR_GOLD
	if upper.begins_with("ЦЕЛЬ") or upper.begins_with("ЦЕЛИ"):
		return COLOR_GOLD
	return Color(-1.0, -1.0, -1.0, 1.0)


static func _light_word_color(upper: String) -> Color:
	if upper.begins_with("КРАСН"):
		return PieceVisual.color_for(GridManager.PieceType.RED).darkened(0.24)
	if upper.begins_with("СИНИ") or upper.begins_with("СИНЯ") or upper.begins_with("СИНЕГ") \
			or upper.begins_with("СИНЮ") or upper.begins_with("СИНИМ"):
		return PieceVisual.color_for(GridManager.PieceType.BLUE).darkened(0.28)
	if upper.begins_with("ЗЕЛЕН") or upper.begins_with("ЗЕЛЁН"):
		return PieceVisual.color_for(GridManager.PieceType.GREEN).darkened(0.32)
	if upper.begins_with("ЖЕЛТ") or upper.begins_with("ЖЁЛТ"):
		return PieceVisual.color_for(GridManager.PieceType.YELLOW).darkened(0.52)
	if upper.begins_with("ФИОЛЕТ"):
		return PieceVisual.color_for(GridManager.PieceType.PURPLE).darkened(0.3)
	if upper.begins_with("ОРАНЖ"):
		return PieceVisual.color_for(GridManager.PieceType.ORANGE).darkened(0.36)
	if upper.begins_with("СИЛА") or upper.begins_with("СИЛЫ") or upper.begins_with("СИЛУ") \
			or upper.begins_with("ЧИП"):
		return Color(0.08, 0.38, 0.56, 1.0)
	if upper.begins_with("МНОЖ"):
		return Color(0.68, 0.14, 0.24, 1.0)
	if upper.begins_with("ЗОЛОТ"):
		return Color(0.58, 0.42, 0.05, 1.0)
	if upper.begins_with("ЦЕЛЬ") or upper.begins_with("ЦЕЛИ"):
		return Color(0.58, 0.42, 0.05, 1.0)
	return Color(-1.0, -1.0, -1.0, 1.0)


static func _rainbow_word(word: String, light_background: bool = false) -> String:
	var palette := LIGHT_RAINBOW_COLORS if light_background else RAINBOW_COLORS
	var result := ""
	for index in word.length():
		var color := palette[index % palette.size()]
		result += "[color=#%s]%s[/color]" % [color.to_html(false), _escape_char(word.substr(index, 1))]
	return result


static func color_symbol(piece_type: int) -> String:
	match piece_type:
		GridManager.PieceType.RED:
			return "●"
		GridManager.PieceType.BLUE:
			return "◆"
		GridManager.PieceType.GREEN:
			return "▲"
		GridManager.PieceType.YELLOW:
			return "⬢"
		GridManager.PieceType.PURPLE:
			return "◆"
		GridManager.PieceType.ORANGE:
			return "◉"
	return "★"


static func color_symbol_colored(piece_type: int) -> String:
	var symbol := color_symbol(piece_type)
	if piece_type < 0:
		return "[color=#%s]%s[/color]" % [
			RAINBOW_COLORS[4].to_html(false),
			symbol,
		]
	var color := PieceVisual.color_for(piece_type).lightened(0.28)
	return "[color=#%s]%s[/color]" % [color.to_html(false), symbol]


static func color_name_with_symbol(piece_type: int, name: String) -> String:
	return "%s %s" % [color_symbol_colored(piece_type), name]
