class_name CreatureFilm
extends RefCounted
## Films Tenontosaurus in the landscape, picture by picture, without a graphics card. Used by tools/film.sh.
## Every picture is 1/24 s, however long it takes to draw.

const FPS: float = 24.0

var m: Node
var w: PlanetWorld
var rig: TenontosaurusRig
var camera: Camera3D
var folder: String
var frame: int = 0
var tall: bool = false                 # for phones: the camera looks along the animal instead of from the side
var events: PackedStringArray = []      # what should be heard, and in which picture
var _stood: Array[bool] = [true, true, true, true]


static func _wait(tree: SceneTree, seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await tree.process_frame


func run(main: Node, at: Vector3, away: Vector3, to: String) -> void:
	m = main
	w = m.session.world
	folder = to
	tall = m.args.has("tall")
	var tree: SceneTree = m.get_tree()
	RenderingServer.render_loop_enabled = false
	await _wait(tree, 25.0)
	var up: Vector3 = w.up_at(at)
	var side: Vector3 = away.cross(up).normalized()
	camera = Camera3D.new()
	camera.fov = 42.0
	m.add_child(camera)
	camera.make_current()
	if m.args.has("herd"):
		await _herd(tree, at, away)
		return
	rig = TenontosaurusRig.new()
	rig.world = w
	rig.setup(0)
	m.add_child(rig)
	var man: Node3D = Node3D.new()
	m.add_child(man)
	var body: BodyRig = BodyRig.new()
	body.setup(1, false)
	body.hold("spear", m.session.life.items)
	man.add_child(body)
	body.world = w
	man.global_transform = Transform3D(Basis.looking_at((-side).rotated(up, -0.5), up), _ground(at + side * 1.6 + away * 2.6) + up * 0.9)
	for i: int in 60:
		body.animate(0.02, 0.0, 0, 0.0)
	var A: Dictionary = TenontosaurusRig.Act
	# 1. Grazing beside a man, then it hears something
	var place: Vector3 = _ground(at)
	var look: Vector3 = (-side).rotated(up, 0.35)
	_settle(place, look, A.GRAZE, 160)
	for i: int in int(5.0 * FPS):
		_stand(place, look, A.GRAZE if i < 3.1 * FPS else A.ALERT)
		if i == int(3.1 * FPS):
			events.append("%d call" % frame)
		if tall:
			await _shot(tree, place + look * (6.4 - i * 0.006) - away * 2.9 + up * 1.6, place + look * 0.5 + up * 1.15, 50.0)
		else:
			await _shot(tree, place - away * (6.6 - i * 0.006) - side * 1.0 + up * 1.7, place - side * 0.5 + up * 1.0, 46.0)
	# 2. Its head from close by, chewing
	_settle(place, look, A.NONE, 120)
	for i: int in int(3.5 * FPS):
		_stand(place, look, A.NONE)
		var head: Vector3 = rig.global_transform * (rig.model.transform * rig.spot("head", Vector3(0, 0.05, -0.18)))
		await _shot(tree, place + look * (4.2 if tall else 3.15) - away * 2.0 + up * 1.55, head, 38.0 if tall else 30.0)
	man.hide()
	# 3. Walking and 4. running past, the camera goes along
	for how: Array in [[1.2, 5.5, 3.6], [6.5, 3.6, 12.0]]:
		var speed: float = how[0]
		var spot: Vector3 = at + side * how[2]
		for i: int in 100:
			rig.move(1.0 / FPS, speed, A.NONE)
		var soft: Vector3 = _ground(spot)
		for i: int in int(how[1] * FPS):
			spot -= side * speed / FPS
			var ground: Vector3 = _ground(spot)
			soft = ground if i == 0 else Vector3(spot + up * lerpf((soft - spot).dot(up), (ground - spot).dot(up), 0.35))
			rig.global_transform = Transform3D(Basis.looking_at(-side, up), soft)
			rig.move(1.0 / FPS, speed, A.NONE)
			_steps(speed)
			if tall:
				await _shot(tree, soft - side * lerpf(7.6, 5.6, i / (how[1] * FPS)) - away * 3.6 + up * 1.6, soft - side * 0.8 + up * 1.05, 50.0)
			else:
				await _shot(tree, soft - away * 7.0 - side * lerpf(2.6, -0.6, i / (how[1] * FPS)) + up * 1.9, soft - side * 0.1 + up * 0.95, 48.0)
	# 5. The tail as a weapon
	look = side.rotated(up, -0.6)
	_settle(place, look, A.NONE, 120)
	for i: int in int(2.6 * FPS):
		_stand(place, look, A.SWIPE if i > 0.4 * FPS else A.NONE)
		if i == int(0.4 * FPS) + 8:
			events.append("%d whoosh" % frame)
		await _shot(tree, place - look * (7.4 if tall else 6.4) - away * 2.6 + up * 3.4, place - look * 1.0 + up * 0.8, 58.0 if tall else 50.0)
	var f: FileAccess = FileAccess.open(folder + "/events.txt", FileAccess.WRITE)
	f.store_string("\n".join(events))
	f.close()
	print("FILM %d pictures" % frame)


## Notes when a foot comes down.
func _steps(speed: float) -> void:
	for i: int in 4:
		var now: bool = rig.stands(i)
		if now and not _stood[i]:
			events.append("%d %s" % [frame, "stomp" if speed > 3.0 else "step"])
		_stood[i] = now


## Not staged: a real herd, and after a while a real hunter. Nobody knows how it ends.
func _herd(tree: SceneTree, at: Vector3, away: Vector3) -> void:
	var c: Creatures = m.session.creatures
	var up: Vector3 = w.up_at(at)
	c._rng.seed = int(m.args.get("luck", "4"))
	c.enabled = true
	c._spawn_timer = 1.0e9
	var number: int = c.herds.call_herd("tenontosaurus", at)
	for i: int in int(9.0 * FPS):
		await tree.process_frame
	var them: Array = c.herds.members(number)
	print("herd of %d, %d young" % [them.size(), them.filter(func(b: Creatures.Beast) -> bool: return b.size < 1.0).size()])
	var look: Vector3 = c.herds._average(them)
	var from: Vector3 = look - away * 14.0 + up * 4.0
	var dry: bool = m.args.has("dry")  # only tells what happens
	var soft: float = 0.06
	var hunter: int = 0
	var said: Dictionary = {}
	for i: int in int(float(m.args.get("seconds", "20")) * FPS):
		if i == int(3.0 * FPS):
			hunter = c.spawn("raptor", _ground(look + away.cross(up).normalized() * 22.0 + away * 4.0))
		var goal: Vector3 = c.herds._average(c.herds.members(number))
		if hunter != 0 and c.beasts.has(hunter):
			var b: Creatures.Beast = c.beasts[hunter]
			var p: Creatures.Beast = c.beasts.get(b.prey)
			if p != null:
				goal = (b.pos + p.pos) * 0.5 if b.pos.distance_to(p.pos) < 16.0 else goal.lerp(p.pos, 0.5)
				soft = lerpf(soft, 0.20, 0.03)
			for o: Creatures.Beast in [b] + them:
				if said.get(o.id, -1) != o.state and o.state in [Creatures.WINDUP, Creatures.DEAD, Creatures.FLINCH]:
					print("  %.1f s: %s %s" % [i / FPS, "hunter" if o == b else ("young" if o.size < 1.0 else "grown"), ["", "", "", "", "attacks", "", "", "is hit", "dies"][o.state]])
				said[o.id] = o.state
		look = look.lerp(goal, soft)
		# It comes along at the side and never loses them.
		var flat: Vector3 = from - look
		flat -= up * flat.dot(up)
		from = from.lerp(look + flat.normalized() * lerpf(14.0, 10.0, clampf(i / 150.0, 0.0, 1.0)) + up * 3.6, 0.22)
		if dry:
			await tree.process_frame
		else:
			await _shot(tree, from, look + up * 0.9, 48.0)
	print("FILM %d pictures" % frame)


func _ground(at: Vector3) -> Vector3:
	var g: Vector3 = w.ground_under(w.surface_near(at), 2.0, 3.0)
	return g if g.is_finite() else w.surface_near(at)


func _stand(place: Vector3, look: Vector3, act: int) -> void:
	rig.global_transform = Transform3D(Basis.looking_at(look, w.up_at(place)), place)
	rig.move(1.0 / FPS, 0.0, act)


func _settle(place: Vector3, look: Vector3, act: int, steps: int) -> void:
	for i: int in steps:
		_stand(place, look, act)


func _shot(tree: SceneTree, from: Vector3, to: Vector3, fov: float) -> void:
	# Never below the ground
	var low: Vector3 = _ground(from)
	var up: Vector3 = w.up_at(from)
	if (from - low).dot(up) < 0.7:
		from = low + up * 0.7
	camera.fov = fov
	camera.look_at_from_position(from, to, up)
	RenderingServer.render_loop_enabled = true
	await tree.process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	m.get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [folder, frame], 0.95)
	frame += 1
