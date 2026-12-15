class_name ModelGeometry
extends RefCounted

## Authored mesh construction shared by the cabinet, mechanical parts and tokens.
## Clockwise faces, outward normals and real bevels; no screen-space substitutes.
static func rounded_box(dimensions: Vector3, radius: float, steps: int = 6) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := dimensions * 0.5
	var core := half - Vector3.ONE * minf(radius, minf(half.x, minf(half.y, half.z)) * 0.98)
	var bevel := half.x - core.x
	var faces := [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP],
		[Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP],
		[Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
	]
	# Extra coordinates at the bevel tangencies keep the large faces genuinely flat.
	for face in faces:
		var normal: Vector3 = face[0]
		var right: Vector3 = face[1]
		var up: Vector3 = face[2]
		var u_extent := absf(right.dot(half))
		var v_extent := absf(up.dot(half))
		var us := _bevel_coordinates(u_extent, bevel, steps)
		var vs := _bevel_coordinates(v_extent, bevel, steps)
		for j in range(vs.size() - 1):
			for i in range(us.size() - 1):
				var points: Array[Vector3] = []
				var normals: Array[Vector3] = []
				for uv in [Vector2(us[i], vs[j]), Vector2(us[i+1], vs[j]), Vector2(us[i], vs[j+1]), Vector2(us[i+1], vs[j+1])]:
					var p: Vector3 = normal * absf(normal.dot(half)) + right * uv.x + up * uv.y
					var closest := p.clamp(-core, core)
					var n := (p - closest).normalized()
					points.append(closest + n * bevel)
					normals.append(n)
				_smooth_triangle(tool, points[0], points[2], points[1], normals[0], normals[2], normals[1])
				_smooth_triangle(tool, points[1], points[2], points[3], normals[1], normals[2], normals[3])
	return tool.commit()

static func _bevel_coordinates(extent: float, radius: float, steps: int) -> Array[float]:
	var result: Array[float] = []
	for i in range(steps + 1): result.append(-extent + radius * float(i) / float(steps))
	for i in range(steps + 1): result.append(extent - radius + radius * float(i) / float(steps))
	return result

static func _smooth_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b-a).cross(c-a).length_squared() < 0.00000000001: return
	if -(b-a).cross(c-a).dot(na + nb + nc) < 0:
		var temp := b; b = c; c = temp
		var nt := nb; nb = nc; nc = nt
	for pair in [[a,na], [b,nb], [c,nc]]:
		tool.set_normal(pair[1])
		tool.set_uv(Vector2(pair[0].x, pair[0].z))
		tool.add_vertex(pair[0])

static func flat_triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := -(b-a).cross(c-a)
	if normal.length_squared() < 0.00000000001: return
	if normal.dot((a+b+c) / 3.0) < 0:
		var temp := b; b = c; c = temp
		normal = -normal
	normal = normal.normalized()
	_smooth_triangle(tool, a,b,c,normal,normal,normal)

static func polygon(sides: int, radius: float, corner: float = 0.0, angle: float = 0.0) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		var a := angle + TAU * float(i-1) / sides
		var b := angle + TAU * float(i) / sides
		var c := angle + TAU * float(i+1) / sides
		var vertex := Vector2(cos(b), sin(b)) * radius
		if corner <= 0:
			points.append(vertex)
		else:
			var start := vertex.lerp(Vector2(cos(a), sin(a)) * radius, corner)
			var finish := vertex.lerp(Vector2(cos(c), sin(c)) * radius, corner)
			for j in 5:
				var t := float(j) / 4.0
				points.append(start * pow(1-t,2) + vertex * 2*(1-t)*t + finish * t*t)
	return points

static func token(contour: PackedVector2Array, profile: Array[Vector2]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(profile.size()-1):
		for i in contour.size():
			var next := (i+1) % contour.size()
			var a := Vector3(contour[i].x * profile[j].x, profile[j].y, contour[i].y * profile[j].x)
			var b := Vector3(contour[next].x * profile[j].x, profile[j].y, contour[next].y * profile[j].x)
			var c := Vector3(contour[i].x * profile[j+1].x, profile[j+1].y, contour[i].y * profile[j+1].x)
			var d := Vector3(contour[next].x * profile[j+1].x, profile[j+1].y, contour[next].y * profile[j+1].x)
			flat_triangle(tool,a,b,c)
			flat_triangle(tool,b,d,c)
	return tool.commit()

static func lathe(profile: Array[Vector2], segments: int = 48) -> ArrayMesh:
	var contour := polygon(segments, 1.0)
	return token(contour, profile)

static func rect_frame(dimensions: Vector2, corner: float, width: float, height: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var path: Array[Vector3] = []
	var normals: Array[Vector3] = []
	var half := dimensions * .5
	for q in 4:
		var centre := Vector2(half.x-corner, half.y-corner)
		if q == 1: centre.x = -centre.x
		elif q == 2: centre = -centre
		elif q == 3: centre.y = -centre.y
		for j in 9:
			var angle := float(q) * PI*.5 + float(j)/8.0*PI*.5
			var n := Vector3(cos(angle),0,sin(angle))
			path.append(Vector3(centre.x,0,centre.y) + n*corner)
			normals.append(n)
	for i in path.size():
		var next := (i+1) % path.size()
		for j in 12:
			var angles := [TAU*float(j)/12.0,TAU*float(j+1)/12.0]
			var points: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for k in [i,next]:
				for angle in angles:
					points.append(path[k] + normals[k]*cos(angle)*width*.5 + Vector3.UP*sin(angle)*height*.5)
					ns.append((normals[k]*cos(angle) + Vector3.UP*sin(angle)).normalized())
			_smooth_triangle(tool,points[0],points[2],points[1],ns[0],ns[2],ns[1])
			_smooth_triangle(tool,points[1],points[2],points[3],ns[1],ns[2],ns[3])
	return tool.commit()

static func material(color: Color, metal: float = 0.0, rough: float = .35, emission: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	mat.clearcoat_enabled = true
	mat.clearcoat = .55
	mat.clearcoat_roughness = .18
	if emission > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat

static func part(parent: Node3D, name: String, mesh: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.position = position
	node.material_override = material
	parent.add_child(node)
	return node
