extends RefCounted


static func mesh_for(type_value: int) -> Mesh:
	match type_value:
		GridManager.PieceType.RED:
			return _make_red_orb()
		GridManager.PieceType.BLUE:
			return _make_rounded_cube(0.33, 0.11, 9)
		GridManager.PieceType.GREEN:
			return _make_green_spire()
		GridManager.PieceType.YELLOW:
			return _make_yellow_token()
		GridManager.PieceType.PURPLE:
			return _make_crystal_cluster()
		GridManager.PieceType.ORANGE:
			return _make_twisted_torus()
	return null


static func _make_red_orb() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := SphereMesh.new()
	body.radius = 0.33
	body.height = 0.66
	body.radial_segments = 28
	body.rings = 14
	tool.append_from(body, 0, Transform3D(Basis.IDENTITY, Vector3.ZERO))
	var bump := SphereMesh.new()
	bump.radius = 0.105
	bump.height = 0.21
	bump.radial_segments = 14
	bump.rings = 7
	tool.append_from(
		bump,
		0,
		Transform3D(Basis.IDENTITY, Vector3(-0.21, 0.22, 0.04))
	)
	tool.append_from(
		bump,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.21, 0.22, 0.04))
	)
	var crown := SphereMesh.new()
	crown.radius = 0.09
	crown.height = 0.18
	crown.radial_segments = 12
	crown.rings = 6
	tool.append_from(
		crown,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.0))
	)
	return tool.commit()


static func _make_rounded_cube(half_size: float, radius: float, subdivisions: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var core := maxf(half_size - radius, 0.001)
	var faces: Array[Dictionary] = [
		{"normal": Vector3(1, 0, 0), "right": Vector3(0, 0, -1), "up": Vector3(0, 1, 0)},
		{"normal": Vector3(-1, 0, 0), "right": Vector3(0, 0, 1), "up": Vector3(0, 1, 0)},
		{"normal": Vector3(0, 1, 0), "right": Vector3(1, 0, 0), "up": Vector3(0, 0, -1)},
		{"normal": Vector3(0, -1, 0), "right": Vector3(1, 0, 0), "up": Vector3(0, 0, 1)},
		{"normal": Vector3(0, 0, 1), "right": Vector3(1, 0, 0), "up": Vector3(0, 1, 0)},
		{"normal": Vector3(0, 0, -1), "right": Vector3(-1, 0, 0), "up": Vector3(0, 1, 0)},
	]
	var row := subdivisions + 1
	var base_offset := 0
	for face in faces:
		var face_normal: Vector3 = face["normal"]
		var face_right: Vector3 = face["right"]
		var face_up: Vector3 = face["up"]
		for j in row:
			var v := float(j) / float(subdivisions) * 2.0 - 1.0
			for i in row:
				var u := float(i) / float(subdivisions) * 2.0 - 1.0
				var point := face_normal * half_size + face_right * (u * half_size) + face_up * (v * half_size)
				var clamped := Vector3(
					clampf(point.x, -core, core),
					clampf(point.y, -core, core),
					clampf(point.z, -core, core)
				)
				var offset := point - clamped
				var normal := offset.normalized()
				tool.set_normal(normal)
				tool.set_uv(Vector2((u + 1.0) * 0.5, (v + 1.0) * 0.5))
				tool.add_vertex(clamped + normal * radius)
		for j in subdivisions:
			for i in subdivisions:
				var index := base_offset + j * row + i
				tool.add_index(index)
				tool.add_index(index + row)
				tool.add_index(index + 1)
				tool.add_index(index + 1)
				tool.add_index(index + row)
				tool.add_index(index + row + 1)
		base_offset += row * row
	tool.generate_tangents()
	return tool.commit()


static func _make_green_spire() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := CylinderMesh.new()
	base.top_radius = 0.2
	base.bottom_radius = 0.42
	base.height = 0.38
	base.radial_segments = 4
	base.rings = 1
	tool.append_from(
		base,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, -0.16, 0.0))
	)
	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.2
	tip.height = 0.38
	tip.radial_segments = 4
	tip.rings = 1
	tool.append_from(
		tip,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.21, 0.0))
	)
	return tool.commit()


