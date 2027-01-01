class_name Grass extends Node3D
## Grass tufts round the player only, in squares that are planted one per frame so running never stutters.

const STEP := 0.85
const SIDE := 12 ## tufts along one square
const WIDE := STEP * SIDE
var game: Game
var reach := 26.0
var dug := {} ## 1 m squares where someone dug or filled: no grass there
var _tiles := {} ## square -> MultiMeshInstance3D
var _tuft := ArrayMesh.new()
var _paint: StandardMaterial3D

func setup(g: Game) -> void:
	game = g
	var s := Shape.new()
	for i in 4:
		var a := TAU * i / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.045
		var base := out * 0.05
		s.tri(base - side, out * 0.2 + Vector3.UP * (0.34 + 0.08 * (i % 2)), base + side, Color("3f7526"), Color("a5c94f"), Color("3f7526"))
	var parts := s.done().surface_get_arrays(0)
	parts[Mesh.ARRAY_NORMAL].fill(Vector3.UP) # lit like the ground, so no blade turns black
	_tuft.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	_paint = Shape.paint().duplicate()
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED

func _square(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / WIDE), floori(z / WIDE))

func mark(at: Vector3, r: float) -> void:
	for x in range(floori(at.x - r), ceili(at.x + r) + 1):
		for z in range(floori(at.z - r), ceili(at.z + r) + 1):
			if not dug.has(Vector2i(x, z)):
				dug[Vector2i(x, z)] = true
				for c: Vector2i in [_square(x, z), _square(x + 1, z + 1)]:
					if _tiles.has(c):
						_plant(c, _tiles[c])

## Plants the nearest missing square and clears the ones left behind.
func tick(p: Vector3) -> void:
	for c: Vector2i in _tiles.keys():
		if _gap(c, p) > reach + WIDE:
			_tiles[c].queue_free()
			_tiles.erase(c)
	var here := _square(p.x, p.z)
	var n := ceili(reach / WIDE)
	var best := Vector2i.ZERO
	var near := reach
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var c := here + Vector2i(x, z)
			if not _tiles.has(c) and _gap(c, p) < near:
				near = _gap(c, p)
				best = c
	if near < reach:
		var t := MultiMeshInstance3D.new()
		t.material_override = _paint
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(t)
		_tiles[best] = t
		_plant(best, t)

## Distance from p to the closest edge of a square.
func _gap(c: Vector2i, p: Vector3) -> float:
	var dx := maxf(maxf(c.x * WIDE - p.x, p.x - (c.x + 1) * WIDE), 0.0)
	var dz := maxf(maxf(c.y * WIDE - p.z, p.z - (c.y + 1) * WIDE), 0.0)
	return sqrt(dx * dx + dz * dz)

func _plant(c: Vector2i, t: MultiMeshInstance3D) -> void:
	var list: Array[Transform3D] = []
	for ix in range(c.x * SIDE, (c.x + 1) * SIDE):
		for iz in range(c.y * SIDE, (c.y + 1) * SIDE):
			var h := hash(Vector2i(ix, iz))
			if h % 100 < 35:
				continue
			var x := (ix + (h % 97) / 97.0) * STEP
			var z := (iz + (h % 89) / 89.0) * STEP
			if dug.has(Vector2i(floori(x), floori(z))):
				continue
			var y := game.island.height(x, z)
			if y < 4.0 or y > 44.0 or game.island.steep(x, z) > 0.6:
				continue
			var k := 0.7 + (h % 53) / 53.0 * 0.9
			list.append(Transform3D(Basis(Vector3.UP, h % 628 / 100.0).scaled(Vector3(k, k, k)), Vector3(x, y - 0.03, z)))
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = _tuft
	m.instance_count = list.size()
	for i in list.size():
		m.set_instance_transform(i, list[i])
	t.multimesh = m
