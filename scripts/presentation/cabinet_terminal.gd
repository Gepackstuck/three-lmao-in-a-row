extends Node3D

## A real screen on the cabinet, with restrained phosphor text and CRT lines.
var viewport: SubViewport
var heading: Label
var message: Label
var telemetry: Label
var _signature := ""


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.name = "TerminalViewport"
	viewport.size = Vector2i(1280, 208)
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	var background := ColorRect.new()
	background.size = Vector2(viewport.size)
	background.color = Color("03100b")
	viewport.add_child(background)
	var box := VBoxContainer.new()
	box.position = Vector2(26, 12)
	box.size = Vector2(1228, 184)
	box.add_theme_constant_override("separation", 3)
	viewport.add_child(box)
	heading = _label("КАСКАД / ТЕРМИНАЛ", 24, Color("4d9d70"))
	box.add_child(heading)
	message = _label("НАВЕДИ НА ФИШКУ / F1 — ПАМЯТКА", 42, Color("80ee9f"))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(message)
	telemetry = _label("ОЖИДАНИЕ ХОДА", 30, Color("6fc98d"))
	box.add_child(telemetry)
	var scanlines := ColorRect.new()
	scanlines.size = Vector2(viewport.size)
	scanlines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scan_material := ShaderMaterial.new()
	scan_material.shader = preload("res://assets/shaders/terminal_crt.gdshader")
	scanlines.material = scan_material
	viewport.add_child(scanlines)
	var screen := MeshInstance3D.new()
	screen.name = "PhosphorScreen"
	var plane := PlaneMesh.new()
	plane.size = Vector2(6.7, 1.12)
	screen.mesh = plane
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	screen.material_override = material
	# The cabinet is seen from negative Z; rotate its UVs to face the player.
	screen.rotation.y = PI
	screen.position = Vector3(0, .015, 0)
	add_child(screen)
	var glass := MeshInstance3D.new()
	glass.name = "ScreenGlass"
	glass.mesh = plane
	glass.position = screen.position + Vector3.UP * .006
	var glass_material := StandardMaterial3D.new()
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.albedo_color = Color(.22, .45, .35, .035)
	glass_material.roughness = .24
	glass_material.clearcoat_enabled = true
	glass_material.clearcoat = .35
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.material_override = glass_material
	add_child(glass)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := UiStyle.make_label(text, font_size, color)
	return label


func show_info(title: String, text: String, detail: String) -> void:
	var signature := title + text + detail
	if signature == _signature:
		return
	_signature = signature
	heading.text = title
	message.text = text.replace("\n", " / ")
	telemetry.text = detail
	# Long combined effects get a smaller font, never a clipped third line.
	message.add_theme_font_size_override("font_size", 28 if message.text.length() > 150 else (34 if message.text.length() > 95 else 42))
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
