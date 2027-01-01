class_name PackFilm
extends RefCounted
## Films a man and the ten saddled raptors he has tamed. Used by tools/film.sh with --raptors.
## The raptors are real tames: net/tames.gd decides where they go, and CreatureViews draws them.
## Only the man, the camera and where everyone stands at the start of a shot are planned here.
## Everything is worked out again from picture 0 in every run, so several runs can each draw a part of the same film.
## Places are given as (ahead, right, height) in metres, seen from the spot where the film ends.
##   --from=N --to=N   draw only these pictures (the last one not included)
##   --step=N          draw only every Nth picture, for a quick look
##   --shots=1,3       draw only these shots
##   --dry             draw nothing, only measure

const DT: float = 1.0 / 24.0
const PACK: int = 10
# A meadow on a hill without trees, in the world with seed 7. Found by trying 400,000 places.
const PLACE: Vector3 = Vector3(0.507609, 0.481199, 0.714689)
const AHEAD: Vector3 = Vector3(-0.74616, 0.66027, 0.08540)
const PLANET_ASIDE: float = 0.10       # how far right of straight ahead the ringed planet stands
const ROOM: float = 0.85                # metres between the backs of two raptors: they are about 0.6 m wide
const ROOM_EYE: float = 1.7            # metres between a raptor and the camera
const SPINE: Array[String] = ["head", "neck", "body", "tail1", "tail3"]

var m: Node
var w: PlanetWorld
var c: Creatures
var views: CreatureViews
var camera: Camera3D
var man: Node3D
var body: BodyRig
var tall: bool = false                 # for phones
var folder: String
var middle: Vector3
var up: Vector3
var ahead: Vector3
var right: Vector3
var frame: int = 0
var events: PackedStringArray = []
var pack: Array[int] = []              # the ids of the raptors in this shot
var _clock: float = 0.0                # the time the wind in the grass has reached
var _beats: Dictionary = {}            # who -> steps so far
var _gaze: Dictionary = {}             # raptor -> how far its head is turned
var _man_up: float = 0.0               # height of the man's feet, smooth
var _was: Vector3
var _drawn: int = -10
var _arm: Array[float] = [0.5, 1.0, 0.4]  # shoulder forward, arm outward, elbow
var _hand_off: float = 0.0             # how far his hand is from where it should be
var _touch: Dictionary = {}            # who is too close to whom, in how many pictures
var _seen: Array = []                  # measurements of this shot


func run(main: Node, to: String) -> void:
	m = main
	w = m.session.world
	c = m.session.creatures
	views = m.creature_views
	folder = to
	tall = m.args.has("tall")
	var tree: SceneTree = m.get_tree()
	_set_stage()
	await _loaded(tree)
	_tame_them()
	# Grown raptors are 3 m long. For the film they leave each other more room than in the game.
	c.kinds.raptor.apart = 3.2
	var began: int = Time.get_ticks_msec()
	var drawn: int = 0
	var plans: Array = [_arrival(), _friend(), _walk(), _run(), _home()]
	var now: float = 100.0
	for i: int in plans.size():
		var plan: Dictionary = plans[i]
		var slow: float = plan.get("slow", 1.0)
		var first: int = frame
		_begin(plan)
		for k: int in roundi(float(plan.seconds) / DT):
			var t: float = k * DT
			_play(plan, t * slow, DT * slow)
			var cam: Array = plan.camera.call(t / float(plan.seconds))
			_aim(cam[0], cam[1], cam[2])
			_measure()
			if k in plan.get("calls", []):
				events.append("%d answer" % frame)
			if _wanted(i + 1, frame):
				await _draw(tree, now, slow)
				drawn += 1
			now += DT * slow
			frame += 1
		_report(i + 1, first)
	var f: FileAccess = FileAccess.open(folder + "/events.txt", FileAccess.WRITE)
	f.store_string("\n".join(events))
	f.close()
	Engine.time_scale = 1.0
	print("FILM %d pictures, %d drawn, %.2f s each" % [frame, drawn, (Time.get_ticks_msec() - began) / 1000.0 / maxi(drawn, 1)])


# --- The five shots ---
# man: seconds -> [ahead, right, where he faces (0 is ahead, positive is left)]. Time before 0 is played but not filmed.
# camera: 0 to 1 -> [from, to, angle of view]

