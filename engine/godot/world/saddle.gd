class_name Saddle
extends RefCounted
## A leather saddle on the back of a tame. It hangs on the joint of the body, so it moves along.
## It is made to measure once for each kind of animal and then shared: one mesh, one material.
## "saddle" in creatures.json, in metres on the standing model:
## rings: the outline of the trunk, one line for each step along the body. A line has the distance from the middle of the body
##   to the outside (feathers too) every 15 degrees, from the top of the back down to the belly. Measured in all poses together.
## from and step: where the rings are, front to back. middle: how high the middle of the body is.
## pad: front and back end of the blanket. drape: how many degrees it hangs down. seat: middle of the seat. size: 1 is a big adult seat.
## girths: where the belly straps are. tuck: how far straps press into the feathers. stirrup and leg: where it hangs, and how far below the seat.
## wide: how far from the middle stirrups hang at least, to stay clear of running legs.

const LEATHER: Color = Color("7d4a28")
const SEAT: Color = Color("96602f")
const DARK: Color = Color("42291a")
const TRIM: Color = Color("3fb6c9")
const CLOTH: Color = Color("1d5560")
const METAL: Color = Color("b9a67c")
const THREAD: Color = Color("dcc79a")
const NAME: String = "Saddle"

static var _made: Dictionary = {}       # numbers of the animal -> mesh
static var _skin: StandardMaterial3D

var _fit: Dictionary
var _out: SurfaceTool = SurfaceTool.new()
var _mid: float


static func put_on(rig: BoneRig, fit: Dictionary) -> void:
	if fit.is_empty() or rig.skeleton.has_node(NAME):
		return
	var holder: BoneAttachment3D = BoneAttachment3D.new()
	holder.name = NAME
	holder.bone_name = "body"
	rig.skeleton.add_child(holder)
	var key: int = fit.hash()
	if not _made.has(key):
		_made[key] = Saddle.new()._make(fit)
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = _made[key]
	m.position = -rig.rest("body")
	m.visibility_range_end = 220.0
	holder.add_child(m)


## A saddle by itself, half as big, for the hand, the ground and the icon. It stands on y = 0.
static func loose() -> MeshInstance3D:
	if not _made.has(0):
		var line: Array = []
		line.resize(13)
		line.fill(0.20)
		_made[0] = Saddle.new()._make({"rings": [line, line], "from": -0.4, "step": 0.8, "middle": 0.0, "pad": [-0.30, 0.30], "drape": 100, "seat": 0.0, "size": 1.0, "girths": [], "stirrup": -0.07, "leg": 0.50, "lining": true})
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = _made[0]
	m.scale = Vector3.ONE * 0.5
	m.position.y = -m.mesh.get_aabb().position.y * 0.5
	m.visibility_range_end = 220.0
	return m


static func clear() -> void:
	_made.clear()
	_skin = null


## One material for every saddle. The colors are in the points, the picture is only the grain of the leather.
static func skin() -> StandardMaterial3D:
	if _skin == null:
		var noise: FastNoiseLite = FastNoiseLite.new()
		noise.frequency = 0.09
		var grain: Image = noise.get_seamless_image(64, 64)
		for y: int in 64:
			for x: int in 64:
				grain.set_pixel(x, y, Color.WHITE * lerpf(0.72, 1.0, grain.get_pixel(x, y).r))
		grain.generate_mipmaps()
		_skin = StandardMaterial3D.new()
		_skin.albedo_texture = ImageTexture.create_from_image(grain)
		_skin.vertex_color_use_as_albedo = true
		_skin.vertex_color_is_srgb = true
		_skin.roughness = 0.68
	return _skin


func _make(fit: Dictionary) -> ArrayMesh:
	_fit = fit
	_mid = float(fit.middle)
	_out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s: float = float(fit.size)
	var drape: float = deg_to_rad(float(fit.drape))
	_blanket(drape, 0.016 * s)
	_flaps(drape * 0.84, 0.030 * s, s)
	_seat(0.045 * s, s)
	for z: float in fit.girths:
		_girth(z, drape * 0.90, s)
	for side: float in [-1.0, 1.0]:
		_stirrup(side, 0.042 * s, s)
	_out.set_material(skin())
	return _out.commit()


## The body at an angle from the top of the back, this far above the surface.
func _at(angle: float, z: float, lift: float) -> Vector3:
	var rings: Array = _fit.rings
	var r: float = clampf((z - float(_fit.from)) / float(_fit.step), 0.0, rings.size() - 1.001)
	var far: float = lerpf(_ring(rings[int(r)], angle), _ring(rings[int(r) + 1], angle), r - int(r)) + lift
	return Vector3(sin(angle) * far, _mid + cos(angle) * far, z)


