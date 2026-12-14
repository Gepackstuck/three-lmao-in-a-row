class_name ScreenFx
extends CanvasLayer

const POST_SHADER: Shader = preload("res://assets/shaders/acid_post.gdshader")
const DEFAULT_ABERRATION := 0.0009

var _rect: ColorRect
var _material: ShaderMaterial
var _aberration_tween: Tween
var _flash_tween: Tween
var _warp_tween: Tween
var _intensity := 1.0


func set_intensity(value: float) -> void:
	_intensity = clampf(value, 0.0, 2.0)
	if _material != null:
		_material.set_shader_parameter(&"aberration", DEFAULT_ABERRATION * _intensity)
		_material.set_shader_parameter(&"scanlines", 0.02 * _intensity)
		_material.set_shader_parameter(&"grain", 0.01 * _intensity)


func _ready() -> void:
	layer = 1
	_rect = ColorRect.new()
	_rect.name = "AcidPost"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material = ShaderMaterial.new()
	_material.shader = POST_SHADER
	_material.set_shader_parameter(&"aberration", DEFAULT_ABERRATION)
	_rect.material = _material
	add_child(_rect)


func pulse_flash(color: Color, strength: float = 0.35, duration: float = 0.24) -> void:
	if _material == null:
		return
	strength *= _intensity
	if strength <= 0.0001:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_material.set_shader_parameter(&"flash_color", color)
	_material.set_shader_parameter(&"flash", strength)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, strength, 0.0, duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)


func pulse_aberration(strength: float = 0.006, duration: float = 0.25) -> void:
	if _material == null:
		return
	strength *= _intensity
	var base_aberration := DEFAULT_ABERRATION * _intensity
	if strength <= base_aberration + 0.00001:
		return
	if _aberration_tween != null and _aberration_tween.is_valid():
		_aberration_tween.kill()
	_material.set_shader_parameter(&"aberration", strength)
	_aberration_tween = create_tween()
	_aberration_tween.tween_method(_set_aberration, strength, base_aberration, duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)


func pulse_warp(strength: float = 0.6, duration: float = 0.45) -> void:
	if _material == null:
		return
	strength *= _intensity
	if strength <= 0.0001:
		return
	if _warp_tween != null and _warp_tween.is_valid():
		_warp_tween.kill()
	_material.set_shader_parameter(&"warp_phase", 0.0)
	_material.set_shader_parameter(&"warp", strength)
	_warp_tween = create_tween()
	_warp_tween.set_parallel(true)
	_warp_tween.tween_method(_set_warp, strength, 0.0, duration) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_warp_tween.tween_method(_set_warp_phase, 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_LINEAR)


func _set_flash(value: float) -> void:
	_material.set_shader_parameter(&"flash", value)


func _set_aberration(value: float) -> void:
	_material.set_shader_parameter(&"aberration", value)


func _set_warp(value: float) -> void:
	_material.set_shader_parameter(&"warp", value)


func _set_warp_phase(value: float) -> void:
	_material.set_shader_parameter(&"warp_phase", value)
