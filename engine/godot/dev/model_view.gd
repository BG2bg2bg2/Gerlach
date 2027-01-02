extends SceneTree
## Takes pictures of a character model file, without the rest of the game.
## usage: godot --path engine/godot -s dev/model_view.gd -- FILE.glb OUTPUT.png [view,view...]
## Instead of a file: man:POSE, woman:POSE, raptor:POSE, tenontosaurus:POSE or borealopelta:POSE, sauroposeidon:POSE, ouranosaurus:POSE, several with a comma, "+saddle" behind a pose puts a saddle on, one picture of each pose from each view.
## A view is NAME or x:y:z:tx:ty:tz:fov, camera place and where it looks. Pictures go side by side on one sheet.

const VIEWS: Dictionary = {
	"front": "0:1.0:-4.2:0:0.93:0:28", "back": "0:1.0:4.2:0:0.93:0:28", "side": "4.2:1.0:0:0:0.93:0:28", "three": "-2.6:1.35:-3.1:0:0.93:0:28",
	"face": "0:1.70:-1.0:0:1.68:0:26", "face3": "-0.62:1.73:-0.85:0:1.68:0:26", "faceside": "1.05:1.70:0:0:1.68:0:26", "chest": "-0.35:1.35:-1.5:0:1.25:0:30",
	"feet": "-0.7:0.45:-1.3:0:0.18:0:30", "hand": "1.0:1.0:-0.75:0.42:0.9:0:22",
	"giant": "-30:7:-0.5:0:6.3:-0.5:48", "giant3": "-17:5:-24:0:6.6:-0.5:48", "giantfront": "0:6:-34:0:6.5:0:34", "gianthead": "-3.4:13.4:-13.2:0:12.9:-10.9:34", "giantback": "18:8:22:0:5.5:0.5:48", "giantlegs": "-11:1.7:-5:0:2.9:0:54", "giantlow": "-10:3:-15:0:2.5:-5:54",
	"big": "-15:4:-0.5:0:1.9:-0.2:42", "big3": "-8.5:3.6:-10.5:0:1.9:-0.5:44", "bigfront": "0:2.6:-13:0:1.9:0:36", "bighead": "-3.6:3.9:-7.2:0:3.1:-4.2:36", "bigtop": "0:16:0.01:0:0:0:44", "bigback": "9:4.5:10:0:1.8:0.5:44",
	"raptor": "-4.6:1.5:-0.6:0:1.0:0.2:36", "raptor3": "-2.9:1.7:-3.6:0:1.05:0:36", "raptorfront": "0:1.5:-4.4:0:1.15:0:30", "raptorhead": "-1.5:1.75:-1.7:0:1.66:-0.95:28", "raptorback": "2.8:2.3:3.4:0:0.95:0.2:36", "raptorfeet": "-1.5:0.5:-1.3:0:0.2:0:30",
}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args[0].ends_with(".glb"):
		await process_frame
		await _poses(args)
		return
	var doc: GLTFDocument = GLTFDocument.new()
	var state: GLTFState = GLTFState.new()
	if doc.append_from_file(args[0], state) != OK:
		quit(1)
		return
	var model: Node = doc.generate_scene(state)
	root.add_child(model)
	var found: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if found[0].skin == null:
		# A raw model from a picture: stand it on the floor, 1.8 m tall or as long as a raptor, facing -Z
		var size: AABB = found[0].mesh.get_aabb()
		var big: float = float(args[3]) if args.size() > 3 else 1.8 / size.size.y
		model.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * big), Vector3(0, -size.position.y * big, 0))
		print("raw size ", size, " triangles ", found[0].mesh.surface_get_array_index_len(0) / 3)
	_stage()
	await _shoot(args[1], (args[2] if args.size() > 2 else "front,side,back").split(","), [])
	quit()



const POSES: Dictionary = {   # speed, flags, item, seconds
	"stand": [0.0, 0, "", 1.0], "walk": [3.0, 0, "", 1.15], "run": [8.0, 0, "", 1.28], "crouch": [0.0, 1, "", 1.0], "sneak": [2.0, 1, "", 1.2], "jump": [3.0, 2, "", 0.6],
	"swim": [2.5, 4, "", 1.3], "lie": [0.0, 8, "", 1.2], "crawl": [1.2, 8, "", 1.2], "dead": [0.0, 16, "", 1.2],
	"spear": [0.0, 0, "spear", 1.0], "aim": [0.0, 32, "spear", 1.0], "hatchet": [0.0, 0, "hatchet", 1.0], "chop": [0.0, 64, "hatchet", 0.72], "scanner": [0.0, 0, "scanner", 1.0], "spearrun": [8.0, 0, "spear", 1.28],
}


