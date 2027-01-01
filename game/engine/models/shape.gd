class_name Shape extends RefCounted
## Builds our own low-poly models out of code: tubes, blobs and boxes with painted corners.

var st := SurfaceTool.new()
var smooth: bool

func _init(smooth_shading := false) -> void:
	smooth = smooth_shading
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_smooth_group(0 if smooth else -1)
	for v: Array in [[a, ca], [b, cb], [c, cc]]:
		st.set_color(v[1])
		st.add_vertex(v[0])

## A tube through points; radii.x is half the width, radii.y half the height. Belly paints the underside.
func tube(points: Array, radii: Array, col: Color, belly := Color(0, 0, 0, 0), sides := 8, stripes := Color(0, 0, 0, 0)) -> Shape:
	var rings := []
	var cols := []
	for i in points.size():
		var dir: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP)
		if side.length() < 0.05:
			side = dir.cross(Vector3.FORWARD)
		side = side.normalized()
		var up := side.cross(dir).normalized()
		var r: Vector2 = radii[i] if radii[i] is Vector2 else Vector2(radii[i], radii[i])
		var ring := []
		var rc := []
		for s in sides:
			var a := TAU * s / sides
			ring.append(points[i] + side * cos(a) * r.x + up * sin(a) * r.y)
			var c := col
			if belly.a > 0.0:
				c = col.lerp(belly, smoothstep(0.1, -0.75, sin(a)))
			if stripes.a > 0.0 and i % 2 == 1 and sin(a) > 0.2:
				c = stripes
			rc.append(c)
		rings.append(ring)
		cols.append(rc)
	for i in rings.size() - 1:
		for s in sides:
			var n := (s + 1) % sides
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][n]
			var c: Vector3 = rings[i + 1][n]
			var d: Vector3 = rings[i + 1][s]
			tri(a, c, d, cols[i][s], cols[i + 1][n], cols[i + 1][s])
			tri(a, b, c, cols[i][s], cols[i][n], cols[i + 1][n])
	var e := rings.size() - 1
	for s in sides:
		var n := (s + 1) % sides
		tri(points[0], rings[0][n], rings[0][s], cols[0][s], cols[0][n], cols[0][s])
		tri(points[e], rings[e][s], rings[e][n], cols[e][s], cols[e][s], cols[e][n])
	return self

## A lumpy ball. bump 0 = smooth, higher = more like a rock.
func blob(at: Vector3, size: Vector3, col: Color, bump := 0.0, s := 1, low := Color(0, 0, 0, 0)) -> Shape:
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	var rows := 5
	var sides := 8
	var pts := []
	for r in rows + 1:
		var ring := []
		var phi := PI * r / rows
		var pole := rng.randf_range(1.0 - bump, 1.0 + bump)
		for i in sides:
			var a := TAU * i / sides
			var k := pole if r == 0 or r == rows else rng.randf_range(1.0 - bump, 1.0 + bump)
			ring.append(at + Vector3(sin(phi) * cos(a), -cos(phi), sin(phi) * sin(a)) * size * k)
		pts.append(ring)
	for r in rows:
		var c0 := low.lerp(col, float(r) / rows) if low.a > 0.0 else col
		var c1 := low.lerp(col, float(r + 1) / rows) if low.a > 0.0 else col
		for i in sides:
			var n := (i + 1) % sides
			if r < rows - 1:
				tri(pts[r][i], pts[r + 1][n], pts[r + 1][i], c0, c1, c1)
			else:
				tri(pts[r][i], pts[r][n], pts[r + 1][i], c0, c0, c1)
			if r > 0 and r < rows - 1:
				tri(pts[r][i], pts[r][n], pts[r + 1][n], c0, c0, c1)
	return self

## A flat leaf, bent along its length, seen from both sides.
func leaf(from: Vector3, dir: Vector3, length: float, width: float, droop: float, col: Color, tip: Color) -> Shape:
	var side := dir.cross(Vector3.UP).normalized()
	var steps := 4
	var last := []
	for i in steps + 1:
		var t := float(i) / steps
		var mid := from + dir * length * t + Vector3.DOWN * droop * t * t
		var wide := width * sin(PI * clampf(t * 0.85 + 0.12, 0.0, 1.0))
		var c := col.lerp(tip, t)
		var now := [mid - side * wide + Vector3.DOWN * wide * 0.35, mid + Vector3.UP * 0.02, mid + side * wide + Vector3.DOWN * wide * 0.35, c]
		if i > 0:
			for k in 2:
				for flip in 2:
					var o := Vector3.DOWN * 0.012 * flip
					var q: Array = [last[k] + o, last[k + 1] + o, now[k + 1] + o, now[k] + o]
					if flip:
						tri(q[0], q[1], q[2], last[3], last[3], c)
						tri(q[0], q[2], q[3], last[3], c, c)
					else:
						tri(q[0], q[2], q[1], last[3], c, last[3])
						tri(q[0], q[3], q[2], last[3], c, c)
		last = now
	return self

func done() -> ArrayMesh:
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, paint())
	return m

static var _paint: StandardMaterial3D
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.9
	return _paint
