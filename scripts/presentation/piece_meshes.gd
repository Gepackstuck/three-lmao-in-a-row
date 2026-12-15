extends RefCounted

static var source_geometry_only := false
const MODEL_NAMES := ["ruby_crown","sapphire_cushion","emerald_trillion","golden_seal","amethyst_kite","amber_ring"]

static func set_source_export(enabled: bool) -> void:
	source_geometry_only = enabled

static func _model_for(type_value: int) -> Node3D:
	if source_geometry_only or type_value < 0 or type_value >= MODEL_NAMES.size(): return null
	var path := "res://assets/models/%s.glb" % MODEL_NAMES[type_value]
	if not ResourceLoader.exists(path): return null
	var scene: PackedScene = load(path)
	return scene.instantiate()

## Six deliberately different silhouettes in a shared jewellery/arcade language.
static func mesh_for(type_value: int) -> Mesh:
	var model := _model_for(type_value)
	if model != null:
		var crown: MeshInstance3D = model.find_child("EnamelCrown",true,false)
		var mesh := crown.mesh
		model.free()
		return mesh
	match type_value:
		GridManager.PieceType.RED:
			return ModelGeometry.token(ModelGeometry.polygon(12,.38,0,PI/12), [Vector2(0,-.3),Vector2(.4,-.3),Vector2(1,-.08),Vector2(1,.02),Vector2(.7,.23),Vector2(0,.23)])
		GridManager.PieceType.BLUE:
			return ModelGeometry.rounded_box(Vector3(.66,.48,.66),.12,6)
		GridManager.PieceType.GREEN:
			return ModelGeometry.token(ModelGeometry.polygon(3,.46,.13,-PI*.5), [Vector2(0,-.29),Vector2(.72,-.29),Vector2(1,-.12),Vector2(1,.03),Vector2(.72,.24),Vector2(0,.24)])
		GridManager.PieceType.YELLOW:
			return ModelGeometry.token(ModelGeometry.polygon(6,.38,.07,PI/6),[Vector2(0,-.22),Vector2(.82,-.22),Vector2(1,-.13),Vector2(1,.13),Vector2(.82,.22),Vector2(0,.22)])
		GridManager.PieceType.PURPLE:
			var contour := PackedVector2Array([Vector2(0,-.45),Vector2(.26,-.13),Vector2(.3,0),Vector2(.26,.13),Vector2(0,.45),Vector2(-.26,.13),Vector2(-.3,0),Vector2(-.26,-.13)])
			return ModelGeometry.token(contour,[Vector2(0,-.28),Vector2(1,-.06),Vector2(1,.02),Vector2(.48,.25),Vector2(0,.25)])
		GridManager.PieceType.ORANGE:
			var ring := TorusMesh.new()
			ring.inner_radius=.14;ring.outer_radius=.39;ring.rings=48;ring.ring_segments=20
			return ring
	return null

static func add_details(root: Node3D, type_value: int) -> void:
	var model := _model_for(type_value)
	if model != null:
		for part in model.find_children("*","MeshInstance3D",true,false):
			if part.name != "EnamelCrown":
				part.owner = null
				part.reparent(root,false)
		model.free()
		return
	var metal := ModelGeometry.material(Color("cfb58b"),.72,.24)
	var dark := ModelGeometry.material(Color("21313d"),.55,.28)
	var bezel: Mesh
	match type_value:
		GridManager.PieceType.BLUE:
			bezel=ModelGeometry.rect_frame(Vector2(.66,.66),.12,.035,.035)
		GridManager.PieceType.GREEN:
			bezel=ModelGeometry.token(ModelGeometry.polygon(3,.46,.13,-PI*.5),[Vector2(.98,-.015),Vector2(1.02,-.015),Vector2(1.02,.015),Vector2(.98,.015)])
		GridManager.PieceType.YELLOW:
			bezel=ModelGeometry.token(ModelGeometry.polygon(6,.38,.07,PI/6),[Vector2(.98,-.015),Vector2(1.02,-.015),Vector2(1.02,.015),Vector2(.98,.015),Vector2(.98,-.015)])
		GridManager.PieceType.PURPLE:
			# A restrained dark metallic girdle separates the crown and pavilion.
			bezel=ModelGeometry.token(PackedVector2Array([Vector2(0,-.45),Vector2(.3,0),Vector2(0,.45),Vector2(-.3,0)]),[Vector2(.96,-.01),Vector2(1.02,-.01),Vector2(1.02,.01),Vector2(.96,.01)])
		_:
			var ring:=TorusMesh.new()
			ring.inner_radius=.345 if type_value!=GridManager.PieceType.ORANGE else .15
			ring.outer_radius=.385 if type_value!=GridManager.PieceType.ORANGE else .18
			ring.rings=48;ring.ring_segments=8
			bezel=ring
	var trim := ModelGeometry.part(root,"MetalGirdle",bezel,Vector3(0,-.075,0),metal)
	if type_value==GridManager.PieceType.ORANGE:
		trim.position.y=.12
	if type_value==GridManager.PieceType.YELLOW:
		var disk:=CylinderMesh.new()
		disk.top_radius=.21;disk.bottom_radius=.21;disk.height=.015;disk.radial_segments=32
		ModelGeometry.part(root,"RecessedMedallion",disk,Vector3(0,.224,0),dark)
		var star:=PackedVector2Array()
		for i in 10:
			var angle:=TAU*float(i)/10.0
			var r:=.135 if i%2==0 else .06
			star.append(Vector2(cos(angle),sin(angle))*r)
		ModelGeometry.part(root,"RaisedStarSeal",ModelGeometry.token(star,[Vector2(0,-.009),Vector2(1,-.009),Vector2(1,.009),Vector2(0,.009)]),Vector3(0,.239,0),metal)