## Alone on the hill. Then they come running from behind the camera, and gather round him.
func _arrival() -> Dictionary:
	return {"seconds": 8.0, "luck": 5, "before": 0.0, "calls": [66, 130], "loose": 1.5,
		"man": func(t: float) -> Array: return [0.0, 0.0, PI * _ease((t - 2.9) / 1.3) * 0.93],
		"head": func(t: float) -> float: return 0.75 * _ease((t - 2.2) / 0.5) * (1.0 - _ease((t - 3.1) / 0.9)),
		"pack": [[-38, -14], [-40, 15], [-43, -18], [-44, 18], [-47, -14], [-49, 15], [-36, -22], [-38, 23], [-51, -19], [-52, 20]],
		"camera": func(k: float) -> Array:
			var back: float = _ease((k - 0.52) / 0.44)
			var down: float = _ease((k - 0.22) / 0.26)  # first the whole planet, then the ground
			return [Vector3(lerpf(-7.2 - k, -15.0, back), lerpf(0.3, -1.0, back), lerpf(0.85, 5.0, back)), Vector3(lerpf(0.0, -1.5, back), 0, lerpf(lerpf(2.9, 1.75, down), 0.9, back)), 80.0 if tall else lerpf(54.0, 48.0, down)]}


## His hand on the neck of one of them.
func _friend() -> Dictionary:
	return {"seconds": 5.0, "before": 1.0, "calls": [70], "blur": true, "hand": true,
		"man": func(_t: float) -> Array: return [0.0, 0.0, PI + 0.35],
		"head": func(t: float) -> float: return -0.35 * _ease(t / 1.5),
		"pack": [[0.25, -1.38, PI + 0.8], [3.8, 2.4, PI], [5.2, -3.0, PI + 0.4], [6.6, 0.9, PI], [6.0, 5.0, PI - 0.5], [3.2, 6.0, PI - 0.6], [7.6, -5.4, PI + 0.5], [3.4, -6.6, PI + 0.7], [9.0, 4.0, PI - 0.2], [9.4, -1.9, PI]],
		"camera": func(k: float) -> Array: return [Vector3(-3.6, lerpf(0.9, -0.1, _ease(k)), 1.35), Vector3(0, -0.5, 1.28), 46.0 if tall else 35.0]}


## Slower than life: he walks at us, the pack behind him.
func _walk() -> Dictionary:
	return {"seconds": 5.5, "luck": 32, "before": 0.8, "slow": 0.6, "lead": 0.8, "calls": [], "loose": 0.9,
		"man": func(t: float) -> Array: return [-32.0 + 2.7 * t, 0.0, 0.0],
		"pack": [[-1.4, -3.1], [-1.5, 3.1], [-2.4, -6.0], [-2.5, 6.0], [-4.4, -2.0], [-4.6, 1.8], [-6.0, -5.2], [-6.2, 5.0], [-7.8, -1.9], [-8.2, 1.9]],
		"camera": func(k: float) -> Array:
			var at: float = -32.0 + 2.7 * 0.6 * 5.5 * k
			return [Vector3(at + lerpf(7.4, 5.4, k), 0.9, 0.85), Vector3(at - 1.5, 0, 1.15), 76.0 if tall else 44.0]}


## All of them running, seen from the side.
func _run() -> Dictionary:
	return {"seconds": 5.0, "before": 0.6, "luck": 21, "slow": 0.85, "lead": 5.0, "clear": true, "calls": [40], "loose": 0.8,
		"man": func(t: float) -> Array: return [-26.0 + 6.6 * t, -1.5, 0.0],
		"pack": [[1.2, 3.4], [-1.8, -2.4], [-1.2, 6.2], [-3.2, 2.2], [-5.4, -3.8], [-4.4, 5.2], [-5.8, -0.4], [-7.0, 3.0], [-8.8, -2.4], [-9.2, 1.0]],
		"camera": func(k: float) -> Array:
			var at: float = -26.0 + 6.6 * 0.85 * 5.0 * k
			return [Vector3(at + lerpf(-3.4, 4.5, k), -10.0, lerpf(2.3, 2.8, k)), Vector3(at - 2.6, -1.0, 0.9), 84.0 if tall else 48.0]}


