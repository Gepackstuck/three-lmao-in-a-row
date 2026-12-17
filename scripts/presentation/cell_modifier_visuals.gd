class_name CellModifierVisuals
extends RefCounted

## One visual vocabulary for quiet full-cell finishes and attached piece badges.
const KINDS: Array[StringName] = [&"gold", &"bomb", &"rainbow", &"glass", &"blocked"]
const TILE_SHADER = preload("res://assets/shaders/modifier_tile.gdshader")
const BADGE_SHADER = preload("res://assets/shaders/modifier_badge.gdshader")
static var _tile_materials: Dictionary = {}
static var _badge_materials: Dictionary = {}
static var _tile_mesh: PlaneMesh
static var _badge_mesh: PlaneMesh


static func material_for(kind: StringName, badge: bool = false) -> ShaderMaterial:
	var cache: Dictionary = _badge_materials if badge else _tile_materials
	if cache.has(kind):
		return cache[kind]
	var material := ShaderMaterial.new()
	material.shader = BADGE_SHADER if badge else TILE_SHADER
	material.set_shader_parameter(&"kind", KINDS.find(kind) + 1)
	cache[kind] = material
	return material


static func tile_mesh() -> PlaneMesh:
	if _tile_mesh == null:
		_tile_mesh = PlaneMesh.new()
		_tile_mesh.size = Vector2(.94, .94)
	return _tile_mesh


static func badge_mesh() -> PlaneMesh:
	if _badge_mesh == null:
		_badge_mesh = PlaneMesh.new()
		_badge_mesh.size = Vector2(.4, .4)
	return _badge_mesh