func _flags(short: int) -> int:
	var real: Array = [Player.FLAG_CROUCH, Player.FLAG_AIR, Player.FLAG_SWIM, Player.FLAG_LIE, Player.FLAG_DEAD, Player.FLAG_AIM, Player.FLAG_WORK]
	var out: int = 0
	for i: int in real.size():
		if short & (1 << i):
			out |= real[i]
	return out


func _poses(args: PackedStringArray) -> void:
	_stage()
	var items: Dictionary = WorldPack.read("items")
	var rigs: Array[Node3D] = []
	for want: String in args[0].split(","):
		var who: String = want.get_slice(":", 0)
		var saddled: bool = want.ends_with("+saddle")
		var pose: String = want.get_slice(":", 1).trim_suffix("+saddle")
		var rig: BoneRig
		if who == "suchomimus":
			rig = SuchomimusRig.new()
			rig.setup(0)
			root.add_child(rig)
			var moves: Dictionary = {"stand": [0.0, Creatures.IDLE, 1.5], "walk": [2.4, Creatures.ROAM, 2.2], "run": [7.6, Creatures.CHASE, 1.9], "roar": [0.0, Creatures.ALERT, 1.0], "bite": [0.0, Creatures.WINDUP, 0.9], "claw": [0.0, Creatures.CLAW, 0.8],
				"tail": [0.0, Creatures.TAIL, 0.85], "stomp": [0.0, Creatures.STOMP, 1.25], "brace": [0.0, Creatures.BRACE, 1.3], "charge": [15.0, Creatures.CHARGE, 1.0], "tired": [0.0, Creatures.WORN_OUT, 1.5], "dead": [0.0, Creatures.DEAD, 2.5]}
			var strike: bool = pose.ends_with("2")      # bite2 is the moment it strikes
			var move: Array = moves[pose.trim_suffix("2")]
			for i: int in int(move[2] / 0.02):
				rig.animate(0.02, move[0], move[1])
			for i: int in (9 if strike else 0):
				rig.animate(0.02, 0.0, Creatures.REST)
			print("%s foot %.3f" % [want, rig.foot_height()])
		elif who == "raptor":
			rig = RaptorRig.new()
			rig.setup(0)
			root.add_child(rig)
			var how: Array = {"stand": [0.0, Creatures.IDLE, 1.5], "walk": [1.8, Creatures.IDLE, 1.2], "run": [7.8, Creatures.CHASE, 1.13], "alert": [0.0, Creatures.ALERT, 1.0], "bite": [0.0, Creatures.WINDUP, 0.4], "dead": [0.0, Creatures.DEAD, 1.5]}[pose]
			for i: int in int(how[2] / 0.02):
				rig.animate(0.02, how[0], how[1])
			print("%s foot %.3f" % [want, rig.foot_height()])
		elif who == "tenontosaurus":
			rig = TenontosaurusRig.new()
			rig.setup(0)
			root.add_child(rig)
			var act: Dictionary = TenontosaurusRig.Act
			var way: Array = {"stand": [0.0, act.NONE, 1.5], "walk": [1.2, act.NONE, 4.1], "run": [6.5, act.NONE, 4.05], "graze": [0.0, act.GRAZE, 4.0], "alert": [0.0, act.ALERT, 2.0], "swipe": [0.0, act.SWIPE, 0.58], "dead": [0.0, act.DEAD, 2.5]}[pose]
			for i: int in int(way[2] / 0.02):
				rig.move(0.02, way[0], way[1])
		elif who == "borealopelta":
			rig = BorealopeltaRig.new()
			rig.setup(0)
			root.add_child(rig)
			var deed: Dictionary = BorealopeltaRig.Act
			var way: Array = {"stand": [0.0, deed.NONE, 1.5], "walk": [1.1, deed.NONE, 4.2], "run": [4.6, deed.NONE, 4.1], "graze": [0.0, deed.GRAZE, 4.0], "alert": [0.0, deed.ALERT, 2.0], "swipe": [0.0, deed.SWIPE, 0.62], "brace": [0.0, deed.BRACE, 1.0], "dead": [0.0, deed.DEAD, 2.5]}[pose]
			for i: int in int(way[2] / 0.02):
				rig.move(0.02, way[0], way[1])
		elif who == "sauroposeidon":
			rig = SauroposeidonRig.new()
			rig.setup(1)
			root.add_child(rig)
			var act: Dictionary = SauroposeidonRig.Act
			var way: Array = {"stand": [0.0, act.NONE, 1.5], "walk": [1.3, act.NONE, 6.2], "run": [4.5, act.NONE, 6.1], "high": [0.0, act.HIGH, 9.0], "low": [0.0, act.LOW, 16.0], "alert": [0.0, act.ALERT, 5.0], "swipe": [0.0, act.SWIPE, 0.95], "dead": [0.0, act.DEAD, 5.0]}[pose]
			for i: int in int(way[2] / 0.02):
				rig.move(0.02, way[0], way[1])
		elif who == "ouranosaurus":
			rig = OuranosaurusRig.new()
			rig.setup(0)
			root.add_child(rig)
			var act: Dictionary = OuranosaurusRig.Act
			var way: Array = {"stand": [0.0, act.NONE, 1.5], "warm": [0.0, act.NONE, 3.0], "cool": [0.0, act.NONE, 3.0], "walk": [1.7, act.NONE, 4.1], "run": [6.9, act.NONE, 4.05], "graze": [0.0, act.GRAZE, 4.0], "alert": [0.0, act.ALERT, 2.0], "swipe": [0.0, act.SWIPE, 0.58], "dead": [0.0, act.DEAD, 2.5]}[pose]
			rig.warming = {"warm": 1.0, "cool": -1.0}.get(pose, 0.0)
			for i: int in int(way[2] / 0.02):
				rig.move(0.02, way[0], way[1])
		else:
			rig = BodyRig.new()
			rig.setup(1, who == "woman")
			var holder: Node3D = Node3D.new()
			root.add_child(holder)
			holder.position.y = 0.9
			holder.add_child(rig)
			var p: Array = POSES[pose]
			rig.hold(p[2], items)
			for i: int in int(p[3] / 0.02):
				rig.animate(0.02, p[0], _flags(p[1]), 0.0)
			print("%s feet %.3f" % [want, rig.foot_depth()])
		if saddled:
			Saddle.put_on(rig, WorldPack.read("creatures")[who].saddle)
		rigs.append(rig)
	if args[0].contains("sauroposeidon"):
		var sun: DirectionalLight3D = root.find_children("*", "DirectionalLight3D", true, false)[0]
		sun.directional_shadow_max_distance = 90.0
		for m: MeshInstance3D in root.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D):
			(m.mesh as PlaneMesh).size = Vector2(200, 200)
	await _shoot(args[1], args[2].split(","), rigs)
	quit()