## He stops and looks out over his world, and the camera rises.
func _home() -> Dictionary:
	return {"seconds": 7.5, "luck": 40, "before": 1.0, "lead": 0.0, "calls": [96], "loose": 0.7,
		"man": func(t: float) -> Array: return [-3.0 + 3.0 * _ease((t + 1.0) / 3.2), 0.0, 0.0],
		"pack": [[3.4, -2.6], [3.0, 3.0], [0.6, -4.2], [0.2, 4.4], [6.4, -3.6], [6.0, 4.0], [0.8, -7.4], [0.4, 7.6], [-2.6, -3.4], [-2.8, 3.8]],
		"camera": func(k: float) -> Array:
			var high: float = _ease(k)
			return [Vector3(lerpf(-9.5, -16.5, high), lerpf(1.0, 0.0, high), lerpf(1.5, 5.2, high)), Vector3(0, 0, lerpf(2.2, 8.0, high)), 82.0 if tall else lerpf(56.0, 64.0, high)]}


# --- Getting ready ---

func _set_stage() -> void:
	up = PLACE.normalized()
	ahead = (AHEAD - up * AHEAD.dot(up)).normalized()
	right = ahead.cross(up).normalized()
	middle = up * (PlanetWorld.ROUND_RADIUS + w.natural_height(up))
	# From here on everything moves only when this film says so.
	var p: Player = m.player
	p.place(middle + up * 1.5)
	p.active = false
	p.covered = 0.0
	p.eye_under = false
	p.lamp.light_energy = 0.0
	p.hide()
	m._update_sky()
	for n: Node in [m, p, c, views, m.session.life, m.grass_views, m.nature_views]:
		n.set_process(false)
	# In the game the sky turns with the way you walked. Here the planet stands where he looks.
	var flat: Vector3 = m.SHOW_IN_SKY
	flat.y = 0.0
	var way: Vector3 = ahead.rotated(up, -PLANET_ASIDE)
	m._sky_basis = Basis(way.cross(up), up, -way) * Basis(Quaternion(flat.normalized(), Vector3.FORWARD))
	m.env.sky_rotation = m._sky_basis.get_euler()
	m.sun.global_basis = m._sky_basis * m._sun_basis
	camera = Camera3D.new()
	camera.far = 60000.0
	m.add_child(camera)
	camera.make_current()
	man = Node3D.new()
	m.add_child(man)
	body = BodyRig.new()
	man.add_child(body)
	body.world = w
	m.grass_views.use(70.0, float(m.presets[m.preset].grass_density))
	m.nature_views.use(420.0, 85.0)


## Waits until the ground is there, and puts every tree and rock in its place.
func _loaded(tree: SceneTree) -> void:
	RenderingServer.render_loop_enabled = false
	await CreatureFilm._wait(tree, 4.0)
	var quiet: int = 0
	var limit: int = Time.get_ticks_msec() + 240000
	while quiet < 8 and Time.get_ticks_msec() < limit:
		var left: int = 0
		for n: Variant in VoxelEngine.get_stats().tasks.values():
			left += int(n)
		quiet = quiet + 1 if left == 0 else 0
		await CreatureFilm._wait(tree, 0.25)
	if quiet < 8:
		push_error("The ground was not ready in time")
	m.nature_views._look_around()
	while not m.nature_views._queue.is_empty():
		m.nature_views._show(m.nature_views._queue.pop_back())


## Ten wild raptors become his, and each gets a saddle from his bag.
func _tame_them() -> void:
	c.enabled = true
	c._spawn_timer = 1.0e9
	c._rng.seed = 7
	_stand_at(middle)
	for i: int in PACK:
		m.session.tames.give(c.beasts[c.spawn("raptor", _ground(_at(-3.0 * i, 3.0)))], 1, 0.0)
	var life: Life = m.session.life
	life.players[1].items["saddle"] = PACK
	for t: Dictionary in life.players[1].tames:
		m.session.tames.request(1, "saddle", int(t.id))
	m.session.tames.call_back_all(1)


func _stand_at(place: Vector3) -> void:
	m.session.poses[1] = Transform3D(Basis(right, up, -ahead), place + up * 0.9)
	m.session.flags[1] = 0


