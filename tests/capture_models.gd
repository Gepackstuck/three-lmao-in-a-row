extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func shot(view: SubViewport, name: String) -> void:
	await create_timer(.8).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("/tmp/" + name + ".png")

func run() -> void:
	var view:=SubViewport.new()
	view.size=Vector2i(1600,1000)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var studio:=Node3D.new()
	view.add_child(studio)
	var environment:=WorldEnvironment.new()
	environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color("101e2a")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("a2b3c1")
	environment.environment.ambient_light_energy=.6
	environment.environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	studio.add_child(environment)
	for values in [[Vector3(-.9,-.6,0),Color("ffe2bc"),1.2],[Vector3(-.6,2.1,0),Color("a4d5ed"),.65]]:
		var light:=DirectionalLight3D.new()
		light.rotation=values[0];light.light_color=values[1];light.light_energy=values[2]
		light.light_specular=.5
		light.shadow_enabled=true
		light.shadow_blur=2.0
		studio.add_child(light)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=7.0
	camera.position=Vector3(0,7,-10)
	studio.add_child(camera)
	camera.look_at(Vector3(0,.1,0))
	var plinth_mat:=ModelGeometry.material(Color("1c3342"),.35,.4)
	var names: Array[String] = ["RUBY","SAPPHIRE","EMERALD","GOLD SEAL","AMETHYST","AMBER"]
	for i in 6:
		var x:float=-float(i%3-1)*2.1
		var z:float=float(i/3)*3.2-1.6
		ModelGeometry.part(studio,"DisplayPlinth",ModelGeometry.rounded_box(Vector3(1.65,.18,1.65),.09),Vector3(x,-.11,z),plinth_mat)
		var piece: PieceVisual=load("res://scenes/piece.tscn").instantiate()
		studio.add_child(piece)
		piece.initialize(i,Vector2i.ZERO,Vector3(x,.73,z))
		piece.scale=Vector3.ONE*1.65
		var label:=Label3D.new()
		label.text=names[i];label.font_size=32;label.pixel_size=.006
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.position=Vector3(x,.08,z-.84)
		label.modulate=Color("d4e4e6");label.outline_size=0
		studio.add_child(label)
	await shot(view,"models-gallery")
	studio.queue_free()
	await process_frame
	var meta=root.get_node("MetaProgression")
	meta.save_path="user://models_capture_test.save"
	meta.reset_meta();meta.tutorial_seen=true
	var main: Main=load("res://scenes/main.tscn").instantiate()
	view.add_child(main)
	await create_timer(.6).timeout
	for child in main.get_children():
		if child is CanvasLayer: child.visible=false
	var rig:CameraRig=main.get_node("CameraRig")
	rig.set_process(false)
	rig.position=Vector3(10,12,-14)
	rig.look_at(Vector3(0,-.4,0))
	rig.camera.position=Vector3.ZERO
	rig.camera.size=14.0
	var env:WorldEnvironment=main.get_node("WorldEnvironment")
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("101e2a")
	var reflection_material:=ProceduralSkyMaterial.new()
	reflection_material.sky_top_color=Color(.35,.45,.6)
	reflection_material.sky_horizon_color=Color(.8,.85,.9)
	reflection_material.ground_bottom_color=Color(.15,.19,.25)
	reflection_material.ground_horizon_color=Color(.65,.7,.8)
	var reflection_sky:=Sky.new()
	reflection_sky.sky_material=reflection_material
	env.environment.sky=reflection_sky
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(.6,.7,.8)
	env.environment.ambient_light_energy=.55
	main.get_node("GravityLever").set_enabled(true)
	await shot(view,"cabinet-detail")
	# The same interactive, articulated lever seen close up from the player's side.
	var lever=main.get_node("GravityLever")
	var focus:Vector3=lever.global_position + Vector3(0,.75,.3)
	rig.position=focus+Vector3(2,2,-5)
	rig.look_at(focus)
	rig.camera.size=3.8
	await shot(view,"lever-detail")
	lever._set_pull(.8)
	await shot(view,"lever-pulled")
	main.queue_free()
	await process_frame
	view.queue_free()
	await process_frame
	if FileAccess.file_exists(meta.save_path):DirAccess.remove_absolute(ProjectSettings.globalize_path(meta.save_path))
	quit()
