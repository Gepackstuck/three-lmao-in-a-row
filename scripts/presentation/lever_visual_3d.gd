extends Node3D

signal pull_requested

const OUTLINE_SHADER: Shader = preload("res://assets/shaders/ink_outline.gdshader")
const SurfaceTextures := preload("res://scripts/presentation/surface_textures.gd")
const RIGHT_AXIS := Vector3(-1.0, 0.0, 0.0)
const UP_AXIS := Vector3(0.0, 0.70710678, 0.70710678)
const VIEW_AXIS := Vector3(0.0, 0.70710678, -0.70710678)
const BASE_OFFSET_RIGHT := 5.05
const BASE_OFFSET_UP := -1.75
const BASE_OFFSET_VIEW := 2.4
const ARM_LENGTH := 2.15
const KNOB_RADIUS := 0.31
const PIVOT_RADIUS := 0.22
const REST_ANGLE := 0.32
const PULL_ANGLE := 1.22
const FULL_PULL_PIXELS := 120.0
const TRIGGER_PULL := 0.18
const RETURN_DURATION := 0.3
const KNOB_OUTLINE_WIDTH := 0.055
const ARM_OUTLINE_WIDTH := 0.045
const COLOR_BALL := Color("b52c48")
const COLOR_BALL_DISABLED := Color("6b3946")
const COLOR_ARM := Color("c3cfd5")
const COLOR_ARM_DISABLED := Color("99a5af")
const COLOR_OUTLINE := Color(1.0, 0.86, 0.32, 1.0)
const COLOR_OUTLINE_DISABLED := Color(0.34, 0.3, 0.46, 1.0)
const COLOR_MOUNT := Color(0.1, 0.085, 0.19, 1.0)

var source_geometry_only := false

var _camera: Camera3D
var _enabled := true
var _hovered := false
var _dragging := false
var _pull := 0.0
var _drag_start_y := 0.0
var _drag_start_pull := 0.0
var _arm_pivot: Node3D
var _knob_body: Node3D
var _ball_material: StandardMaterial3D
var _arm_material: StandardMaterial3D
var _ball_outline_material: ShaderMaterial
var _arm_outline_material: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	var lever_basis := Basis(RIGHT_AXIS, UP_AXIS, VIEW_AXIS)
	var lever_position := RIGHT_AXIS * BASE_OFFSET_RIGHT + UP_AXIS * BASE_OFFSET_UP + VIEW_AXIS * BASE_OFFSET_VIEW
	transform = Transform3D(lever_basis, lever_position)
	_build_materials()
	_build_geometry()
	_set_pull(0.0)
	_apply_materials()


func configure(camera: Camera3D) -> void:
	_camera = camera


func set_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if not _enabled:
		_hovered = false
		if _dragging:
			_dragging = false
		_animate_pull_to(0.0, 0.18)
	_apply_materials()


func _build_materials() -> void:
	_ball_material = ModelGeometry.material(COLOR_BALL,.12,.19)
	_arm_material = ModelGeometry.material(COLOR_ARM,.88,.2)
	_arm_outline_material = _make_outline_material(.008,Color("10202a"))
	_ball_outline_material = _make_outline_material(.008,Color("10202a"))