## Calls the ten out, new and the same in every run, and puts them where the shot begins.
func _begin(plan: Dictionary) -> void:
	c._rng.seed = 7
	c._next = 1
	c._send_timer = 0.0
	body.setup(1, false)
	body.position = Vector3.ZERO
	body._step = 0.0
	body._lean = 0.0
	_beats.clear()
	_gaze.clear()
	_seen.clear()
	pack.clear()
	var t: float = -float(plan.before)
	var at: Array = plan.man.call(t)
	var place: Vector3 = _ground(_at(at[0], at[1]))
	_was = _at(at[0], at[1])
	_man_up = (place - middle).dot(up)
	_stand_at(place)
	m.session.tames.request(1, "summon_all", 0)
	pack.assign(c.beasts.keys())
	if pack.size() != PACK:
		push_error("Only %d raptors came" % pack.size())
	var luck: RandomNumberGenerator = RandomNumberGenerator.new()
	luck.seed = int(m.args.get("luck_run" if plan.has("clear") else "luck", m.args.get("luck", plan.get("luck", 1))))
	for i: int in pack.size():
		var b: Creatures.Beast = c.beasts[pack[i]]
		var start: Array = plan.pack[i]
		var off: float = float(plan.get("loose", 0.0))
		b.pos = _ground(_at(float(at[0]) + float(start[0]) + luck.randf_range(-off, off), float(at[1]) + float(start[1]) + luck.randf_range(-off, off)))
		b.dir = ahead.rotated(up, float(start[2])) if start.size() > 2 else ahead
		views._followers[b.id].jump(views.rigs[b.id], views._goal(b))
		views.rigs[b.id].get_node("Tag").hide()
	while t < -0.0001:
		_play(plan, t, DT)
		t += DT
	camera.attributes = null
	if plan.has("blur"):
		var lens: CameraAttributesPractical = CameraAttributesPractical.new()
		lens.dof_blur_far_enabled = true
		lens.dof_blur_far_distance = 5.0
		lens.dof_blur_far_transition = 3.0
		lens.dof_blur_amount = 0.05
		camera.attributes = lens


# --- Every picture ---

func _play(plan: Dictionary, t: float, delta: float) -> void:
	var at: Array = plan.man.call(t)
	var flat: Vector3 = _at(at[0], at[1])
	var speed: float = flat.distance_to(_was) / delta
	_was = flat
	var place: Vector3 = _ground(flat)
	_man_up = lerpf(_man_up, (place - middle).dot(up), 1.0 - exp(-delta * 14.0))
	place = flat + up * (_man_up - (flat - middle).dot(up))
	man.global_transform = Transform3D(Basis(right, up, -ahead).rotated(up, float(at[2])), place + up * BodyRig.FEET)
	body.animate(delta, speed, 0, 0.0)
	if plan.has("head"):
		var turned: float = plan.head.call(t)
		_twist(body, "neck", turned * 0.4)
		_twist(body, "head", turned * 0.6)
	# The pack follows him. In a run it aims a little ahead, so that it stays close.
	_stand_at(place + ahead * float(plan.get("lead", 0.0)))
	c._process(delta)
	views._process(delta)
	_make_room(delta, t, plan.has("clear"))
	for id: int in pack:
		_look_at_him(id, delta)
		views.bars[id].hide()
	if plan.has("hand"):
		_lay_hand()
	if t >= 0.0:
		_steps(speed)


## In the game tames may brush against each other. Here they step aside a little, so that no body goes through another
## one or through the camera. This only shifts where they walk; where they go is still decided by net/tames.gd.
func _make_room(delta: float, t: float, clear: bool) -> void:
	var spines: Array = pack.map(_spine)
	var push: Array[Vector3] = []
	push.resize(pack.size())
	for i: int in spines.size():
		for j: int in i:
			if spines[i][2].distance_to(spines[j][2]) > 5.0:
				continue
			for part: Array in [[0, 1, 0, 1], [1, 3, 1, 3], [0, 1, 1, 3], [1, 3, 0, 1], [0, 1, 3, 4], [3, 4, 0, 1], [1, 3, 3, 4], [3, 4, 1, 3]]:
				var two: PackedVector3Array = Geometry3D.get_closest_points_between_segments(spines[i][part[0]], spines[i][part[1]], spines[j][part[2]], spines[j][part[3]])
				var gap: float = two[0].distance_to(two[1])
				var room: float = ROOM if 4 not in part else ROOM * 0.6
				if gap < room:
					var way: Vector3 = _aside(two[0] - two[1], spines[i][2] - spines[j][2])
					push[i] += way * (room - gap)
					push[j] -= way * (room - gap)
		if clear:
			var feet: Vector3 = man.global_position - up * 0.9
			for k: int in 4:
				var two: PackedVector3Array = Geometry3D.get_closest_points_between_segments(spines[i][k], spines[i][k + 1], feet, feet + up * 1.7)
				var gap: float = two[0].distance_to(two[1])
				if gap < 1.1:
					push[i] += _aside(two[0] - two[1], spines[i][2] - feet) * (1.1 - gap) * 2.0
		if t > 0.0:
			var eye: Vector3 = camera.global_position
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(eye, spines[i][0], spines[i][4])
			if near.distance_to(eye) < ROOM_EYE:
				push[i] += _aside(near - eye, spines[i][2] - eye) * (ROOM_EYE - near.distance_to(eye)) * 2.0
	for i: int in pack.size():
		if push[i] != Vector3.ZERO:
			var b: Creatures.Beast = c.beasts[pack[i]]
			b.pos = _ground(b.pos + (push[i] * 4.0).limit_length(3.2) * delta)