func _ring(line: Array, angle: float) -> float:
	var a: float = absf(angle) / deg_to_rad(15.0)
	var i: int = clampi(int(a), 0, 11)
	return cubic_interpolate(line[i], line[i + 1], line[absi(i - 1)], line[i + 2 if i < 11 else 11], a - i)


## How high the back is this far beside the middle.
func _height(x: float, z: float) -> float:
	var angle: float = 0.0
	for i: int in 6:
		angle = atan2(x, _at(angle, z, 0.0).y - _mid)
	return _at(angle, z, 0.0).y


## The woollen blanket with its bright edge.
func _blanket(drape: float, lift: float) -> void:
	var a: float = float(_fit.pad[0])
	var b: float = float(_fit.pad[1])
	var us: Array[float] = [-1.0, -0.86, -0.45, 0.0, 0.45, 0.86, 1.0]
	var vs: Array[float] = [-1.0, -0.93, -0.75, -0.56, -0.38, -0.2, 0.0, 0.2, 0.38, 0.56, 0.75, 0.93, 1.0]
	var rows: Array[PackedVector3Array] = []
	for v: float in vs:
		var row: PackedVector3Array = []
		for u: float in us:
			row.append(_at(v * drape, (a + b) * 0.5 + u * (b - a) * 0.5 * (1.0 - 0.14 * pow(absf(v), 5.0)), lift))
		rows.append(row)
	if _fit.has("lining"):
		for r: int in rows.size() - 1:
			var n: Vector3 = Vector3(-rows[r][0].x, _mid - rows[r][0].y, 0).normalized()
			_quad(rows[r][0], rows[r][-1], rows[r + 1][-1], rows[r + 1][0], n, n, n, n, CLOTH.darkened(0.3))
	_sheet(rows, lift + 0.03, func(r: int, c: int) -> Color: return TRIM if r == 0 or c == 0 or r == vs.size() - 2 or c == us.size() - 2 else CLOTH)


## The leather on both sides, with a round lower edge and a seam.
func _flaps(drape: float, lift: float, s: float) -> void:
	var z: float = float(_fit.seat)
	var spot: Callable = func(u: float, v: float, up: float) -> Vector3:
		var low: float = absf(v)
		var wide: float = 0.205 * s * (1.0 - 0.52 * pow(maxf(0.0, low - 0.45) / 0.55, 2.6))
		return _at(v * drape, z - 0.03 * s * low + u * wide, up)
	var rows: Array[PackedVector3Array] = []
	for i: int in 13:
		var row: PackedVector3Array = []
		for k: int in 6:
			row.append(spot.call(k / 2.5 - 1.0, i / 6.0 - 1.0, lift))
		rows.append(row)
	_sheet(rows, 0.02 * s, func(r: int, _c: int) -> Color: return LEATHER.darkened(0.10 if r % 11 == 0 else 0.0))
	var up: float = lift + 0.004
	for side: float in [-1.0, 1.0]:
		for i: int in 7:
			var v: float = 0.46 + i * 0.068
			for edge: float in [-0.88, 0.88]:
				_stitch(spot.call(edge, side * v, up), spot.call(edge, side * (v + 0.036), up), Vector3(0, 0, 0.007 * s))
		for i: int in 6:
			_stitch(spot.call(-0.80 + i * 0.28, side * 0.925, up), spot.call(-0.64 + i * 0.28, side * 0.925, up), Vector3(0, 0.007 * s, 0))


## The seat: low in the middle, a rim at the front and a higher one behind.
func _seat(lift: float, s: float) -> void:
	var z: float = float(_fit.seat)
	var long: float = 0.215 * s
	var front: float = _height(0.0, z - long)
	var back: float = _height(0.0, z + long)
	var over: float = maxf(0.0, _height(0.0, z) - (front + back) * 0.5)
	var ts: Array[float] = [-1.0, -0.82, -0.55, -0.15, 0.25, 0.55, 0.80, 1.0]
	var spot: Callable = func(t: float, u: float) -> Vector3:
		var wide: float = s * (0.085 + 0.055 * smoothstep(-0.9, -0.1, t) + 0.035 * smoothstep(0.2, 1.0, t))
		var rise: float = s * (0.065 * smoothstep(-0.45, -0.95, t) + 0.115 * smoothstep(0.25, 1.0, t))
		var round_off: float = s * lerpf(0.045, 0.055, maxf(0.0, t)) * u * u
		return Vector3(u * wide, lerpf(front, back, t * 0.5 + 0.5) + over + lift + rise - round_off, z + t * long + 0.03 * s * (1.0 - u * u) * smoothstep(0.5, 1.0, t))
	var rows: Array[PackedVector3Array] = []
	for i: int in 9:
		var row: PackedVector3Array = []
		for t: float in ts:
			row.append(spot.call(t, i / 4.0 - 1.0))
		rows.append(row)
	_sheet(rows, -1.0, func(_r: int, c: int) -> Color: return SEAT if c > 0 and c < ts.size() - 2 else LEATHER)
	# A bright roll along the rim behind, a dark one in front with a horn to hold on to
	for t: float in [-1.0, 1.0]:
		var path: PackedVector3Array = []
		for i: int in 7:
			path.append(spot.call(t, i / 3.0 - 1.0))
		_tube(path, [0.007 * s, 0.013 * s, 0.016 * s, 0.017 * s, 0.016 * s, 0.013 * s, 0.007 * s], 5, TRIM if t > 0.0 else DARK)
	var foot: Vector3 = spot.call(-0.9, 0.0)
	_tube([foot, foot + Vector3(0, 0.05, -0.008) * s, foot + Vector3(0, 0.085, -0.022) * s], [0.026 * s, 0.018 * s, 0.020 * s], 7, DARK)
	var top: Vector3 = foot + Vector3(0, 0.080, -0.022) * s
	_tube([top, top + Vector3(0, 0.006, 0) * s, top + Vector3(0, 0.022, -0.002) * s, top + Vector3(0, 0.030, -0.003) * s], [0.020 * s, 0.036 * s, 0.032 * s, 0.004 * s], 8, TRIM)


