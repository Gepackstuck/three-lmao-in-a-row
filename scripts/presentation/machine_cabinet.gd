extends Node3D

const SurfaceTextures := preload("res://scripts/presentation/surface_textures.gd")
const BODY_COLOR := Color(0.052, 0.043, 0.12, 1.0)
const PANEL_COLOR := Color(0.085, 0.07, 0.19, 1.0)
const TRIM_COLOR := Color(1.0, 0.8, 0.4, 1.0)
const PINK_COLOR := Color(1.0, 0.42, 0.78, 1.0)
const CYAN_COLOR := Color(0.52, 0.84, 1.0, 1.0)

var _body_material: StandardMaterial3D
var _panel_material: StandardMaterial3D
var _trim_material: StandardMaterial3D
var _pink_material: StandardMaterial3D
var _cyan_material: StandardMaterial3D


func _ready() -> void:
	_build_materials()
	_build_body()
	_build_bezel()
	_build_front_deck()
	_build_side_details()


func _build_materials() -> void:
	_body_material = StandardMaterial3D.new()
	_body_material.albedo_color = BODY_COLOR
	_body_material.roughness = 0.72
	_body_material.metallic = 0.12
	_body_material.normal_enabled = true
	_body_material.normal_texture = SurfaceTextures.normal_map_texture()
	_body_material.normal_scale = 0.06
	_panel_material = StandardMaterial3D.new()
	_panel_material.albedo_color = PANEL_COLOR
	_panel_material.roughness = 0.6
	_panel_material.metallic = 0.16
	_panel_material.normal_enabled = true
	_panel_material.normal_texture = SurfaceTextures.normal_map_texture()
	_panel_material.normal_scale = 0.08
	_trim_material = _make_emissive_material(TRIM_COLOR, 0.32)
	_pink_material = _make_emissive_material(PINK_COLOR, 0.4)
	_cyan_material = _make_emissive_material(CYAN_COLOR, 0.4)


func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.4
	material.metallic = 0.2
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _add_box(
	node_name: String,
	box_size: Vector3,
	box_position: Vector3,
	material: Material,
	parent: Node3D = null
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = box_position
	if parent == null:
		add_child(instance)
	else:
		parent.add_child(instance)
	return instance


func _build_body() -> void:
	_add_box("CabinetBody", Vector3(11.4, 3.0, 10.4), Vector3(0.0, -1.95, 0.0), _body_material)
	_add_box("CabinetSkirt", Vector3(10.7, 0.55, 9.7), Vector3(0.0, -3.7, 0.0), _panel_material)
	_add_box("BodyFrontTrim", Vector3(11.0, 0.1, 0.12), Vector3(0.0, -0.72, -5.22), _trim_material)
	_add_box("BodyFrontLowerTrim", Vector3(10.8, 0.08, 0.1), Vector3(0.0, -3.35, -5.22), _pink_material)


func _build_bezel() -> void:
	_add_box("BezelRight", Vector3(0.78, 0.6, 10.4), Vector3(-4.84, -0.15, 0.0), _panel_material)
	_add_box("BezelLeft", Vector3(0.78, 0.6, 10.4), Vector3(4.84, -0.15, 0.0), _panel_material)
	_add_box("BezelBack", Vector3(9.0, 0.6, 0.78), Vector3(0.0, -0.15, 4.84), _panel_material)
	_add_box("BezelFront", Vector3(9.0, 0.6, 0.78), Vector3(0.0, -0.15, -4.84), _panel_material)
	_add_box("BezelRightGlow", Vector3(0.16, 0.1, 9.95), Vector3(-4.51, 0.17, 0.0), _trim_material)
	_add_box("BezelLeftGlow", Vector3(0.16, 0.1, 9.95), Vector3(4.51, 0.17, 0.0), _trim_material)
	_add_box("BezelBackGlow", Vector3(8.9, 0.1, 0.16), Vector3(0.0, 0.17, 4.51), _trim_material)
	_add_box("BezelFrontGlow", Vector3(8.9, 0.1, 0.16), Vector3(0.0, 0.17, -4.51), _trim_material)


func _build_front_deck() -> void:
	_add_box("ControlDeck", Vector3(11.5, 0.6, 1.75), Vector3(0.0, -0.72, -5.35), _panel_material)
	_add_box("ControlDeckTrim", Vector3(11.15, 0.1, 0.14), Vector3(0.0, -0.41, -6.17), _trim_material)
	_add_box("ControlDeckPinkStrip", Vector3(2.2, 0.08, 0.1), Vector3(-4.0, -0.39, -5.8), _pink_material)
	_add_box("ControlDeckCyanStrip", Vector3(2.2, 0.08, 0.1), Vector3(4.0, -0.39, -5.8), _cyan_material)


func _build_side_details() -> void:
	_add_box("SidePanelRight", Vector3(0.16, 1.4, 7.6), Vector3(-5.73, -1.4, 0.0), _panel_material)
	_add_box("SidePanelRightGlow", Vector3(0.18, 0.16, 6.4), Vector3(-5.78, -2.55, 0.0), _pink_material)
	_add_box("SidePanelLeftGlow", Vector3(0.18, 0.16, 6.4), Vector3(5.78, -2.55, 0.0), _cyan_material)
	_add_box("SidePanelRightTop", Vector3(0.2, 0.12, 8.2), Vector3(-5.72, -0.78, 0.0), _trim_material)
	_add_box("CabinetBackPanel", Vector3(10.6, 1.8, 0.35), Vector3(0.0, 0.42, 5.08), _panel_material)
	_add_box("CabinetBackGlow", Vector3(9.6, 0.13, 0.18), Vector3(0.0, 1.31, 5.06), _pink_material)