func _aside(way: Vector3, other: Vector3) -> Vector3:
	way -= up * way.dot(up)
	if way.length() < 0.15:
		way = other - up * other.dot(up)
	return way.normalized() if way.length() > 0.01 else right


## A standing raptor watches him.
func _look_at_him(id: int, delta: float) -> void:
	var rig: RaptorRig = views.rigs[id]
	var to: Vector3 = rig.global_transform.affine_inverse() * man.global_position
	var wish: float = clampf(atan2(-to.x, -to.z), -1.15, 1.15) * clampf(1.0 - views._followers[id].speed / 3.0, 0.0, 1.0)
	_gaze[id] = lerpf(float(_gaze.get(id, wish)), wish, 1.0 - exp(-delta * 3.0))
	_twist(rig, "neck", float(_gaze[id]) * 0.35)
	_twist(rig, "neck2", float(_gaze[id]) * 0.30)
	_twist(rig, "head", float(_gaze[id]) * 0.25)


func _twist(rig: BoneRig, bone: String, by: float) -> void:
	var i: int = rig._bones[bone]
	rig.skeleton.set_bone_pose_rotation(i, Quaternion(Vector3.UP, by) * rig.skeleton.get_bone_pose_rotation(i))


## Looks for the turns of his right arm that bring the hand to the neck of the first raptor.
func _lay_hand() -> void:
	var rig: RaptorRig = views.rigs[pack[0]]
	var neck: Vector3 = rig.global_transform * (rig.model.transform * rig.spot("neck2", Vector3.ZERO))
	var head: Vector3 = rig.global_transform * (rig.model.transform * rig.spot("head", Vector3.ZERO))
	var goal: Vector3 = neck.lerp(head, 0.15 + 0.2 * sin(body._clock * 1.1))
	goal += (man.global_position + up * 0.5 - goal).normalized() * 0.13
	var size: float = 0.30
	for i: int in 24:
		for k: int in 3:
			for way: float in [-size, size]:
				var old: float = _arm[k]
				var was: float = _reach_to(goal)
				_arm[k] = clampf(old + way, [-0.5, -0.2, 0.05][k], [2.0, 1.6, 1.9][k])
				if _reach_to(goal) > was:
					_arm[k] = old
		size *= 0.82
	_hand_off = _reach_to(goal)


func _reach_to(goal: Vector3) -> float:
	var down: float = _arm[1] - body._rest_arm
	body.turn_to("arm_r", Quaternion(Vector3.RIGHT, _arm[0]) * Quaternion(Vector3.BACK, down))
	body.turn_to("fore_r", Quaternion(Quaternion(Vector3.BACK, -down) * Vector3.RIGHT, _arm[2]))
	return (body.global_transform * (body.model.transform * body.spot("hand_r", Vector3(0, -0.08, -0.02)))).distance_to(goal)


## Feet that came down since the last picture, for the sound.
func _steps(speed: float) -> void:
	if _beat(0, body._step) and speed > 0.3:
		events.append("%d step" % frame)
	for id: int in pack:
		var rig: RaptorRig = views.rigs[id]
		var fast: float = views._followers[id].speed
		var away: float = rig.global_position.distance_to(camera.global_position)
		if _beat(id, rig._step) and fast > 0.5 and away < 16.0:
			events.append("%d %s" % [frame, "stomp" if fast > 5.0 and away < 7.0 else "step"])


func _beat(who: int, step: float) -> bool:
	var now: int = floori(step / PI - 0.5)
	var new: bool = _beats.has(who) and _beats[who] != now
	_beats[who] = now
	return new


