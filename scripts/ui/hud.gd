class_name Hud
extends CanvasLayer

signal rotate_gravity_requested

const TOAST_HOLD_SECONDS := 1.6
const TOAST_FADE_SECONDS := 0.35
const CHARGES_EMPTY_COLOR := Color(1.0, 0.3, 0.4)
const CHARGES_DEFAULT_COLOR := Color(1.0, 0.94, 0.16)

@onready var _gravity_indicator: GravityIndicator = %GravityIndicator
@onready var _direction_label: Label = %DirectionLabel
@onready var _charges_label: Label = %ChargesLabel
@onready var _rotate_button: Button = %RotateButton
@onready var _toast: Label = %Toast

var _toast_tween: Tween


func _ready() -> void:
	_rotate_button.pressed.connect(_on_rotate_button_pressed)
	_toast.visible = false
	_toast.modulate = Color(1.0, 1.0, 1.0, 0.0)


func update_gravity(
	direction: GravityController.Direction,
	charges: int,
	max_charges: int,
	is_resolving: bool
) -> void:
	_gravity_indicator.set_direction(direction)
	_direction_label.text = _direction_name(direction)
	_charges_label.text = "ЗАРЯДЫ: %d / %d" % [charges, max_charges]
	_rotate_button.disabled = is_resolving or charges <= 0
	if charges <= 0:
		_charges_label.add_theme_color_override("font_color", CHARGES_EMPTY_COLOR)
		_rotate_button.tooltip_text = "Заряды рычага закончились"
	elif is_resolving:
		_charges_label.add_theme_color_override("font_color", CHARGES_DEFAULT_COLOR)
		_rotate_button.tooltip_text = "Дождитесь завершения каскада"
	else:
		_charges_label.add_theme_color_override("font_color", CHARGES_DEFAULT_COLOR)
		_rotate_button.tooltip_text = "Повернуть гравитацию на 90 градусов по часовой стрелке"


func show_message(text: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast.text = text.to_upper()
	_toast.visible = true
	_toast.modulate = Color.WHITE
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_HOLD_SECONDS)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, TOAST_FADE_SECONDS) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN)
	_toast_tween.tween_callback(_hide_toast)


func _on_rotate_button_pressed() -> void:
	rotate_gravity_requested.emit()


func _hide_toast() -> void:
	_toast.visible = false


func _direction_name(direction: GravityController.Direction) -> String:
	match direction:
		GravityController.Direction.RIGHT:
			return "ВПРАВО"
		GravityController.Direction.UP:
			return "ВВЕРХ"
		GravityController.Direction.LEFT:
			return "ВЛЕВО"
	return "ВНИЗ"
