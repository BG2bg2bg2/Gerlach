class_name Models extends RefCounted
## Every model in the game. All original, all made here.

const WOOD := Color("7a5230")
const WOOD_LIGHT := Color("b98a55")
const STONE := Color("8d9096")
const ROPE := Color("cbb27a")
const LEAF := Color("4f9a3a")
const LEAF_TIP := Color("9ccb4e")

static var _cache := {}

static func item(id: String) -> ArrayMesh:
	if not _cache.has(id):
		_cache[id] = _item(id)
	return _cache[id]

static func plant(id: String) -> ArrayMesh:
	if not _cache.has("n_" + id):
		_cache["n_" + id] = _plant(id)
	return _cache["n_" + id]

static func _item(id: String) -> ArrayMesh:
	var s := Shape.new()
	match id:
		"pick": # held upright, head at the top
			s.tube([Vector3(0, -0.32, 0), Vector3(0.01, 0, 0), Vector3(0, 0.36, 0)], [0.026, 0.022, 0.028], WOOD_LIGHT, Color(0, 0, 0, 0), 6)
			s.tube([Vector3(0, 0.23, -0.30), Vector3(0, 0.31, -0.14), Vector3(0, 0.33, 0.02), Vector3(0, 0.30, 0.15)], [0.008, Vector2(0.035, 0.05), Vector2(0.045, 0.062), Vector2(0.04, 0.035)], STONE, Color(0, 0, 0, 0), 6)
			s.tube([Vector3(0, 0.25, 0), Vector3(0, 0.39, 0)], [0.043, 0.043], ROPE, Color(0, 0, 0, 0), 6)
		"spear":
			s.tube([Vector3(0, -0.75, 0), Vector3(0.012, 0, 0), Vector3(0, 0.85, 0)], [0.019, 0.022, 0.018], WOOD_LIGHT, Color(0, 0, 0, 0), 6)
			s.tube([Vector3(0, 0.80, 0), Vector3(0, 0.90, 0), Vector3(0, 1.12, 0)], [Vector2(0.03, 0.014), Vector2(0.052, 0.02), 0.002], Color("a7abb3"), Color(0, 0, 0, 0), 6)
			s.tube([Vector3(0, 0.70, 0), Vector3(0, 0.85, 0)], [0.028, 0.03], ROPE, Color(0, 0, 0, 0), 6)
		"campfire":
			for i in 9:
				var a := TAU * i / 9.0
				s.blob(Vector3(cos(a) * 0.52, 0.08, sin(a) * 0.52), Vector3(0.15, 0.12, 0.13), STONE.darkened(0.08 * (i % 3)), 0.18, i + 3)
			for i in 5:
				var a := TAU * i / 5.0
				s.tube([Vector3(cos(a) * 0.36, 0.05, sin(a) * 0.36), Vector3(cos(a) * -0.04, 0.42, sin(a) * -0.04)], [0.055, 0.04], WOOD, Color(0, 0, 0, 0), 6)
			s.blob(Vector3(0, 0.04, 0), Vector3(0.34, 0.06, 0.34), Color("2b2624"), 0.1, 2)
		"bed":
			for x: float in [-0.42, 0.42]:
				s.tube([Vector3(x, 0.12, -0.98), Vector3(x, 0.12, 0.98)], [0.06, 0.055], WOOD, Color(0, 0, 0, 0), 6)
			for z: float in [-0.9, -0.3, 0.3, 0.9]:
				s.tube([Vector3(-0.52, 0.19, z), Vector3(0.52, 0.19, z)], [0.04, 0.04], WOOD_LIGHT, Color(0, 0, 0, 0), 6)
			for i in 9:
				var z := -0.85 + i * 0.2
				s.leaf(Vector3(-0.5, 0.26 + 0.01 * (i % 2), z), Vector3.RIGHT, 1.0, 0.16, 0.0, LEAF.darkened(0.06 * (i % 3)), LEAF_TIP)
			s.blob(Vector3(0, 0.32, -0.78), Vector3(0.32, 0.09, 0.15), Color("d8c48c"), 0.08, 4)
		"hands":
			var skin := Color("b97a52")
			s.blob(Vector3(0, 0.3, 0), Vector3(0.17, 0.19, 0.09), skin)
			for i in 4:
				s.tube([Vector3(-0.12 + i * 0.08, 0.4, 0), Vector3(-0.15 + i * 0.1, 0.64 + 0.04 * (i % 3), 0)], [0.042, 0.03], skin, Color(0, 0, 0, 0), 6)
			s.tube([Vector3(-0.12, 0.24, 0), Vector3(-0.3, 0.42, 0)], [0.045, 0.032], skin, Color(0, 0, 0, 0), 6)
			s.tube([Vector3(0, 0, 0), Vector3(0, 0.2, 0)], [0.08, 0.09], skin, Color(0, 0, 0, 0), 7)
		"wood":
			for v: Array in [[-0.13, 0.1, 0.0], [0.13, 0.1, 0.03], [0.0, 0.3, 0.01]]:
				s.tube([Vector3(v[0], v[1], -0.36 + v[2]), Vector3(v[0], v[1], 0.36 + v[2])], [0.115, 0.105], WOOD, Color(0, 0, 0, 0), 7)
				s.tube([Vector3(v[0], v[1], 0.355 + v[2]), Vector3(v[0], v[1], 0.37 + v[2])], [0.085, 0.085], WOOD_LIGHT, Color(0, 0, 0, 0), 7)
		"stone":
			s.blob(Vector3(0, 0.16, 0), Vector3(0.27, 0.19, 0.22), STONE, 0.16, 5)
		"fiber":
			for i in 7:
				s.tube([Vector3(-0.09 + i * 0.03, 0, 0.03 * (i % 3)), Vector3(-0.03 + i * 0.01, 0.25, 0), Vector3(-0.21 + i * 0.07, 0.62, 0.05 * (i % 2))], [0.016, 0.02, 0.004], LEAF_TIP.darkened(0.08 * (i % 3)), Color(0, 0, 0, 0), 5)
			s.tube([Vector3(0, 0.2, 0), Vector3(0, 0.3, 0)], [0.075, 0.075], ROPE, Color(0, 0, 0, 0), 7)
		"berry":
			for i in 6:
				var a := TAU * i / 5.0
				var r := 0.12 if i < 5 else 0.0
				s.blob(Vector3(cos(a) * r, 0.12 + (0.13 if i == 5 else 0.0), sin(a) * r), Vector3(0.09, 0.09, 0.09), Color("c22a4c").lightened(0.05 * (i % 3)))
			s.leaf(Vector3(0, 0.3, 0), Vector3(0.8, 0.3, 0.2).normalized(), 0.25, 0.07, 0.05, LEAF, LEAF_TIP)
		"raw_meat", "cooked_meat":
			var c := Color("c9433f") if id == "raw_meat" else Color("8a4a22")
			s.blob(Vector3(0, 0.2, 0), Vector3(0.27, 0.19, 0.17), c, 0.06, 3)
			s.tube([Vector3(0.18, 0.2, 0), Vector3(0.44, 0.24, 0)], [0.04, 0.035], Color("efe6d2"), Color(0, 0, 0, 0), 6)
			s.blob(Vector3(0.45, 0.24, 0), Vector3(0.055, 0.07, 0.05), Color("efe6d2"))
		"hide":
			s.tube([Vector3(-0.32, 0.12, 0), Vector3(0.32, 0.12, 0)], [0.13, 0.13], Color("8f7a4d"), Color("c9b183"), 9, Color("6c5a38"))
			s.tube([Vector3(-0.05, 0.12, 0), Vector3(0.05, 0.12, 0)], [0.14, 0.14], ROPE, Color(0, 0, 0, 0), 9)
		"sand", "dirt", "ore":
			var c: Color = {"sand": Color("e6cf95"), "dirt": Color("7b5637"), "ore": Color("5d636e")}[id]
			s.blob(Vector3(0, 0.1, 0), Vector3(0.3, 0.17, 0.27), c, 0.1 if id != "ore" else 0.2, 6)
			if id == "ore":
				for i in 5:
					var a := TAU * i / 5.0
					s.blob(Vector3(cos(a) * 0.2, 0.17, sin(a) * 0.18), Vector3(0.05, 0.06, 0.05), Color("e58b3a"), 0.2, i)
	return s.done()