func _aim(from: Vector3, to: Vector3, angle: float) -> void:
	var eye: Vector3 = _over(from)
	var low: Vector3 = _ground(eye)
	if (eye - low).dot(up) < 0.45:
		eye = low + up * 0.45
	camera.fov = angle
	camera.look_at_from_position(eye, _over(to), up)
	m.player.camera.global_position = eye  # the grass grows around this one


func _draw(tree: SceneTree, now: float, slow: float) -> void:
	m.grass_views._look_around()
	while not m.grass_views._queue.is_empty():
		m.grass_views._grow(m.grass_views._queue.pop_back())
	RenderingServer.render_loop_enabled = true
	if _drawn != frame - 1:
		# After a cut, a few pictures are thrown away until light and sky have settled. The wind waits meanwhile.
		Engine.time_scale = 0.0
		for i: int in 8 if _drawn < 0 else 3:
			await tree.process_frame
			await RenderingServer.frame_post_draw
		if _drawn < 0:
			_clock = Engine.get_frames_drawn() * DT
		RenderingServer.force_draw(false, maxf(0.0, now - DT * slow - _clock))
	_drawn = frame
	_clock = now
	Engine.time_scale = slow
	await tree.process_frame
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	m.get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [folder, frame], 0.95)


func _wanted(shot: int, number: int) -> bool:
	if m.args.has("dry") or number < int(m.args.get("from", "0")) or number >= int(m.args.get("to", "999999")):
		return false
	return number % int(m.args.get("step", "1")) == 0 and (not m.args.has("shots") or str(shot) in str(m.args.shots).split(","))


# --- Measuring, so that nobody has to trust their eyes ---

func _spine(id: int) -> Array:
	var rig: BoneRig = views.rigs[id]
	return SPINE.map(func(bone: String) -> Vector3: return rig.global_transform * (rig.model.transform * rig.spot(bone, Vector3.ZERO)))


func _in_view(p: Vector3) -> bool:
	var at: Vector3 = camera.global_transform.affine_inverse() * p
	var size: Vector2 = m.get_viewport().get_visible_rect().size
	if DisplayServer.get_name() == "headless":
		size = Vector2(9, 16) if tall else Vector2(16, 9)
	var high: float = tan(deg_to_rad(camera.fov * 0.5))
	return at.z < -0.1 and absf(at.y / at.z) < high and absf(at.x / at.z) < high * size.x / size.y


func _measure() -> void:
	var eye: Vector3 = camera.global_position
	var seen: int = 0
	var clear: int = 0
	var near_eye: float = INF
	var near_man: float = INF
	var near_other: float = INF
	var feet: float = 0.0
	var spines: Array = pack.map(_spine)
	var feet_at: Vector3 = man.global_position - up * 0.9
	for i: int in spines.size():
		var s: Array = spines[i]
		# Counted when its head and the middle of its body are in the picture, with no hill in front.
		seen += int(_in_view(s[0]) and _in_view(s[2]) and w.clear_line(eye, s[2]))
		clear += int(_shows(spines, i, eye))
		for k: int in s.size() - 1:
			near_eye = minf(near_eye, Geometry3D.get_closest_point_to_segment(eye, s[k], s[k + 1]).distance_to(eye))
			near_man = minf(near_man, _gap(s[k], s[k + 1], feet_at, feet_at + up * 1.7))
			for j: int in i:
				for n: int in s.size() - 1:
					near_other = minf(near_other, _gap(s[k], s[k + 1], spines[j][n], spines[j][n + 1]))
		feet = maxf(feet, absf(_sole(views.rigs[pack[i]])))
	if m.args.has("who"):
		for i: int in spines.size():
			for j: int in i:
				if (_in_view(spines[i][2]) or _in_view(spines[j][2])) and _gap(spines[i][1], spines[i][3], spines[j][1], spines[j][3]) < 0.5:
					_touch[[j, i]] = int(_touch.get([j, i], 0)) + 1
			if Geometry3D.get_closest_point_to_segment(eye, spines[i][0], spines[i][4]).distance_to(eye) < 1.3:
				_touch[["camera", i]] = int(_touch.get(["camera", i], 0)) + 1
			if _in_view(spines[i][2]) and absf(_sole(views.rigs[pack[i]])) > 0.2:
				_touch[["feet", i]] = int(_touch.get(["feet", i], 0)) + 1
	_seen.append([seen, near_eye, near_man, near_other, feet, int(_in_view(man.global_position)), (eye - _ground(eye)).dot(up), int(m.session.nature.blocked(eye, 0.6)), eye.distance_to(man.global_position), clear])


