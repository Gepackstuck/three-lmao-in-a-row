extends CanvasLayer

signal closed
const ModifierVisuals = preload("res://scripts/presentation/cell_modifier_visuals.gd")
const PIECE_SCENE = preload("res://scenes/piece.tscn")
const GREEN := Color("9fe8b7")
var _panel: PanelContainer
var _grid: GridContainer
var _scroll: ScrollContainer
var _descriptions: Array[Label] = []
var previews: Array[SubViewport] = []
var _entries: Array[Dictionary] = [
	{"kind": &"gold", "title": "ЗОЛОТО / МОНЕТА", "body": "При очистке: +3 золота. Собирай фишку по её основному цвету."},
	{"kind": &"bomb", "title": "БОМБА / ФИТИЛЬ", "body": "При очистке: взрыв 3×3 и +40 очков. Соседние бомбы запускают цепную реакцию."},
	{"kind": &"rainbow", "title": "РАДУГА / ПРИЗМА", "body": "+1 к множителю группы. Это не джокер: совпадения определяет цвет фишки."},
	{"kind": &"glass", "title": "СТЕКЛО / ОСКОЛОК", "body": "×2 очков группы со стеклом. После сбора фишка и эффект исчезают."},
	{"kind": &"blocked", "title": "БЛОКИРОВКА / ЗАМОК", "body": "Нельзя переставлять. Не падает под действием гравитации. Действует до снятия блокировки."},
	{"kind": &"frost", "title": "ИНЕЙ / КРИСТАЛЛЫ", "body": "+20 очков при сборе. Фишку можно двигать. Ледяной налёт сохраняет её основной цвет."},
	{"kind": &"restricted", "title": "ШТРАФ ЦВЕТА / УГОЛКИ", "body": "Группы отмеченного цвета дают на 50% меньше очков. Условие этажа, а не блокировка."},
	{"kind": &"combined", "title": "ПРИМЕР: ИНЕЙ + ЗОЛОТО", "body": "Эффекты сочетаются: при сборе получишь очки за иней и золото за монету."},
]


func _ready() -> void:
	layer = 29
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	root.add_child(UiStyle.make_dim_rect())
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UiStyle.make_panel_style(GREEN, 18, 18))
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := UiStyle.make_label("ЧТО ЕСТЬ ЧТО", 28, GREEN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ [ESC]"
	UiStyle.style_secondary_button(close_button, 16)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var subtitle := UiStyle.make_label("Цвет и форма — с чем собирать тройку. Значок и плитка — дополнительный эффект.", 16, UiStyle.COLOR_WHITE)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(subtitle)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(_grid)
	for entry in _entries:
		_grid.add_child(_entry_card(entry))
	var note := UiStyle.make_label("Примеры — настоящие игровые модели. Бонусы учитывают твои реликвии. Прокрути список, если не всё помещается.", 13, UiStyle.COLOR_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_layout()
	_layout.call_deferred()


func _entry_card(entry: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 138
	card.add_theme_stylebox_override("panel", UiStyle.make_card_style(GREEN.darkened(.5), 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var preview := SubViewportContainer.new()
	preview.custom_minimum_size = Vector2(116, 116)
	preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview.stretch = true
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(preview)
	var view := _create_preview(entry["kind"])
	preview.add_child(view)
	previews.append(view)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	row.add_child(info)
	var title := UiStyle.make_label(entry["title"], 16, GREEN)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(title)
	var description := UiStyle.make_label(entry["body"], 15, UiStyle.COLOR_WHITE)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(description)
	_descriptions.append(description)
	return card


func _create_preview(kind: StringName) -> SubViewport:
	var view := SubViewport.new()
	view.size = Vector2i(232, 232)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("07130f")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = .7
	view.add_child(environment)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.25
	camera.position = Vector3(0, 1.8, -2.0)
	camera.rotation_degrees.x = -42
	camera.rotation_degrees.y = 180
	view.add_child(camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, -25, 0)
	light.light_energy = 1.1
	view.add_child(light)
	var tile := MeshInstance3D.new()
	tile.mesh = ModifierVisuals.tile_mesh()
	tile.position.y = .035
	var material: Material
	var special: StringName = &"gold" if kind == &"combined" else kind
	if kind == &"frost":
		var frost_material := ShaderMaterial.new()
		frost_material.shader = preload("res://assets/shaders/frost_cell.gdshader")
		material = frost_material
	elif kind == &"restricted":
		material = ModelGeometry.material(Color("17212a"), .1, .6)
	else:
		material = ModifierVisuals.material_for(special)
	tile.material_override = material
	if kind == &"combined": tile.set_instance_shader_parameter(&"frosted", 1.0)
	view.add_child(tile)
	if kind == &"restricted":
		var corners := MeshInstance3D.new()
		corners.mesh = ModifierVisuals.tile_mesh()
		var warning := ShaderMaterial.new()
		warning.shader = preload("res://assets/shaders/restricted_cell.gdshader")
		corners.material_override = warning
		corners.position.y = .05
		view.add_child(corners)
	var piece: PieceVisual = PIECE_SCENE.instantiate()
	view.add_child(piece)
	# Initialization needs onready children, so finish the preview after it enters the tree.
	piece.ready.connect(func() -> void:
		piece.initialize(GridManager.PieceType.BLUE, Vector2i(1, 2), Vector3(0, .5, 0))
		piece.set_frozen(kind == &"frost" or kind == &"combined")
		piece.set_blocked(kind == &"blocked")
		if GridManager.SPECIAL_KINDS.has(special): piece.set_special_kind(special)
	)
	return view


func _on_viewport_resized() -> void:
	_layout()
	_layout.call_deferred()


func _layout() -> void:
	if _panel == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	_panel.position = Vector2(20, 20)
	_panel.size = viewport_size - Vector2(40, 40)
	if viewport_size.x > 1140:
		_panel.size.x = 1100
		_panel.position.x = (viewport_size.x - 1100) * .5
	_grid.columns = 2 if viewport_size.x >= 850 else 1


func show_guide(state: RunState = null) -> void:
	var gold := 3
	var bomb := 40
	var rainbow := 1
	var frost := 20
	if state != null:
		gold += RelicEffects.gold_cell_bonus(state)
		bomb += RelicEffects.bomb_score_bonus(state)
		rainbow += RelicEffects.rainbow_cell_bonus(state)
		frost += state.ice_break_bonus_extra
	_descriptions[0].text = "При очистке: +%d золота. Собирай фишку по её основному цвету." % gold
	_descriptions[1].text = "При очистке: взрыв 3×3 и +%d очков. Соседние бомбы запускают цепную реакцию." % bomb
	_descriptions[2].text = "+%d к множителю группы. Это не джокер: совпадения определяет цвет фишки." % rainbow
	_descriptions[5].text = "+%d очков при сборе. Фишку можно двигать. Ледяной налёт сохраняет её основной цвет." % frost
	_scroll.scroll_vertical = 0
	visible = true
	_layout()
	_layout.call_deferred()


func close() -> void:
	if not visible: return
	visible = false
	closed.emit()