## A strap around the belly, with a buckle on each side.
func _girth(z: float, from: float, s: float) -> void:
	var tuck: float = float(_fit.get("tuck", 0.0))
	var path: PackedVector3Array = []
	var lean: PackedVector3Array = []   # from the middle to the back edge, so both edges touch a body that gets thicker
	var half: float = 0.026 * s
	for i: int in 17:
		var angle: float = lerpf(from, TAU - from, i / 16.0)
		# It comes out from under the blanket and then lies close to the body.
		var near: float = smoothstep(0.0, 2.0, minf(i, 16 - i))
		angle = angle if angle <= PI else angle - TAU
		path.append(_at(angle, z, lerpf(0.010, 0.010 - tuck, near)))
		lean.append((_at(angle, z + half, 0.0) - _at(angle, z - half, 0.0)) * 0.5)
	_band(path, Vector3(0, _mid, z), half, 0.010 * s, DARK, Vector3.BACK, lean)
	for side: float in [-1.0, 1.0]:
		var p: Vector3 = _at(side * (from + 0.30), z, 0.012 - tuck)
		var q: Vector3 = _at(side * (from + 0.30 + 0.06 * s / (p - Vector3(0, _mid, z)).length()), z, 0.012 - tuck)
		_band([p, q], Vector3(0, _mid, z), 0.036 * s, 0.010 * s, METAL)


## A strap over the flap that hangs straight down from the widest place, with a stirrup on it.
func _stirrup(side: float, lift: float, s: float) -> void:
	var z: float = float(_fit.stirrup)
	var down: float = _height(0.0, float(_fit.seat)) - float(_fit.leg)
	var high: float = 0.13 * s
	var path: PackedVector3Array = []
	var wide: float = 0.0
	for i: int in 9:
		var p: Vector3 = _at(deg_to_rad(20.0 + i * 11.0), z, lift)
		if p.y < down + high + 0.03:
			break
		wide = maxf(wide, p.x)
		path.append(Vector3(wide * side, p.y, z))
	wide = maxf(wide, float(_fit.get("wide", 0.0)))
	path.append(Vector3(wide * side, down + high, z))
	_band(path, Vector3(0, _mid, z), 0.017 * s, 0.008 * s, DARK)
	# An empty stirrup hangs flat against the animal.
	var hang: Vector3 = path[-1]
	var bow: PackedVector3Array = []
	for p: Vector2 in [Vector2(-0.058, -0.13), Vector2(-0.056, -0.06), Vector2(-0.030, -0.012), Vector2(0.030, -0.012), Vector2(0.056, -0.06), Vector2(0.058, -0.13)]:
		bow.append(hang + Vector3(0, p.y, p.x) * s)
	_tube(bow, [0.008 * s, 0.007 * s, 0.007 * s, 0.007 * s, 0.007 * s, 0.008 * s], 4, METAL)
	_band([bow[0], bow[5]], hang, 0.028 * s, 0.014 * s, TRIM, Vector3.RIGHT)


# ---- Shapes ----

func _tri(p: Array[Vector3], n: Array[Vector3], color: Color) -> void:
	if (p[1] - p[0]).cross(p[2] - p[0]).length_squared() < 1e-14:
		return
	var turned: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n[0] + n[1] + n[2]) > 0.0
	for i: int in ([0, 2, 1] if turned else [0, 1, 2]):
		_out.set_color(color)
		_out.set_normal(n[i])
		_out.set_uv(Vector2(p[i].z, p[i].y + absf(p[i].x)) * 4.0)
		_out.add_vertex(p[i])


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, color: Color) -> void:
	_tri([a, b, c], [na, nb, nc], color)
	_tri([a, c, d], [na, nc, nd], color)


