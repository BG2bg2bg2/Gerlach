class_name BuildingViews
extends Node3D
## Draws every base as one mesh per base, and gives each part a solid body that players stand on and walls stop.
## Parts are plain boxes from BuildRules.boxes, with pictures painted in code, so any world can use them.

const LAYER: int = 4               # physics layer of building parts; the player collides with it

var building: Building
var shown: Dictionary = {}         # base number -> Node3D
static var _materials: Dictionary = {}


func setup(p_building: Building) -> void:
	building = p_building
	building.changed.connect(_redraw)
	for b: int in building.bases:
		_redraw(b)


func _redraw(base: int) -> void:
	if shown.has(base):
		shown[base].queue_free()
		shown.erase(base)
	if not building.bases.has(base):
		return
	var b: Dictionary = building.bases[base]
	var holder: Node3D = Node3D.new()
	holder.name = "Base%d" % base
	add_child(holder)
	holder.global_transform = b.at
	var tools: Dictionary = {}   # look -> SurfaceTool
	for n: int in b.pieces:
		var p: Dictionary = b.pieces[n]
		var part: Dictionary = building.parts.get(p.kind, {})
		if part.is_empty():
			continue
		var place: Transform3D = BuildRules.place_of(p)
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = LAYER
		body.collision_mask = 0
		body.set_meta("piece", [base, n])
		body.transform = place
		for box: Array in BuildRules.boxes(part.shape, bool(p.get("g", false))):
			var look: String = str(part.look) + ("_skirt" if box[2] == "skirt" else "")
			if not tools.has(look):
				tools[look] = SurfaceTool.new()
				tools[look].begin(Mesh.PRIMITIVE_TRIANGLES)
			add_box(tools[look], place, box[0], box[1])
			var shape: CollisionShape3D = CollisionShape3D.new()
			var cube: BoxShape3D = BoxShape3D.new()
			cube.size = box[1]
			shape.shape = cube
			shape.position = box[0]
			body.add_child(shape)
		holder.add_child(body)
	var mesh: ArrayMesh = ArrayMesh.new()
	for look: String in tools:
		var st: SurfaceTool = tools[look]
		st.generate_tangents()
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material(look))
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	holder.add_child(view)
	shown[base] = holder


## A box made of six faces. The picture is measured in metres, so it lines up from part to part.
static func add_box(st: SurfaceTool, place: Transform3D, middle: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var faces: Array = [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP],
	]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c: Vector3 = middle + n * (h * n.abs()).length()
		var du: Vector3 = u * (h * u.abs()).length()
		var dv: Vector3 = v * (h * v.abs()).length()
		var corners: Array[Vector3] = [c - du - dv, c + du - dv, c + du + dv, c - du + dv]
		var world_n: Vector3 = (place.basis * n).normalized()
		# Godot draws the side of a triangle whose corners go clockwise.
		var order: Array = [0, 2, 1, 0, 3, 2] if u.cross(v).dot(n) > 0.0 else [0, 1, 2, 0, 2, 3]
		for i: int in order:
			var at: Vector3 = place * corners[i]
			st.set_normal(world_n)
			st.set_uv(Vector2(at.dot(place.basis * u), -at.dot(place.basis * v)) / 1.5)
			st.add_vertex(at)


## Materials for wood, stone and thatch, and a darker one for the part of a floor that reaches into the ground.
static func material(look: String) -> StandardMaterial3D:
	if _materials.has(look):
		return _materials[look]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	var skirt: bool = look.ends_with("_skirt")
	var kind: String = look.trim_suffix("_skirt")
	m.albedo_texture = ImageTexture.create_from_image(_paint(kind))
	m.roughness = 0.85 if kind != "stone" else 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if skirt:
		m.albedo_color = Color(0.62, 0.6, 0.58)
	_materials[look] = m
	return m


static func clear() -> void:
	_materials.clear()


## Pictures made from numbers, so they can be sold with the game and look the same everywhere.
static func _paint(kind: String) -> Image:
	var size: int = 128
	var img: Image = Image.create(size, size, true, Image.FORMAT_RGB8)
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.08
	for y: int in size:
		for x: int in size:
			var grain: float = noise.get_noise_2d(x * 0.25, y * 3.0)
			var c: Color
			match kind:
				"wood":
					# Planks a quarter of a metre wide, with dark gaps, grain and a few knots.
					var plank: int = y / 16
					var tone: float = 0.9 + 0.12 * sin(plank * 2.7)
					c = Color("b07a45").darkened(0.1 - grain * 0.25) * tone
					if y % 16 < 1 or (x + plank * 37) % 96 < 1:
						c = Color("4a2e18")
				"stone":
					# Blocks of half a metre by a quarter, with light mortar between them.
					var row: int = y / 21
					var off: int = 0 if row % 2 == 0 else 21
					var tone: float = 0.88 + 0.14 * sin(row * 3.1 + ((x + off) / 42) * 1.7)
					c = Color("a39d94").darkened(0.08 - noise.get_noise_2d(x * 2.0, y * 2.0) * 0.3) * tone
					if y % 21 < 2 or (x + off) % 42 < 2:
						c = Color("d8d1c4")
				"thatch":
					# Bundles of dry stalks in rows.
					var stalk: float = noise.get_noise_2d(x * 4.0, y * 0.3)
					c = Color("c9a94f").darkened(0.15 - stalk * 0.45)
					if y % 24 < 2:
						c = c.darkened(0.35)
				_:
					c = Color(0.7, 0.7, 0.7)
			img.set_pixel(x, y, c.clamp())
	img.generate_mipmaps()
	return img
