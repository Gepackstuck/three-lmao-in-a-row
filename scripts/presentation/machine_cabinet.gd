extends Node3D

## A compact machined arcade table: enamel shell, rolled trim, inset tray,
## fasteners and real control hardware. Source geometry can be exported to GLB.
var source_geometry_only := false
var _terminal_console: Node3D
var _terminal: Node3D
var _classic_controls: Array[Node3D] = []
var terminal_enabled := true

var _shell: StandardMaterial3D
var _enamel: StandardMaterial3D
var _metal: StandardMaterial3D
var _rubber: StandardMaterial3D
var _light: StandardMaterial3D
var _ivory: StandardMaterial3D

func _ready() -> void:
	if not source_geometry_only and ResourceLoader.exists("res://assets/models/arcade_cabinet.glb"):
		var authored: PackedScene = load("res://assets/models/arcade_cabinet.glb")
		var model := authored.instantiate()
		add_child(model)
		var plate := model.find_child("EmbossedMakerName",true,false)
		if plate != null:
			var logo := Label3D.new()
			logo.text="К А С К А Д"
			logo.font_size=42
			logo.pixel_size=.007
			logo.modulate=Color("243840")
			logo.outline_size=0
			plate.add_child(logo)
		_build_terminal_console()
		return
	_shell = ModelGeometry.material(Color("172a35"), .38, .3)
	_enamel = ModelGeometry.material(Color("253f4c"), .25, .24)
	_metal = ModelGeometry.material(Color("c5a77b"), .72, .24)
	_rubber = ModelGeometry.material(Color("101b22"), .05, .72)
	_light = ModelGeometry.material(Color("82d5d5"), .15, .3, .7)
	_ivory = ModelGeometry.material(Color("e4d8ba"), .25, .35)
	_build_body()
	_build_rails()
	_build_controls()
	_build_details()
	if not source_geometry_only:
		_build_terminal_console()

func _box(name: String, dimensions: Vector3, position: Vector3, radius: float, material: Material) -> MeshInstance3D:
	return ModelGeometry.part(self,name,ModelGeometry.rounded_box(dimensions,radius),position,material)

func _frame(name: String, dimensions: Vector2, width: float, height: float, y: float, material: Material) -> void:
	ModelGeometry.part(self,name,ModelGeometry.rect_frame(dimensions,.5,width,height),Vector3(0,y,0),material)

func _build_body() -> void:
	_box("CastLowerShell",Vector3(9.8,.85,10.05),Vector3(0,-.85,-.16),.24,_shell)
	_box("RubberPlinth",Vector3(9.3,.22,9.5),Vector3(0,-1.34,-.16),.1,_rubber)
	_box("EnamelTopDeck",Vector3(9.65,.3,9.9),Vector3(0,-.38,-.16),.14,_enamel)
	_frame("LowerChampagneSeam",Vector2(9.42,9.57),.085,.06,-1.06,_metal)
	_box("InsetPlayingBed",Vector3(8.65,.2,8.65),Vector3(0,-.16,0),.18,_rubber)
	for x in [-4.25,4.25]:
		for z in [-4.25,4.1]:
			_box("IsolationFoot",Vector3(.62,.25,.62),Vector3(x,-1.52,z),.12,_rubber)

func _build_rails() -> void:
	_frame("RolledOuterRim",Vector2(9.18,9.18),.4,.28,-.04,_shell)
	_frame("ChampagneRail",Vector2(8.91,8.91),.13,.1,.07,_metal)
	_frame("InnerLightGasket",Vector2(8.6,8.6),.036,.025,.02,_light)
	# Four bolted enamel shoulders protect the polished corners.
	for x in [-4.4,4.4]:
		for z in [-4.4,4.4]:
			_box("CornerShoulder",Vector3(.42,.12,.42),Vector3(x,.08,z),.13,_enamel)
			_screw(Vector3(x,.16,z))

func _screw(position: Vector3) -> void:
	var cap := CylinderMesh.new()
	cap.top_radius=.052; cap.bottom_radius=.052; cap.height=.025
	cap.radial_segments=16
	ModelGeometry.part(self,"CountersunkFastener",cap,position,_metal)
	_box("ScrewSlot",Vector3(.065,.008,.012),position+Vector3.UP*.016,.003,_rubber)

