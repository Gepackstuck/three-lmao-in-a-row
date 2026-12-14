class_name CardHoverFx
extends Node

const SHEEN_SHADER: Shader = preload("res://assets/shaders/ui_sheen.gdshader")
const HOVER_SCALE := 1.06
const HOVER_TWIST := 0.075
const HOVER_BRIGHTEN := Color(1.05, 1.04, 1.02, 1.0)
const INTRO_DURATION := 0.28
const INTRO_SHRINK := 0.08
const INTRO_TILT := 0.04

var _card: Control
var _sheen: ShaderMaterial
var _hover := 0.0
var _mouse_uv := Vector2(0.5, 0.5)
var _intro := 0.0
var _intro_delay := 0.0
var _hovered_inside := false


func setup(
	card: Control,
	accent: Color = Color(1.0, 0.94, 0.78, 1.0),
	foil: bool = false,
	intro_delay: float = 0.0
) -> void:
	_card = card
	_intro_delay = maxf(intro_delay, 0.0)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var overlay := ColorRect.new()
	overlay.name = "Sheen"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.color = Color.WHITE
	_sheen = ShaderMaterial.new()
	_sheen.shader = SHEEN_SHADER
	_sheen.set_shader_parameter(&"sheen_color", accent.lightened(0.45))
	_sheen.set_shader_parameter(&"foil", 1.0 if foil else 0.0)
	overlay.material = _sheen
	card.add_child(overlay)
	card.modulate.a = 0.0


func _process(delta: float) -> void:
	if _card == null or not is_instance_valid(_card):
		return
	if not _card.is_visible_in_tree():
		if _hover > 0.001:
			_hover = move_toward(_hover, 0.0, delta * 8.0)
			_apply()
		return
	if _intro < 1.0:
		if _intro_delay > 0.0:
			_intro_delay = maxf(_intro_delay - delta, 0.0)
		else:
			_intro = minf(_intro + delta / INTRO_DURATION, 1.0)
	var mouse := _card.get_global_mouse_position()
	var rect := _card.get_global_rect()
	var inside := rect.has_point(mouse)
	_hover = move_toward(_hover, 1.0 if inside else 0.0, delta * (9.0 if inside else 6.0))
	if inside:
		if not _hovered_inside:
			_play_hover_sound()
		var uv := Vector2(
			clampf((mouse.x - rect.position.x) / maxf(rect.size.x, 1.0), 0.0, 1.0),
			clampf((mouse.y - rect.position.y) / maxf(rect.size.y, 1.0), 0.0, 1.0)
		)
		_mouse_uv = _mouse_uv.lerp(uv, clampf(delta * 12.0, 0.0, 1.0))
	_hovered_inside = inside
	_apply()


func _play_hover_sound() -> void:
	if _card == null or not _card.is_inside_tree():
		return
	var main := _card.get_tree().root.get_node_or_null("Main")
	if main == null:
		return
	var sfx := main.get_node_or_null("SfxDirector")
	if sfx != null and sfx.has_method("play_hover"):
		sfx.play_hover()


func _apply() -> void:
	if _sheen != null:
		_sheen.set_shader_parameter(&"hover", _hover)
		_sheen.set_shader_parameter(&"mouse_uv", _mouse_uv)
	var eased_intro := 1.0 - pow(1.0 - _intro, 3.0)
	_card.pivot_offset = _card.size * 0.5
	var hover_scale := 1.0 + (HOVER_SCALE - 1.0) * _hover
	_card.scale = Vector2.ONE * (hover_scale * (1.0 - INTRO_SHRINK * (1.0 - eased_intro)))
	_card.rotation = (_mouse_uv.x - 0.5) * HOVER_TWIST * _hover + (1.0 - eased_intro) * INTRO_TILT
	_card.modulate = Color(1.0, 1.0, 1.0, _intro).lerp(HOVER_BRIGHTEN, _hover)