func _stage() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 155, 0)
	sun.light_energy = 1.7
	sun.light_color = Color(1.0, 0.90, 0.78)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	root.add_child(sun)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9aa7a8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b9cfd4")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(40, 40)
	floor_mesh.mesh = plane
	var gray: StandardMaterial3D = StandardMaterial3D.new()
	gray.albedo_color = Color("77807c")
	floor_mesh.material_override = gray
	root.add_child(floor_mesh)


func _shoot(path: String, views: PackedStringArray, rigs: Array[Node3D]) -> void:
	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var shots: Array[Image] = []
	for n: int in views.size() * maxi(1, rigs.size()):
		var view: String = views[n % views.size()]
		for i: int in rigs.size():
			rigs[i].visible = i == n / views.size()
		var v: PackedFloat64Array = str(VIEWS.get(view, view)).split_floats(":")
		camera.fov = v[6]
		camera.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3.UP)
		for i: int in 3:
			await process_frame
		shots.append(root.get_texture().get_image())
	var w: int = shots[0].get_width()
	var h: int = shots[0].get_height()
	var sheet: Image = Image.create_empty(w * shots.size(), h, false, shots[0].get_format())
	for i: int in shots.size():
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
	sheet.save_png(path)
	print("saved ", path, " ", sheet.get_size())
