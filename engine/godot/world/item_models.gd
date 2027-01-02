class_name ItemModels
extends RefCounted
## Simple stand-in models for items: on the ground, in the hand and in icons.
## Long things point up (+Y) with the grip near the origin when held.


static func on_ground(item: String, color: Color, number: int) -> Node3D:
	var root: Node3D = Node3D.new()
	match item:
		"berry":
			ball(root, Vector3(0, 0.3, 0), Vector3(0.55, 0.42, 0.55), Color("2f6b2a"))
			ball(root, Vector3(0.3, 0.2, 0.15), Vector3(0.35, 0.3, 0.35), Color("3b7d33"))
			for i: int in 9:
				var a: float = i * 2.4 + number
				ball(root, Vector3(cos(a) * 0.45, 0.3 + sin(i * 1.9) * 0.2, sin(a) * 0.45), Vector3.ONE * 0.075, color)
		"stone":
			ball(root, Vector3(0, 0.14, 0), Vector3(0.3, 0.2, 0.24), color)
			ball(root, Vector3(0.28, 0.09, 0.12), Vector3(0.17, 0.13, 0.16), color.darkened(0.15))
		"wood":
			for i: int in 3:
				rod(root, Vector3(i * 0.1 - 0.1, 0.09 + i * 0.07, 0), Vector3(PI * 0.5, i * 0.7, 0), 1.0, 0.07, color)
		_:
			var tool: Node3D = held(item, color)
			tool.position.y = 0.3
			root.add_child(tool)
	return root


