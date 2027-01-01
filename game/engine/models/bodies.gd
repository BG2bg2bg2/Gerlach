class_name Bodies extends RefCounted
## Jointed bodies (people and dinosaurs) and how they move. Everything faces -Z.

const NONE := Color(0, 0, 0, 0)

static func _part(parent: Node3D, name: String, at: Vector3, mesh: ArrayMesh) -> Node3D:
	var n := MeshInstance3D.new()
	n.name = name
	n.position = at
	n.mesh = mesh
	parent.add_child(n)
	return n

static func make(kind: String) -> Node3D:
	var r := Node3D.new()
	match kind:
		"deinonychus": _hunter(r)
		"protoceratops": _grazer(r)
		"human": _human(r)
	return r

static func _eyes(s: Shape, x: float, y: float, z: float, size: float, iris: Color) -> void:
	for k: float in [-1.0, 1.0]:
		s.blob(Vector3(x * k, y, z), Vector3(size, size, size), iris)
		s.blob(Vector3((x + size * 0.75) * k, y, z - size * 0.25), Vector3(size, size, size) * 0.5, Color("141414"))

static func _hunter(r: Node3D) -> void:
	var skin := Color("4b6a5c")
	var belly := Color("d9c79a")
	var bar := Color("26383a")
	var crest := Color("d0632b")
	var s := Shape.new(true)
	s.tube([Vector3(0, 1.02, 0.55), Vector3(0, 1.03, 0.35), Vector3(0, 1.04, 0.05), Vector3(0, 1.08, -0.22), Vector3(0, 1.20, -0.45), Vector3(0, 1.40, -0.60), Vector3(0, 1.52, -0.68)],
		[Vector2(0.13, 0.15), Vector2(0.19, 0.22), Vector2(0.21, 0.26), Vector2(0.19, 0.23), Vector2(0.13, 0.16), Vector2(0.10, 0.12), Vector2(0.09, 0.10)], skin, belly, 10, bar)
	_part(r, "body", Vector3.ZERO, s.done())
	s = Shape.new(true)
	s.tube([Vector3(0, 0, -0.08), Vector3(0, 0.02, 0.3), Vector3(0, 0.05, 0.7), Vector3(0, 0.07, 1.1), Vector3(0, 0.10, 1.55)], [Vector2(0.14, 0.15), Vector2(0.10, 0.11), 0.07, 0.045, 0.012], skin, belly, 8, bar)
	_part(r, "tail", Vector3(0, 1.03, 0.52), s.done())
	s = Shape.new(true)
	s.tube([Vector3(0, 0, 0.12), Vector3(0, 0.04, 0), Vector3(0, 0.04, -0.14), Vector3(0, 0.0, -0.32), Vector3(0, -0.02, -0.44)], [Vector2(0.07, 0.08), Vector2(0.11, 0.115), Vector2(0.095, 0.09), Vector2(0.06, 0.05), Vector2(0.035, 0.03)], skin, NONE, 8)
	for i in 5:
		s.leaf(Vector3(0, 0.12 - i * 0.02, 0.02 + i * 0.035), Vector3(0, 0.75, 0.66).normalized(), 0.22 - i * 0.02, 0.035, 0.02, crest, Color("f0b14a"))
	_eyes(s, 0.085, 0.075, -0.09, 0.03, Color("f4c22b"))
	var head := _part(r, "head", Vector3(0, 1.54, -0.70), s.done())
	s = Shape.new(true)
	s.tube([Vector3(0, 0, 0.02), Vector3(0, -0.01, -0.18), Vector3(0, 0.0, -0.38)], [Vector2(0.075, 0.03), Vector2(0.055, 0.025), Vector2(0.025, 0.015)], belly, NONE, 6)
	for i in 5:
		for k: float in [-1.0, 1.0]:
			s.tube([Vector3((0.05 - i * 0.006) * k, 0.01, -0.12 - i * 0.055), Vector3((0.05 - i * 0.006) * k, 0.05, -0.12 - i * 0.055)], [0.009, 0.001], Color.WHITE, NONE, 4)
	_part(head, "jaw", Vector3(0, -0.055, -0.02), s.done())
	for k: float in [-1.0, 1.0]:
		var side := "L" if k < 0 else "R"
		s = Shape.new(true)
		s.tube([Vector3(0, 0.05, 0), Vector3(0.02 * k, -0.16, -0.06), Vector3(0.02 * k, -0.42, -0.14)], [Vector2(0.10, 0.13), Vector2(0.09, 0.12), Vector2(0.05, 0.06)], skin, NONE, 8)
		var leg := _part(r, "leg" + side, Vector3(0.15 * k, 0.98, 0.14), s.done())
		s = Shape.new(true)
		s.tube([Vector3(0, 0, 0), Vector3(0, -0.24, 0.16), Vector3(0, -0.50, 0.06), Vector3(0, -0.53, -0.14)], [0.052, 0.036, 0.034, Vector2(0.055, 0.02)], skin.darkened(0.15), NONE, 6)
		s.tube([Vector3(-0.04 * k, -0.49, -0.03), Vector3(-0.04 * k, -0.42, -0.10), Vector3(-0.04 * k, -0.47, -0.15)], [0.018, 0.015, 0.002], Color("1d1a18"), NONE, 5)
		_part(leg, "shin", Vector3(0.02 * k, -0.42, -0.14), s.done())
		s = Shape.new(true)
		s.tube([Vector3(0, 0, 0), Vector3(0.03 * k, -0.18, 0.05), Vector3(0.01 * k, -0.24, -0.15), Vector3(0.0, -0.30, -0.24)], [0.045, 0.03, 0.022, 0.006], skin, NONE, 6)
		for i in 4:
			s.leaf(Vector3(0.03 * k, -0.17 + i * 0.01, 0.03 - i * 0.045), Vector3(0.45 * k, -0.35, 0.8).normalized(), 0.26, 0.04, 0.03, bar, crest)
		_part(r, "arm" + side, Vector3(0.14 * k, 1.12, -0.32), s.done())