func _build_geometry() -> void:
	if not source_geometry_only and ResourceLoader.exists("res://assets/models/mechanical_lever.glb"):
		var authored: PackedScene = load("res://assets/models/mechanical_lever.glb")
		var model := authored.instantiate()
		add_child(model)
		_arm_pivot = model.find_child("LeverArmPivot",true,false)
		_knob_body = model.find_child("LeverKnob",true,false)
		var grip: MeshInstance3D = model.find_child("LacqueredGrip",true,false)
		grip.material_override = _ball_material
		ModelGeometry.part(_knob_body,"GripOutline",grip.mesh,Vector3.ZERO,_ball_outline_material)
		for shaft in model.find_children("*SteelShaft*","MeshInstance3D",true,false): shaft.material_override = _arm_material
		return
	var black := ModelGeometry.material(Color("172a35"),.4,.28)
	var brass := ModelGeometry.material(Color("c5a77b"),.78,.23)
	var rubber := ModelGeometry.material(Color("121c24"),.05,.68)
	ModelGeometry.part(self,"CastMountShoulder",ModelGeometry.rounded_box(Vector3(1.05,.45,.55),.13),Vector3(-.38,-.07,-.16),black)
	var hub_profile: Array[Vector2] = [Vector2(0,-.17),Vector2(.23,-.17),Vector2(.31,-.1),Vector2(.31,.1),Vector2(.26,.17),Vector2(0,.17)]
	var hub := ModelGeometry.part(self,"PivotBearingHousing",ModelGeometry.lathe(hub_profile,48),Vector3(0,0,.03),brass)
	hub.rotation.x = PI*.5
	var disk := CylinderMesh.new()
	disk.top_radius=.23;disk.bottom_radius=.23;disk.height=.04;disk.radial_segments=40
	var face := ModelGeometry.part(self,"RecessedPivotFace",disk,Vector3(0,0,.22),black)
	face.rotation.x=PI*.5
	for i in 4:
		var angle:=TAU*float(i)/4 + PI*.25
		var bolt:=CylinderMesh.new()
		bolt.top_radius=.035;bolt.bottom_radius=.035;bolt.height=.027;bolt.radial_segments=12
		var screw:=ModelGeometry.part(self,"BearingRetainerBolt",bolt,Vector3(cos(angle)*.18,sin(angle)*.18,.25),_arm_material)
		screw.rotation.x=PI*.5
	_arm_pivot = Node3D.new()
	_arm_pivot.name = "LeverArmPivot"
	add_child(_arm_pivot)
	var shaft := CylinderMesh.new()
	shaft.top_radius=.075;shaft.bottom_radius=.11;shaft.height=ARM_LENGTH-.24;shaft.radial_segments=32
	ModelGeometry.part(_arm_pivot,"PolishedSteelShaft",shaft,Vector3(0,ARM_LENGTH*.5,0),_arm_material)
	# A real concertina boot and machined retaining collars, rather than a thin rod.
	for i in 5:
		var boot := TorusMesh.new()
		boot.inner_radius=.09;boot.outer_radius=.16-float(i)*.005;boot.rings=32;boot.ring_segments=10
		ModelGeometry.part(_arm_pivot,"RubberBellows",boot,Vector3(0,.18+float(i)*.07,0),rubber)
	for y in [.12,ARM_LENGTH-.22]:
		var collar:=CylinderMesh.new()
		collar.top_radius=.14;collar.bottom_radius=.15;collar.height=.085;collar.radial_segments=32
		ModelGeometry.part(_arm_pivot,"MachinedShaftCollar",collar,Vector3(0,y,0),brass)
	_knob_body=Node3D.new()
	_knob_body.name="LeverKnob"
	_knob_body.position=Vector3(0,ARM_LENGTH,0)
	_arm_pivot.add_child(_knob_body)
	var grip:=SphereMesh.new()
	grip.radius=KNOB_RADIUS;grip.height=KNOB_RADIUS*2.35;grip.radial_segments=48;grip.rings=24
	ModelGeometry.part(_knob_body,"LacqueredGrip",grip,Vector3.ZERO,_ball_material)
	ModelGeometry.part(_knob_body,"GripOutline",grip,Vector3.ZERO,_ball_outline_material)
	var band:=TorusMesh.new()
	band.inner_radius=KNOB_RADIUS*.97;band.outer_radius=KNOB_RADIUS*1.04;band.rings=48;band.ring_segments=8
	ModelGeometry.part(_knob_body,"GripEquatorInlay",band,Vector3.ZERO,brass)
	var endcap:=SphereMesh.new()
	endcap.radius=.095;endcap.height=.035;endcap.radial_segments=24;endcap.rings=8
	ModelGeometry.part(_knob_body,"GripEndCap",endcap,Vector3(0,KNOB_RADIUS*1.155,0),brass)


