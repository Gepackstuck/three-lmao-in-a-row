class_name TransitionFx
extends CanvasLayer

var _rect: ColorRect
var _tween: Tween


func _ready() -> void:
	layer = 60
	_rect = ColorRect.new()
	_rect.name = "TransitionWipe"
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(0.02, 0.015, 0.06, 0.0)
	_rect.visible = false
	add_child(_rect)


func play_wipe(
	color: Color = Color(0.02, 0.015, 0.06, 1.0),
	duration: float = 0.26,
	peak_alpha: float = 0.45
) -> void:
	if _rect == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_rect.visible = true
	_rect.color = Color(color.r, color.g, color.b, 0.0)
	_tween = create_tween()
	_tween.tween_property(_rect, "color:a", peak_alpha, duration * 0.35) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_tween.tween_property(_rect, "color:a", 0.0, duration * 0.65) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN)
	_tween.tween_callback(func() -> void: _rect.visible = false)