static func _grazer(r: Node3D) -> void:
	var skin := Color("a07c4e")
	var belly := Color("e3cfa2")
	var bar := Color("7a5a38")
	var s := Shape.new(true)
	s.tube([Vector3(0, 0.66, 0.62), Vector3(0, 0.70, 0.42), Vector3(0, 0.72, 0.10), Vector3(0, 0.68, -0.25), Vector3(0, 0.66, -0.50), Vector3(0, 0.68, -0.62)],
		[Vector2(0.18, 0.2), Vector2(0.29, 0.30), Vector2(0.34, 0.34), Vector2(0.28, 0.29), Vector2(0.19, 0.20), Vector2(0.15, 0.16)], skin, belly, 10, bar)
	_part(r, "body", Vector3.ZERO, s.done())
	s = Shape.new(true)
	s.tube([Vector3(0, 0, -0.1), Vector3(0, -0.02, 0.25), Vector3(0, -0.10, 0.60), Vector3(0, -0.22, 0.95)], [Vector2(0.18, 0.2), Vector2(0.12, 0.15), 0.07, 0.012], skin, belly, 8, bar)
	_part(r, "tail", Vector3(0, 0.67, 0.6), s.done())
	s = Shape.new(true)
	s.tube([Vector3(0, 0.02, 0.05), Vector3(0, 0.02, -0.12), Vector3(0, -0.03, -0.32), Vector3(0, -0.12, -0.46), Vector3(0, -0.22, -0.50)], [Vector2(0.18, 0.18), Vector2(0.19, 0.19), Vector2(0.12, 0.14), Vector2(0.06, 0.09), Vector2(0.015, 0.03)], skin, belly, 8)
	var last := Vector3.ZERO
	for i in 9: # the frill
		var a := PI * i / 8.0
		var edge := Vector3(cos(a) * 0.38, 0.08 + sin(a) * 0.46, 0.24)
		if i > 0:
			var c := Color("c8553a") if i % 2 else Color("d9a04c")
			for o: float in [0.0, 0.03]:
				var q := [Vector3(0, 0.05, -0.02 + o), last + Vector3(0, 0, o), edge + Vector3(0, 0, o)]
				if o == 0.0:
					s.tri(q[0], q[1], q[2], skin, c, c)
				else:
					s.tri(q[0], q[2], q[1], skin, c, c)
		last = edge
	_eyes(s, 0.15, 0.08, -0.17, 0.033, Color("3b2a1a"))
	_part(r, "head", Vector3(0, 0.72, -0.66), s.done())
	for v: Array in [["legL", -0.2, 0.32], ["legR", 0.2, 0.32], ["armL", -0.18, -0.32], ["armR", 0.18, -0.32]]:
		s = Shape.new(true)
		s.tube([Vector3(0, 0.06, 0), Vector3(0, -0.24, 0.03), Vector3(0, -0.48, 0), Vector3(0, -0.57, -0.03)], [Vector2(0.12, 0.14), 0.085, 0.065, Vector2(0.085, 0.09)], skin.darkened(0.1), NONE, 8)
		_part(r, v[0], Vector3(v[1], 0.58, v[2]), s.done())