func _build_controls() -> void:
	_box("SlopedControlConsole",Vector3(9.4,.24,.8),Vector3(0,-.23,-4.95),.11,_shell)
	_box("ConsoleInset",Vector3(7.5,.045,.51),Vector3(0,-.09,-4.98),.06,_rubber)
	# A die-cast nameplate, coin entrance and two porcelain arcade keys.
	_box("MakerPlate",Vector3(2.5,.025,.36),Vector3(0,-.055,-4.97),.035,_metal)
	var logo := Label3D.new()
	logo.name="EmbossedMakerName"
	logo.text="К А С К А Д"
	logo.font_size=42
	logo.pixel_size=.007
	logo.modulate=Color("243840")
	logo.outline_size=0
	logo.position=Vector3(0,-.035,-4.97)
	logo.rotation=Vector3(-PI*.5,PI,0)
	add_child(logo)
	_box("CoinEscutcheon",Vector3(.85,.055,.34),Vector3(2.5,-.05,-4.97),.04,_metal)
	_box("CoinSlot",Vector3(.54,.02,.055),Vector3(2.5,-.015,-4.97),.02,_rubber)
	for x in [-2.7,-3.35]:
		var socket := CylinderMesh.new()
		socket.top_radius=.21;socket.bottom_radius=.23;socket.height=.055;socket.radial_segments=32
		ModelGeometry.part(self,"ArcadeKeyBezel",socket,Vector3(x,-.045,-4.97),_metal)
		var button := ModelGeometry.lathe([Vector2(0,-.045),Vector2(.16,-.045),Vector2(.17,0),Vector2(.145,.065),Vector2(0,.065)],32)
		ModelGeometry.part(self,"PorcelainArcadeKey",button,Vector3(x,0,-4.97),_ivory if x < -3 else _light)

func _build_details() -> void:
	# Side insets and ventilation reveal the volume even at the gameplay camera angle.
	for x in [-4.91,4.91]:
		_box("SideServiceCover",Vector3(.035,.42,4.1),Vector3(x,-.8,0),.015,_rubber)
		for i in 12:
			_box("VentLouvre",Vector3(.045,.19,.075),Vector3(x*1.003,-.8,-1.6+i*.28),.018,_enamel)
	_box("RearInstrumentPod",Vector3(4.5,.26,.38),Vector3(0,.05,4.63),.12,_shell)
	for i in 9:
		var led := SphereMesh.new()
		led.radius=.032;led.height=.064;led.radial_segments=12;led.rings=6
		ModelGeometry.part(self,"StatusLamp",led,Vector3(-.72+i*.18,.2,4.63),_light)


func _build_terminal_console() -> void:
	# Keep every original control in the scene so Classic can be restored instantly.
	for node in find_children("*", "Node3D", true, false):
		# GLB deduplicates repeated node names; locate both old keys by geometry too.
		if node is MeshInstance3D and node.position.z < -4.7 and node.position.z > -5.3 and node.position.y > -.1 and node.position.x < -2.0:
			_classic_controls.append(node)
			continue
		for prefix in ["MakerPlate", "EmbossedMakerName", "CoinEscutcheon", "CoinSlot", "ArcadeKeyBezel", "PorcelainArcadeKey", "ConsoleInset"]:
			if String(node.name).begins_with(prefix):
				_classic_controls.append(node)
				break
	_terminal_console = Node3D.new()
	_terminal_console.name = "TerminalConsole"
	add_child(_terminal_console)
	var shell := ModelGeometry.material(Color("172a35"), .38, .3)
	ModelGeometry.part(_terminal_console, "ExtendedControlDeck", ModelGeometry.rounded_box(Vector3(9.4, .30, 2.4), .11), Vector3(0, -.34, -5.55), shell)
	var mount := Node3D.new()
	mount.name = "TiltedDisplayMount"
	mount.position = Vector3(.9, 0, -5.95)
	mount.rotation.x = deg_to_rad(-20)
	_terminal_console.add_child(mount)
	var bezel := ModelGeometry.material(Color("172a35"), .35, .4)
	ModelGeometry.part(mount, "ScreenBezel", ModelGeometry.rounded_box(Vector3(7.0, .10, 1.38), .08), Vector3(0, -.04, 0), bezel)
	_terminal = preload("res://scripts/presentation/cabinet_terminal.gd").new()
	mount.add_child(_terminal)
	var metal := ModelGeometry.material(Color("c5a77b"), .72, .24)
	ModelGeometry.part(mount, "RolledScreenTrim", ModelGeometry.rect_frame(Vector2(6.94, 1.33), .12, .035, .035), Vector3(0, .015, 0), metal)
	ModelGeometry.part(_terminal_console, "RightMakerPlate", ModelGeometry.rounded_box(Vector3(1.7, .035, .44), .035), Vector3(-3.6, -.12, -5.95), metal)
	var logo := Label3D.new()
	logo.text = "К А С К А Д"
	logo.font_size = 34
	logo.pixel_size = .006
	logo.modulate = Color("243840")
	logo.outline_size = 0
	logo.position = Vector3(-3.6, -.09, -5.95)
	logo.rotation = Vector3(-PI * .5, PI, 0)
	_terminal_console.add_child(logo)
	set_terminal_enabled(terminal_enabled)


func set_terminal_enabled(enabled: bool) -> void:
	terminal_enabled = enabled
	if _terminal_console != null:
		_terminal_console.visible = enabled
	for control in _classic_controls:
		control.visible = not enabled


func show_terminal_info(title: String, text: String, detail: String) -> void:
	if _terminal != null:
		_terminal.show_info(title, text, detail)