static func _make_yellow_token() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := CylinderMesh.new()
	body.top_radius = 0.31
	body.bottom_radius = 0.31
	body.height = 0.48
	body.radial_segments = 6
	body.rings = 2
	tool.append_from(
		body,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, -0.04, 0.0))
	)
	var top_cap := CylinderMesh.new()
	top_cap.top_radius = 0.25
	top_cap.bottom_radius = 0.29
	top_cap.height = 0.14
	top_cap.radial_segments = 6
	top_cap.rings = 1
	tool.append_from(
		top_cap,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.27, 0.0))
	)
	var bottom_cap := CylinderMesh.new()
	bottom_cap.top_radius = 0.29
	bottom_cap.bottom_radius = 0.24
	bottom_cap.height = 0.12
	bottom_cap.radial_segments = 6
	bottom_cap.rings = 1
	tool.append_from(
		bottom_cap,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, -0.33, 0.0))
	)
	return tool.commit()


static func _make_crystal_cluster() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main := SphereMesh.new()
	main.radius = 0.26
	main.height = 0.8
	main.radial_segments = 6
	main.rings = 4
	tool.append_from(
		main,
		0,
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.0))
	)
	var shard := SphereMesh.new()
	shard.radius = 0.15
	shard.height = 0.46
	shard.radial_segments = 4
	shard.rings = 2
	tool.append_from(
		shard,
		0,
		Transform3D(
			Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(-28.0)),
			Vector3(-0.22, -0.16, 0.08)
		)
	)
	tool.append_from(
		shard,
		0,
		Transform3D(
			Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(32.0)),
			Vector3(0.23, -0.19, -0.04)
		)
	)
	return tool.commit()


static func _make_twisted_torus() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 36
	var sides := 16
	var center_radius := 0.265
	var tube_radius := 0.108
	var eps := 0.01
	for ring_index in rings:
		var theta := TAU * float(ring_index) / float(rings)
		for side_index in sides:
			var phi := TAU * float(side_index) / float(sides)
			var point := _torus_point(theta, phi, center_radius, tube_radius)
			var tangent_theta := _torus_point(theta + eps, phi, center_radius, tube_radius) \
				- _torus_point(theta - eps, phi, center_radius, tube_radius)
			var tangent_phi := _torus_point(theta, phi + eps, center_radius, tube_radius) \
				- _torus_point(theta, phi - eps, center_radius, tube_radius)
			var normal := tangent_phi.cross(tangent_theta).normalized()
			tool.set_normal(normal)
			tool.set_uv(Vector2(float(ring_index) / float(rings), float(side_index) / float(sides)))
			tool.add_vertex(point)
	for ring_index in rings:
		var next_ring := (ring_index + 1) % rings
		for side_index in sides:
			var next_side := (side_index + 1) % sides
			var a := ring_index * sides + side_index
			var b := ring_index * sides + next_side
			var c := next_ring * sides + side_index
			var d := next_ring * sides + next_side
			tool.add_index(a)
			tool.add_index(c)
			tool.add_index(b)
			tool.add_index(b)
			tool.add_index(c)
			tool.add_index(d)
	tool.generate_tangents()
	return tool.commit()


static func _torus_point(
	theta: float,
	phi: float,
	center_radius: float,
	tube_radius: float
) -> Vector3:
	var ripple := 1.0 + 0.14 * sin(theta * 7.0 + phi * 2.0)
	var radius := tube_radius * ripple
	var ring_radius := center_radius + radius * cos(phi)
	return Vector3(
		ring_radius * cos(theta),
		radius * sin(phi),
		ring_radius * sin(theta)
	)
