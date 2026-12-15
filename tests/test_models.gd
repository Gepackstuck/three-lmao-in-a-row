extends SceneTree

var checks:=0
var failures: Array[String]=[]

func _initialize() -> void:
	run.call_deferred()

func check(condition:bool, message:String) -> void:
	checks+=1
	if not condition: failures.append(message)

func run() -> void:
	var meshes=load("res://scripts/presentation/piece_meshes.gd")
	for type in GridManager.PIECE_TYPES:
		var asset:PackedScene=load("res://assets/models/%s.glb" % meshes.MODEL_NAMES[type])
		var model:=asset.instantiate()
		check(model.find_child("EnamelCrown",true,false)!=null,"GLB crown available")
		check(model.find_child("MetalGirdle",true,false)!=null,"GLB metalwork available")
		model.free()
		var mesh:Mesh=meshes.mesh_for(type)
		var box:=mesh.get_aabb()
		check(box.size.x>.4 and box.size.x<1 and box.size.z>.4 and box.size.z<1,"piece fits one cell")
		meshes.set_source_export(true)
		var source:Mesh=meshes.mesh_for(type)
		meshes.set_source_export(false)
		check(source.get_aabb().size.distance_to(box.size)<.001,"GLB matches authored source bounds")
		for surface in mesh.get_surface_count():
			var arrays:=mesh.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			check(vertices.size()>30 and normals.size()==vertices.size(),"proper 3D geometry with normals")
			var valid:=true
			for i in vertices.size():
				valid = valid and vertices[i].is_finite() and normals[i].is_finite() and absf(normals[i].length()-1.0)<.01
			check(valid,"finite geometry and unit normals")
		var piece:PieceVisual=load("res://scenes/piece.tscn").instantiate()
		root.add_child(piece)
		piece.initialize(type,Vector2i.ZERO,Vector3(0,.5,0))
		check(piece._details.get_child_count()>0,"inlays loaded into game")
		check(absf(.5+piece._mesh_instance.position.y+box.position.y-.05)<.001,"piece sits on playing bed")
		piece.set_match_preview(true)
		check(piece._match_outline.position==piece._mesh_instance.position,"selection follows model pivot")
		piece.queue_free()
	var cabinet:Node3D=load("res://scripts/presentation/machine_cabinet.gd").new()
	root.add_child(cabinet)
	check(cabinet.find_child("CastLowerShell",true,false)!=null,"cabinet loads GLB chassis")
	check(cabinet.find_child("CoinSlot",true,false)!=null,"cabinet contains modeled controls")
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,2,8)
	camera.look_at(Vector3(0,1,0))
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=5
	var lever=load("res://scripts/presentation/lever_visual_3d.gd").new()
	root.add_child(lever)
	lever.transform=Transform3D.IDENTITY
	lever.configure(camera)
	lever.set_enabled(true)
	var count: Array[int]=[0]
	lever.pull_requested.connect(func() -> void: count[0]+=1)
	await process_frame
	check(lever.find_child("PivotBearingHousing",true,false)!=null,"lever has actual bearing model")
	var rest:Vector2=lever.get_knob_screen_position()
	check(lever._is_pointer_on_lever(rest),"new grip remains clickable")
	lever._set_pull(.8)
	var pulled:Vector2=lever.get_knob_screen_position()
	check(pulled.y>rest.y,"handle moves down with pull")
	lever._set_pull(0)
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=rest
	lever._unhandled_input(press)
	check(lever.is_dragging(),"new grip can be dragged")
	var motion:=InputEventMouseMotion.new()
	motion.position=rest+Vector2(0,100)
	lever._unhandled_input(motion)
	var release:=InputEventMouseButton.new()
	release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;release.position=motion.position
	lever._unhandled_input(release)
	check(count[0]==1,"drag triggers exactly one rotation")
	await create_timer(.6).timeout
	check(lever.get_pull()<.001,"spring returns handle to rest")
	lever.set_enabled(false)
	lever._unhandled_input(press)
	check(not lever.is_dragging() and count[0]==1,"disabled handle cannot trigger")
	cabinet.queue_free();lever.queue_free();camera.queue_free()
	await process_frame
	print("Models: %d checks, %d failures" % [checks,failures.size()])
	for failure in failures:print("FAIL ",failure)
	quit(0 if failures.is_empty() else 1)