static func _plant(id: String) -> ArrayMesh:
	var s := Shape.new()
	match id:
		"palm":
			s.tube([Vector3(0, -0.6, 0), Vector3(0.1, 1.2, 0), Vector3(0.4, 3.0, 0), Vector3(0.95, 5.0, 0.1), Vector3(1.4, 6.3, 0.1)], [0.3, 0.23, 0.18, 0.16, 0.15], Color("9a7a52"), Color(0, 0, 0, 0), 7, Color("7f633f"))
			for i in 9:
				var a := TAU * i / 9.0
				s.leaf(Vector3(1.4, 6.3, 0.1), Vector3(cos(a), 0.42 - 0.2 * (i % 2), sin(a)).normalized(), 3.0, 0.42, 1.9, LEAF, LEAF_TIP)
			for i in 3:
				s.blob(Vector3(1.4 + cos(i * 2.1) * 0.2, 6.08, 0.1 + sin(i * 2.1) * 0.2), Vector3(0.15, 0.17, 0.15), Color("6d4a2a"))
		"tree":
			s.tube([Vector3(0, -0.8, 0), Vector3(0.05, 0.5, 0), Vector3(0, 3.2, 0.1), Vector3(0.15, 5.6, 0)], [0.62, 0.40, 0.32, 0.2], Color("6b4a30"), Color(0, 0, 0, 0), 7)
			s.tube([Vector3(0, 3.1, 0.1), Vector3(1.4, 4.6, 0.4)], [0.17, 0.09], Color("6b4a30"), Color(0, 0, 0, 0), 5)
			s.tube([Vector3(0, 3.6, 0.1), Vector3(-1.2, 5.0, -0.6)], [0.15, 0.08], Color("6b4a30"), Color(0, 0, 0, 0), 5)
			var dark := Color("2f6b34")
			s.blob(Vector3(0.1, 6.6, 0), Vector3(2.2, 1.5, 2.2), Color("5aa544"), 0.13, 11, dark)
			s.blob(Vector3(1.6, 5.2, 0.5), Vector3(1.5, 1.05, 1.5), Color("4d983f"), 0.13, 12, dark)
			s.blob(Vector3(-1.4, 5.5, -0.7), Vector3(1.6, 1.1, 1.5), Color("66ad48"), 0.13, 13, dark)
		"bush":
			for i in 10:
				var a := TAU * i / 10.0
				s.leaf(Vector3(0, 0.02, 0), Vector3(cos(a), 0.9 + 0.35 * (i % 2), sin(a)).normalized(), 1.15, 0.17, 0.45, LEAF.darkened(0.1), LEAF_TIP)
			for i in 6:
				var a := TAU * i / 6.0 + 0.3
				s.blob(Vector3(cos(a) * 0.4, 0.5 + 0.1 * (i % 2), sin(a) * 0.4), Vector3(0.055, 0.055, 0.055), Color("c22a4c"))
		"boulder":
			s.blob(Vector3(0, 0.45, 0), Vector3(1.15, 0.95, 1.0), Color("9a9ca0"), 0.17, 21, Color("6d6f75"))
			s.blob(Vector3(0.85, 0.15, 0.5), Vector3(0.55, 0.45, 0.5), Color("8b8d92"), 0.17, 22, Color("6d6f75"))
		"pebble":
			s.blob(Vector3(0, 0.07, 0), Vector3(0.2, 0.13, 0.16), Color("a5a7ab"), 0.18, 31)
			s.blob(Vector3(0.23, 0.05, 0.08), Vector3(0.11, 0.08, 0.1), Color("8b8d92"), 0.18, 32)
	return s.done()
