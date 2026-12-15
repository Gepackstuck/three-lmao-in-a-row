extends SceneTree

func _initialize() -> void:
	generate.call_deferred()

func save_model(node: Node3D, name: String) -> void:
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	var result := document.append_from_scene(node,state)
	assert(result == OK, "GLTF append failed for " + name)
	result = document.write_to_filesystem(state,"res://assets/models/" + name + ".glb")
	assert(result == OK, "GLTF export failed for " + name)
	print("Exported ",name)

func generate() -> void:
	load("res://scripts/presentation/piece_meshes.gd").set_source_export(true)
	var names := ["ruby_crown","sapphire_cushion","emerald_trillion","golden_seal","amethyst_kite","amber_ring"]
	for type in GridManager.PIECE_TYPES:
		var token := Node3D.new()
		token.name=names[type]
		root.add_child(token)
		var mesh: Mesh = load("res://scripts/presentation/piece_meshes.gd").mesh_for(type)
		ModelGeometry.part(token,"EnamelCrown",mesh,Vector3.ZERO,ModelGeometry.material(PieceVisual.color_for(type),.55 if type==3 else .22,.3))
		load("res://scripts/presentation/piece_meshes.gd").add_details(token,type)
		save_model(token,names[type])
		token.queue_free()
	var cabinet: Node3D = load("res://scripts/presentation/machine_cabinet.gd").new()
	cabinet.set("source_geometry_only",true)
	cabinet.name="ArcadeCabinet"
	root.add_child(cabinet)
	save_model(cabinet,"arcade_cabinet")
	cabinet.queue_free()
	var lever: Node3D = load("res://scripts/presentation/lever_visual_3d.gd").new()
	lever.set("source_geometry_only",true)
	lever.name="MechanicalLever"
	root.add_child(lever)
	lever.transform=Transform3D.IDENTITY
	for node in lever.find_children("*","MeshInstance3D",true,false):
		if node.material_override is ShaderMaterial:
			node.get_parent().remove_child(node)
			node.free()
	save_model(lever,"mechanical_lever")
	lever.queue_free()
	await process_frame
	quit()