static func _human(r: Node3D) -> void:
	var skin := Color("b97a52")
	var hair := Color("33231a")
	var cloth := Color("7b5a35")
	var s := Shape.new(true)
	s.tube([Vector3(0, 0.86, 0), Vector3(0, 0.96, 0), Vector3(0, 1.12, 0), Vector3(0, 1.32, 0), Vector3(0, 1.44, 0), Vector3(0, 1.50, 0), Vector3(0, 1.58, 0)],
		[Vector2(0.15, 0.11), Vector2(0.165, 0.115), Vector2(0.14, 0.10), Vector2(0.19, 0.12), Vector2(0.17, 0.10), 0.06, 0.055], skin, NONE, 10)
	s.tube([Vector3(0, 0.76, 0), Vector3(0, 0.90, 0), Vector3(0, 0.99, 0)], [Vector2(0.205, 0.155), Vector2(0.185, 0.14), Vector2(0.172, 0.125)], cloth, NONE, 10)
	s.tube([Vector3(0, 0.97, 0), Vector3(0, 1.01, 0)], [Vector2(0.178, 0.13), Vector2(0.178, 0.13)], Color("cbb27a"), NONE, 10)
	_part(r, "body", Vector3.ZERO, s.done())
	s = Shape.new(true)
	s.blob(Vector3(0, 0.11, 0), Vector3(0.105, 0.14, 0.12), skin)
	s.blob(Vector3(0, 0.155, 0.028), Vector3(0.118, 0.125, 0.122), hair, 0.05, 3)
	s.blob(Vector3(0, 0.10, -0.12), Vector3(0.018, 0.025, 0.025), skin)
	_eyes(s, 0.042, 0.125, -0.108, 0.013, Color.WHITE)
	_part(r, "head", Vector3(0, 1.58, 0), s.done())
	for k: float in [-1.0, 1.0]:
		var side := "L" if k < 0 else "R"
		s = Shape.new(true)
		s.tube([Vector3(0, 0.05, 0), Vector3(0, -0.2, 0), Vector3(0, -0.42, 0)], [Vector2(0.085, 0.09), 0.075, 0.055], skin, NONE, 8)
		var leg := _part(r, "leg" + side, Vector3(0.095 * k, 0.86, 0), s.done())
		s = Shape.new(true)
		s.tube([Vector3(0, 0.02, 0), Vector3(0, -0.18, 0.02), Vector3(0, -0.38, 0.01)], [0.056, 0.055, 0.036], skin, NONE, 8)
		s.blob(Vector3(0, -0.40, -0.05), Vector3(0.045, 0.035, 0.11), skin)
		_part(leg, "shin", Vector3(0, -0.42, 0), s.done())
		s = Shape.new(true)
		s.blob(Vector3(0, 0.01, 0), Vector3(0.062, 0.068, 0.062), skin)
		s.tube([Vector3(0, 0.0, 0), Vector3(0.02 * k, -0.16, 0), Vector3(0.02 * k, -0.30, 0)], [0.055, 0.045, 0.036], skin, NONE, 8)
		var arm := _part(r, "arm" + side, Vector3(0.215 * k, 1.40, 0), s.done())
		s = Shape.new(true)
		s.tube([Vector3(0, 0.02, 0), Vector3(0, -0.14, 0), Vector3(0, -0.25, 0)], [0.036, 0.035, 0.026], skin, NONE, 8)
		s.blob(Vector3(0, -0.29, -0.01), Vector3(0.034, 0.05, 0.04), skin)
		_part(arm, "fore", Vector3(0.02 * k, -0.30, 0), s.done())

## Moves the joints. walk = distance walked (radians), fast 0..1, hit 0..1 while striking.
static func pose(r: Node3D, walk: float, fast: float, hit: float, t: float) -> void:
	var swing := sin(walk) * lerpf(0.0, 0.75, fast)
	var strike := sin(clampf(hit, 0.0, 1.0) * PI)
	for v: Array in [["legL", swing], ["legR", -swing]]:
		var leg: Node3D = r.get_node(v[0])
		leg.rotation.x = v[1]
		if leg.has_node("shin"):
			leg.get_node("shin").rotation.x = -maxf(0.0, -v[1]) * 0.9
	var head: Node3D = r.get_node("head")
	r.get_node("body").position.y = absf(sin(walk)) * 0.035 * fast
	if r.has_node("tail"):
		r.get_node("tail").rotation = Vector3(sin(t * 1.3) * 0.05, sin(walk * 0.5 + t * 0.8) * (0.1 + 0.15 * fast), 0)
		head.rotation.x = sin(t * 0.9) * 0.06 + strike * 0.35
		if head.has_node("jaw"):
			head.get_node("jaw").rotation.x = -strike * 0.75 - maxf(sin(t * 0.7) - 0.9, 0.0) * 2.0
			r.get_node("armL").rotation.x = 0.2 + strike * 1.2
			r.get_node("armR").rotation.x = 0.2 + strike * 1.2
		else:
			r.get_node("armL").rotation.x = -swing
			r.get_node("armR").rotation.x = swing
	else:
		r.get_node("armL").rotation.x = -swing * 0.8
		r.get_node("armL/fore").rotation.x = 0.25 + 0.3 * fast
		r.get_node("armR").rotation.x = lerpf(swing * 0.8 + 0.25, 1.9, strike)
		r.get_node("armR/fore").rotation.x = lerpf(0.9, 0.2, strike)