## A bent sheet with closed edges. "deep" is how far the edges go inwards; below zero they go down onto the back.
func _sheet(rows: Array[PackedVector3Array], deep: float, paint: Callable) -> void:
	var high: int = rows.size()
	var wide: int = rows[0].size()
	var normals: Array[PackedVector3Array] = []
	var low: Array[PackedVector3Array] = []
	for r: int in high:
		var line: PackedVector3Array = []
		var under: PackedVector3Array = []
		for c: int in wide:
			var p: Vector3 = rows[r][c]
			var n: Vector3 = (rows[mini(r + 1, high - 1)][c] - rows[maxi(r - 1, 0)][c]).cross(rows[r][mini(c + 1, wide - 1)] - rows[r][maxi(c - 1, 0)]).normalized()
			var away: Vector3 = Vector3(p.x, p.y - _mid, 0).normalized()
			line.append(n if n.dot(away) > 0.0 else -n)
			under.append(p - away * deep if deep > 0.0 else Vector3(p.x, minf(p.y, _height(p.x, p.z)), p.z))
		normals.append(line)
		low.append(under)
	for r: int in high - 1:
		for c: int in wide - 1:
			_quad(rows[r][c], rows[r][c + 1], rows[r + 1][c + 1], rows[r + 1][c], normals[r][c], normals[r][c + 1], normals[r + 1][c + 1], normals[r + 1][c], paint.call(r, c))
	var center: Vector3 = rows[high / 2][wide / 2]
	for c: int in wide - 1:
		for r: int in [0, high - 1]:
			_wall(rows[r][c], rows[r][c + 1], low[r][c + 1], low[r][c], center, paint.call(mini(r, high - 2), c))
	for r: int in high - 1:
		for c: int in [0, wide - 1]:
			_wall(rows[r][c], rows[r + 1][c], low[r + 1][c], low[r][c], rows[r][wide / 2], paint.call(r, mini(c, wide - 2)))


func _wall(a: Vector3, b: Vector3, c: Vector3, d: Vector3, center: Vector3, color: Color) -> void:
	var n: Vector3 = (c - a).cross(b - d).normalized()
	if n.dot((a + b) * 0.5 - center) < 0.0:
		n = -n
	_quad(a, b, c, d, n, n, n, n, color.darkened(0.15))


## A flat strap along a path, seen from outside. "across" is the direction of its width.
func _band(path: PackedVector3Array, inside: Vector3, half: float, thick: float, color: Color, across: Vector3 = Vector3.BACK, lean: PackedVector3Array = []) -> void:
	var tops: PackedVector3Array = []
	var outs: PackedVector3Array = []
	for i: int in path.size():
		var n: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).cross(across).normalized()
		outs.append(n if n.dot(path[i] - inside) > 0.0 else -n)
		tops.append(path[i] + outs[i] * thick)
	for i: int in path.size() - 1:
		var w: Vector3 = across * half if lean.is_empty() else lean[i]
		var w2: Vector3 = across * half if lean.is_empty() else lean[i + 1]
		_quad(tops[i] - w, tops[i] + w, tops[i + 1] + w2, tops[i + 1] - w2, outs[i], outs[i], outs[i + 1], outs[i + 1], color)
		for e: float in [-1.0, 1.0]:
			var n: Vector3 = across * e
			_quad(tops[i] + w * e, tops[i + 1] + w2 * e, path[i + 1] + w2 * e - outs[i + 1] * thick, path[i] + w * e - outs[i] * thick, n, n, n, n, color)


## A round bar along a path, with its own thickness at every point.
func _tube(path: PackedVector3Array, thick: Array, sides: int, color: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for i: int in path.size():
		var along: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var a: Vector3 = along.cross(Vector3.BACK if absf(along.z) < 0.7 else Vector3.RIGHT).normalized()
		var b: Vector3 = along.cross(a)
		var ring: PackedVector3Array = []
		for k: int in sides:
			ring.append(a * cos(TAU * k / sides) + b * sin(TAU * k / sides))
		rings.append(ring)
	for i: int in path.size() - 1:
		for k: int in sides:
			var j: int = (k + 1) % sides
			_quad(path[i] + rings[i][k] * thick[i], path[i] + rings[i][j] * thick[i], path[i + 1] + rings[i + 1][j] * thick[i + 1], path[i + 1] + rings[i + 1][k] * thick[i + 1],
				rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k], color)


func _stitch(a: Vector3, b: Vector3, wide: Vector3) -> void:
	var n: Vector3 = (b - a).cross(wide).normalized()
	if n.dot(Vector3(a.x, a.y - _mid, 0)) < 0.0:
		n = -n
	_quad(a, b, b + wide, a + wide, n, n, n, n, THREAD)