## Is at least half of it in the picture, and not behind another raptor or the man?
func _shows(spines: Array, i: int, eye: Vector3) -> bool:
	var good: int = 0
	for p: Vector3 in spines[i]:
		var free: bool = _in_view(p) and _gap(eye, p, man.global_position - up * 0.8, man.global_position + up * 0.7) > 0.22
		for j: int in spines.size():
			free = free and (j == i or (_gap(eye, p, spines[j][1], spines[j][2]) > 0.2 and _gap(eye, p, spines[j][2], spines[j][3]) > 0.2))
		good += int(free)
	return good >= 3


func _gap(a: Vector3, b: Vector3, p: Vector3, q: Vector3) -> float:
	var two: PackedVector3Array = Geometry3D.get_closest_points_between_segments(a, b, p, q)
	return two[0].distance_to(two[1])


## How far the lower foot is above the ground.
func _sole(rig: RaptorRig) -> float:
	var best: float = INF
	for toes: String in ["toes0", "toes1"]:
		var at: Vector3 = rig.global_transform * (rig.model.transform * rig.spot(toes, Vector3.ZERO))
		best = minf(best, (at - _ground(at)).dot(up) - rig.rest(toes).y * rig.model.scale.y)
	return best


func _report(shot: int, first: int) -> void:
	if m.args.has("who"):
		if shot == 2:
			print("LAY hand off by %.2f, arm %s, head of the raptor %s neck %s man's head %s" % [_hand_off, _arm, _local(_spine(pack[0])[0]), _local(_spine(pack[0])[1]), _local(man.global_position + up * 0.75)])
		var bad: float = 0.0
		for k: Array in _touch:
			bad += float(_touch[k])
		for v: Array in _seen:
			bad += 2.0 * float(v[2] < 0.75) + 2.0 * float(v[7]) + (0.0 if v[1] > 1.2 else 3.0) - float(v[9]) * 0.1
		print("FILM   shot %d score %.1f luck %s" % [shot, bad, m.args.get("luck", "-")])
		print("FILM   too close: ", _touch)
		_touch.clear()
		var trees: Array = range(_seen.size()).filter(func(i: int) -> bool: return _seen[i][7] > 0)
		print("FILM   camera in a tree in pictures ", trees, " near a raptor in ", range(_seen.size()).filter(func(i: int) -> bool: return _seen[i][1] < 1.2))
	var column: Callable = func(i: int) -> Array: return _seen.map(func(s: Array) -> float: return s[i])
	var count: Array = column.call(0)
	var line: String = ""
	var plain: String = ""
	for i: int in range(0, count.size(), 12):
		line += "%d " % count[i]
		plain += "%d " % column.call(9)[i]
	print("FILM shot %d from %d: raptors in view %s| all ten in %d of %d | not hidden by others %s" % [shot, first, line, count.count(10.0), count.size(), plain])
	print("FILM   camera to raptor %.2f, man to raptor %.2f, raptor to raptor %.2f, feet off by %.2f, man in view %d%%, camera above ground %.2f, in a tree %d, to man %.1f-%.1f" % [
		column.call(1).min(), column.call(2).min(), column.call(3).min(), column.call(4).max(), 100.0 * column.call(5).count(1.0) / count.size(), column.call(6).min(), column.call(7).max(), column.call(8).min(), column.call(8).max()])


# --- Places ---

func _at(far: float, aside: float) -> Vector3:
	var way: Vector3 = (middle + ahead * far + right * aside).normalized()
	return way * (PlanetWorld.ROUND_RADIUS + w.natural_height(way))


## Height is above the ground there. The natural ground is smooth, so the camera does not shake.
func _over(place: Vector3) -> Vector3:
	return _at(place.x, place.y) + up * place.z


func _local(p: Vector3) -> Vector3:
	return Vector3((p - middle).dot(ahead), (p - middle).dot(right), (p - middle).dot(up)).snappedf(0.01)


func _ground(at: Vector3) -> Vector3:
	var g: Vector3 = w.ground_under(at, 3.0, 12.0)
	return g if g.is_finite() else w.surface_near(at)


func _ease(k: float) -> float:
	return smoothstep(0.0, 1.0, k)
