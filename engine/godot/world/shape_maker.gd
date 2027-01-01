class_name ShapeMaker
extends RefCounted

var points: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
var colors: PackedColorArray = PackedColorArray()
var uvs: PackedVector2Array = PackedVector2Array()
var uv2s: PackedVector2Array = PackedVector2Array()


func corner(p: Vector3, n: Vector3, c: Color, uv: Vector2, uv2: Vector2) -> void:
	points.append(p)
	normals.append(n)
	colors.append(c)
	uvs.append(uv)
	uv2s.append(uv2)


func face(a: Array, b: Array, c: Array, out: Vector3) -> void:
	var pa: Vector3 = a[0]
	var pb: Vector3 = b[0]
	var pc: Vector3 = c[0]
	var second: Array = b
	var third: Array = c
	if (pb - pa).cross(pc - pa).dot(out) > 0.0:
		second = c
		third = b
	var an: Vector3 = a[1]
	var ac: Color = a[2]
	var au: Vector2 = a[3]
	var av: Vector2 = a[4]
	var sa: Vector3 = second[0]
	var sn: Vector3 = second[1]
	var sc: Color = second[2]
	var su: Vector2 = second[3]
	var sv: Vector2 = second[4]
	var ta: Vector3 = third[0]
	var tn: Vector3 = third[1]
	var tc: Color = third[2]
	var tu: Vector2 = third[3]
	var tv: Vector2 = third[4]
	corner(pa, an, ac, au, av)
	corner(sa, sn, sc, su, sv)
	corner(ta, tn, tc, tu, tv)


func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, low: Color, high: Color, uv_around: float) -> void:
	var rings: int = path.size()
	if rings < 2 or sides < 3:
		return
	var ring_points: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	var ring_colors: Array[PackedColorArray] = []
	var ring_uvs: Array[PackedVector2Array] = []
	var travelled: float = 0.0
	var prev_side: Vector3 = Vector3.ZERO
	var have_side: bool = false
	for k in rings:
		var dir: Vector3 = _path_direction(path, k)
		var side: Vector3 = Vector3.ZERO
		if have_side:
			side = prev_side - dir * prev_side.dot(dir)
			if side.length_squared() < 1.0e-12:
				side = Vector3.ZERO
		if side.length_squared() < 1.0e-12:
			side = _any_perpendicular(dir)
		side = side.normalized()
		prev_side = side
		have_side = true
		var up: Vector3 = dir.cross(side).normalized()
		var radius: float = 0.0
		if k >= 0 and k < radii.size():
			radius = radii[k]
		var blend: float = float(k) / float(rings - 1)
		var ring_color: Color = low.lerp(high, blend)
		if k > 0:
			travelled += path[k].distance_to(path[k - 1])
		var rp: PackedVector3Array = PackedVector3Array()
		var rn: PackedVector3Array = PackedVector3Array()
		var rc: PackedColorArray = PackedColorArray()
		var ru: PackedVector2Array = PackedVector2Array()
		for s in sides + 1:
			var angle: float = TAU * float(s) / float(sides)
			var radial: Vector3 = (side * cos(angle) + up * sin(angle)).normalized()
			rp.append(path[k] + radial * radius)
			rn.append(radial)
			rc.append(ring_color)
			ru.append(Vector2(uv_around * float(s) / float(sides), travelled))
		ring_points.append(rp)
		ring_normals.append(rn)
		ring_colors.append(rc)
		ring_uvs.append(ru)
	for k in rings - 1:
		for s in sides:
			var s2: int = s + 1
			var a: Array = [ring_points[k][s], ring_normals[k][s], ring_colors[k][s], ring_uvs[k][s], Vector2.ZERO]
			var b: Array = [ring_points[k][s2], ring_normals[k][s2], ring_colors[k][s2], ring_uvs[k][s2], Vector2.ZERO]
			var c: Array = [ring_points[k + 1][s2], ring_normals[k + 1][s2], ring_colors[k + 1][s2], ring_uvs[k + 1][s2], Vector2.ZERO]
			var d: Array = [ring_points[k + 1][s], ring_normals[k + 1][s], ring_colors[k + 1][s], ring_uvs[k + 1][s], Vector2.ZERO]
			face(a, b, c, ring_normals[k][s])
			face(a, c, d, ring_normals[k][s])