func _make_outline_material(width_value: float, outline_color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.set_shader_parameter(&"width", width_value)
	material.set_shader_parameter(&"ink_color", outline_color)
	return material


func _apply_materials() -> void:
	if _ball_material == null:
		return
	_ball_material.albedo_color = COLOR_BALL if _enabled else COLOR_BALL_DISABLED
	_arm_material.albedo_color = COLOR_ARM if _enabled else COLOR_ARM_DISABLED
	_ball_material.emission_enabled = false
	var outline_color := Color("c5a77b") if _enabled and _hovered else Color("12222a")
	_ball_outline_material.set_shader_parameter(&"width", .018 if _enabled and _hovered else .006)
	_ball_outline_material.set_shader_parameter(&"ink_color", outline_color)
	_arm_outline_material.set_shader_parameter(&"ink_color", outline_color)
	if _ball_outline_material != null:
		var hover_scale := 1.0 + (0.08 if _hovered and _enabled else 0.0) + _pull * 0.05
		_knob_body.scale = Vector3.ONE * hover_scale


func _set_pull(value: float) -> void:
	_pull = clampf(value, 0.0, 1.0)
	if _arm_pivot != null:
		_arm_pivot.rotation.z = -.08
		_arm_pivot.rotation.x = lerpf(-.08, 1.02, _pull)
	_apply_materials()


func _process(_delta: float) -> void:
	if _camera == null:
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var mouse_position := viewport.get_mouse_position()
	var hovered := _enabled and not _dragging and _is_pointer_on_lever(mouse_position)
	if hovered != _hovered:
		_hovered = hovered
		_apply_materials()


func _is_pointer_on_lever(pointer: Vector2) -> bool:
	if _camera == null or _knob_body == null:
		return false
	var viewport_height := get_viewport().get_visible_rect().size.y
	var pixels_per_world := viewport_height / maxf(_camera.size, 0.001)
	var knob_screen := _camera.unproject_position(_knob_body.global_position)
	var hit_radius := maxf(34.0, KNOB_RADIUS * pixels_per_world * 1.65)
	if pointer.distance_to(knob_screen) <= hit_radius:
		return true
	var pivot_screen := _camera.unproject_position(global_position)
	var segment := knob_screen - pivot_screen
	var segment_length_sq := segment.length_squared()
	if segment_length_sq <= 0.001:
		return false
	var t := clampf((pointer - pivot_screen).dot(segment) / segment_length_sq, 0.0, 1.0)
	var closest := pivot_screen + segment * t
	return pointer.distance_to(closest) <= maxf(22.0, pixels_per_world * 0.16)


func _unhandled_input(event: InputEvent) -> void:
	if _camera == null:
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse_event.pressed:
			if not _enabled:
				return
			if _is_pointer_on_lever(mouse_event.position):
				_kill_tween()
				_dragging = true
				_hovered = true
				_drag_start_y = mouse_event.position.y
				_drag_start_pull = _pull
				_apply_materials()
				get_viewport().set_input_as_handled()
		elif _dragging:
			_dragging = false
			var dragged := absf(_pull - _drag_start_pull) > 0.02
			var should_trigger := _pull >= TRIGGER_PULL or not dragged
			_release_lever(should_trigger)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if not _dragging:
			return
		var motion_event: InputEventMouseMotion = event
		var next_pull := clampf(
			_drag_start_pull + (motion_event.position.y - _drag_start_y) / FULL_PULL_PIXELS,
			0.0,
			1.0
		)
		_set_pull(next_pull)
		get_viewport().set_input_as_handled()


func _release_lever(trigger: bool) -> void:
	_kill_tween()
	if trigger and _enabled:
		pull_requested.emit()
		_tween = create_tween()
		_tween.tween_method(_set_pull, _pull, 1.0, 0.08) \
			.set_trans(Tween.TRANS_QUAD) \
			.set_ease(Tween.EASE_OUT)
		_tween.tween_interval(0.05)
		_tween.tween_method(_set_pull, 1.0, 0.0, RETURN_DURATION) \
			.set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)
		return
	_animate_pull_to(0.0, 0.22)


func _animate_pull_to(target: float, duration: float) -> void:
	_kill_tween()
	if is_equal_approx(_pull, target):
		_set_pull(target)
		return
	_tween = create_tween()
	_tween.tween_method(_set_pull, _pull, target, duration) \
		.set_trans(Tween.TRANS_BACK) \
		.set_ease(Tween.EASE_OUT)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func get_pull() -> float:
	return _pull

func is_dragging() -> bool:
	return _dragging

func get_knob_screen_position() -> Vector2:
	if _camera == null or _knob_body == null:
		return Vector2.ZERO
	return _camera.unproject_position(_knob_body.global_position)