static func held(item: String, color: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	var handle: Color = Color("7a4f2c")
	match item:
		"spear", "claw_spear":
			rod(root, Vector3(0, 0.35, 0), Vector3.ZERO, 1.9, 0.024, handle)
			cone(root, Vector3(0, 1.42, 0), Vector3.ZERO, 0.3, 0.06, color, 0.45)
			rod(root, Vector3(0, 1.24, 0), Vector3.ZERO, 0.12, 0.036, Color("cbb489"))
			if item == "claw_spear":
				for side: float in [-1.0, 1.0]:
					cone(root, Vector3(0.07 * side, 1.3, 0), Vector3(0, 0, -0.7 * side), 0.22, 0.03, color, 0.6)
		"stone_pick":
			rod(root, Vector3(0, 0.2, 0), Vector3.ZERO, 0.85, 0.028, handle)
			for side: float in [-1.0, 1.0]:
				cone(root, Vector3(0, 0.55, 0.15 * side), Vector3(1.75 * side, 0, 0), 0.34, 0.065, color, 0.7)
			rod(root, Vector3(0, 0.56, 0), Vector3.ZERO, 0.13, 0.05, Color("cbb489"))
		"hatchet":
			rod(root, Vector3(0, 0.16, 0), Vector3.ZERO, 0.68, 0.028, handle)
			cone(root, Vector3(0, 0.42, -0.13), Vector3(PI * 0.5, 0, 0), 0.26, 0.13, color, 0.3)
			ball(root, Vector3(0, 0.42, 0.04), Vector3(0.05, 0.075, 0.07), color.darkened(0.1))
			rod(root, Vector3(0, 0.42, 0), Vector3.ZERO, 0.1, 0.045, Color("cbb489"))
		"fiber":
			for i: int in 7:
				rod(root, Vector3((i - 3) * 0.022, 0.13, (i % 3) * 0.02), Vector3(0.1 * (i % 3 - 1), 0, (i - 3) * -0.09), 0.34, 0.012, color.darkened(0.08 * (i % 3)))
			rod(root, Vector3(0, 0.1, 0.02), Vector3(0, 0, PI * 0.5), 0.15, 0.03, color.darkened(0.3))
		"hide":
			ball(root, Vector3(0, 0.06, 0), Vector3(0.2, 0.03, 0.15), color)
			ball(root, Vector3(0.02, 0.11, 0), Vector3(0.17, 0.03, 0.12), color.lightened(0.12))
			ball(root, Vector3(-0.02, 0.155, 0.01), Vector3(0.14, 0.028, 0.1), color.darkened(0.12))
		"scanner":
			rod(root, Vector3(0, 0.02, 0), Vector3.ZERO, 0.26, 0.035, Color("2b2f34"))
			rod(root, Vector3(0, 0.2, 0), Vector3(PI * 0.5, 0, 0), 0.07, 0.12, Color("4a5058"))
			rod(root, Vector3(0, 0.2, 0.02), Vector3(PI * 0.5, 0, 0), 0.07, 0.095, color)
			cone(root, Vector3(0, 0.38, 0), Vector3.ZERO, 0.14, 0.03, color.lightened(0.3))
		"build_plan":
			# A rolled-up drawing with a band around it.
			rod(root, Vector3(0, 0.2, 0), Vector3.ZERO, 0.42, 0.045, color)
			rod(root, Vector3(0, 0.2, 0), Vector3.ZERO, 0.05, 0.05, Color("e9e4d4"))
			rod(root, Vector3(0, 0.43, 0), Vector3.ZERO, 0.02, 0.03, color.lightened(0.4))
		"drill":
			rod(root, Vector3(0, 0.15, 0), Vector3.ZERO, 0.45, 0.09, Color("3a3d42"))
			rod(root, Vector3(0, 0.42, 0), Vector3.ZERO, 0.14, 0.11, color)
			cone(root, Vector3(0, 0.65, 0), Vector3.ZERO, 0.36, 0.075, Color("b9bec4"))
		"berry":
			for i: int in 6:
				ball(root, Vector3(cos(i * 1.9) * 0.06, 0.03 + (i % 3) * 0.045, sin(i * 1.9) * 0.06), Vector3.ONE * 0.045, color)
			ball(root, Vector3(0.05, 0.16, 0), Vector3(0.07, 0.015, 0.04), Color("3b7d33"))
		"raw_meat":
			ball(root, Vector3(0, 0.1, 0), Vector3(0.13, 0.1, 0.09), color)
			rod(root, Vector3(0.14, 0.2, 0), Vector3(0, 0, -0.9), 0.16, 0.022, Color("eee3cd"))
			ball(root, Vector3(0.21, 0.25, 0), Vector3.ONE * 0.034, Color("eee3cd"))
		"tranq_dart":
			# A long needle, a fat glass full of sleeping juice between two bands, and a tuft at the end
			rod(root, Vector3(0, 0.14, 0), Vector3.ZERO, 0.22, 0.050, color)
			for y: float in [0.03, 0.25]:
				rod(root, Vector3(0, y, 0), Vector3.ZERO, 0.03, 0.058, Color("d9b25c"))
			cone(root, Vector3(0, 0.295, 0), Vector3.ZERO, 0.07, 0.040, Color("d9b25c"))
			cone(root, Vector3(0, 0.38, 0), Vector3.ZERO, 0.24, 0.013, Color("eef0f0"))
			cone(root, Vector3(0, -0.04, 0), Vector3.ZERO, 0.15, 0.080, Color("3fb6c9"))
		"saddle":
			root.add_child(Saddle.loose())
		"claw":
			cone(root, Vector3(0, 0.08, 0), Vector3(0, 0, 0.35), 0.2, 0.045, color)
			cone(root, Vector3(-0.07, 0.2, 0), Vector3(0, 0, 1.0), 0.14, 0.028, color.lightened(0.12))
		"wood":
			rod(root, Vector3(0, 0.12, 0), Vector3(0, 0, 0.3), 0.55, 0.05, color)
			rod(root, Vector3(0.05, 0.12, 0.05), Vector3(0.2, 0, -0.3), 0.5, 0.042, color.darkened(0.15))
		_:
			ball(root, Vector3(0, 0.08, 0), Vector3(0.12, 0.09, 0.1), color)
			ball(root, Vector3(0.08, 0.04, 0.05), Vector3(0.07, 0.055, 0.06), color.darkened(0.15))
	return root


static func ball(root: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	var s: SphereMesh = SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 10
	s.rings = 5
	_add(root, s, at, Vector3.ZERO, color).scale = size


static func rod(root: Node3D, at: Vector3, turn: Vector3, length: float, radius: float, color: Color) -> void:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = radius * 0.88
	c.bottom_radius = radius
	c.height = length
	c.radial_segments = 7
	c.rings = 1
	_add(root, c, at, turn, color)


static func cone(root: Node3D, at: Vector3, turn: Vector3, length: float, radius: float, color: Color, flat: float = 1.0) -> void:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = radius
	c.height = length
	c.radial_segments = 6
	c.rings = 1
	_add(root, c, at, turn, color).scale = Vector3(1, 1, flat)


static func _add(root: Node3D, mesh: Mesh, at: Vector3, turn: Vector3, color: Color) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.rotation = turn
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	m.material_override = mat
	m.visibility_range_end = 220.0
	root.add_child(m)
	return m