func leaf(root: Vector3, tip: Vector3, side: Vector3, width: float, normal: Vector3, dark: Color, light: Color) -> void:
	var middle: Vector3 = root.lerp(tip, 0.4)
	var left: Vector3 = middle - side * width * 0.5
	var right: Vector3 = middle + side * width * 0.5
	var mixed: Color = dark.lerp(light, 0.5)
	var a: Array = [root, normal, dark, Vector2.ZERO, Vector2(1.0, 0.0)]
	var b: Array = [left, normal, mixed, Vector2.ZERO, Vector2(1.0, 0.0)]
	var c: Array = [tip, normal, light, Vector2.ZERO, Vector2(1.0, 0.0)]
	var d: Array = [right, normal, mixed, Vector2.ZERO, Vector2(1.0, 0.0)]
	face(a, b, c, normal)
	face(a, c, d, normal)


func commit() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func ball(levels: int) -> Array:
	var corners: PackedVector3Array = PackedVector3Array()
	var triangles: PackedInt32Array = PackedInt32Array()
	var golden: float = (1.0 + sqrt(5.0)) * 0.5
	var base: Array[Vector3] = [
		Vector3(-1.0, golden, 0.0),
		Vector3(1.0, golden, 0.0),
		Vector3(-1.0, -golden, 0.0),
		Vector3(1.0, -golden, 0.0),
		Vector3(0.0, -1.0, golden),
		Vector3(0.0, 1.0, golden),
		Vector3(0.0, -1.0, -golden),
		Vector3(0.0, 1.0, -golden),
		Vector3(golden, 0.0, -1.0),
		Vector3(golden, 0.0, 1.0),
		Vector3(-golden, 0.0, -1.0),
		Vector3(-golden, 0.0, 1.0),
	]
	for v in base:
		corners.append(v.normalized())
	var faces: Array[int] = [
		0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11,
		1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9,
		4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
	]
	for i in range(0, faces.size(), 3):
		triangles.append(faces[i])
		triangles.append(faces[i + 1])
		triangles.append(faces[i + 2])
	var steps: int = maxi(0, levels)
	for _step in steps:
		var cache: Dictionary = {}
		var next: PackedInt32Array = PackedInt32Array()
		for i in range(0, triangles.size(), 3):
			var a: int = triangles[i]
			var b: int = triangles[i + 1]
			var c: int = triangles[i + 2]
			var ab: int = _shared_midpoint(corners, cache, a, b)
			var bc: int = _shared_midpoint(corners, cache, b, c)
			var ca: int = _shared_midpoint(corners, cache, c, a)
			next.append(a)
			next.append(ab)
			next.append(ca)
			next.append(b)
			next.append(bc)
			next.append(ab)
			next.append(c)
			next.append(ca)
			next.append(bc)
			next.append(ab)
			next.append(bc)
			next.append(ca)
		triangles = next
	var result: Array = [corners, triangles]
	return result


static func _path_direction(path: PackedVector3Array, k: int) -> Vector3:
	var count: int = path.size()
	var dir: Vector3 = Vector3.ZERO
	if k == 0:
		dir = path[1] - path[0]
	elif k == count - 1:
		dir = path[count - 1] - path[count - 2]
	else:
		dir = path[k + 1] - path[k - 1]
	if dir.length_squared() < 1.0e-12:
		dir = Vector3(0.0, 0.0, 1.0)
	return dir.normalized()


static func _any_perpendicular(dir: Vector3) -> Vector3:
	var helper: Vector3 = Vector3(1.0, 0.0, 0.0)
	if absf(dir.dot(helper)) > 0.9:
		helper = Vector3(0.0, 1.0, 0.0)
	var side: Vector3 = dir.cross(helper)
	if side.length_squared() < 1.0e-12:
		side = dir.cross(Vector3(0.0, 0.0, 1.0))
	return side.normalized()


static func _shared_midpoint(corners: PackedVector3Array, cache: Dictionary, a: int, b: int) -> int:
	var key: Vector2i = Vector2i(a, b) if a < b else Vector2i(b, a)
	var cached: Variant = cache.get(key)
	if cached != null:
		return int(cached)
	var middle: Vector3 = ((corners[a] + corners[b]) * 0.5).normalized()
	corners.append(middle)
	var index: int = corners.size() - 1
	cache[key] = index
	return index
