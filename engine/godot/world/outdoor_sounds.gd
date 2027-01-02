class_name OutdoorSounds
extends Node
## What you hear outside: steps, water, chopping, mining, digging, wind, sea and the animals that are not bosses.
## Every computer works this out from what it already knows; nothing is sent.
## An animal called "raptor" uses "raptor_call", "raptor_alert", "raptor_bite", "raptor_hurt", "raptor_death" and "raptor_step"
## from sounds.json. Whatever is missing there stays silent.

const QUIET: float = -60.0
const RINGS: Array[float] = [12.0, 30.0, 60.0, 100.0, 150.0]   # how far away we look for a shore
const SEA_FAR: float = 170.0                                 # the sea is silent from here on
const FEET: float = 0.9

var sounds: Sounds
var session: Session
var world: PlanetWorld
var player: Player
var views: CreatureViews
var avatars: Dictionary
var shore: Vector3 = Vector3.INF    # the closest shore we know of
var wind: AudioStreamPlayer
var sea: AudioStreamPlayer3D
var _steps: Dictionary = {}         # who -> number of the last step
var _wet: Dictionary = {}           # peer id -> was swimming
var _in_air: Dictionary = {}        # peer id -> was in the air
var _states: Dictionary = {}        # creature id -> last state
var _calls: Dictionary = {}         # creature id -> seconds until it calls again
var _hurts: Dictionary = {}         # creature id -> time in ms from when it cries out again
var _look_in: float = 0.0
var _wind_db: float = 0.0
var _sea_db: float = 0.0


func setup(p_sounds: Sounds, p_session: Session, p_player: Player, p_views: CreatureViews, p_avatars: Dictionary) -> void:
	sounds = p_sounds
	session = p_session
	world = session.world
	player = p_player
	views = p_views
	avatars = p_avatars
	session.nature.shaken.connect(_on_shaken)
	session.nature.fell.connect(_on_fell)
	world.dug.connect(_on_dug)
	session.creatures.hit.connect(_on_hurt)
	if sounds.has("wind"):
		wind = sounds.endless_flat("wind")
		_wind_db = wind.volume_db
		wind.volume_db = QUIET
	if sounds.has("sea"):
		sea = sounds.endless("sea", player.global_position)
		_sea_db = sea.volume_db
		sea.volume_db = QUIET


func _process(delta: float) -> void:
	if sounds == null or not is_instance_valid(player):
		return
	_hear_person(0, player.body, player.global_position, player.doing(), player.velocity.length())
	for id: int in avatars:
		_hear_person(id, avatars[id].rig, avatars[id].node.global_position, int(session.flags.get(id, 0)), avatars[id].follow.speed)
	for id: int in _wet.keys():
		if id != 0 and not avatars.has(id):
			for book: Dictionary in [_wet, _in_air, _steps]:
				book.erase(id)
	_hear_place(delta)
	if not session.creatures.frozen:
		_hear_animals(delta)


## Plays something only if it can be heard, so that far things do not take the place of near ones.
func _near(what: String, at: Vector3, louder_db: float = 0.0, follow: Node3D = null) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if sounds.has(what) and eye != null and eye.global_position.distance_to(at) < float(sounds.book[what].get("far", 80.0)):
		sounds.play(what, at, follow, louder_db)


# --- People ---

func _hear_person(id: int, rig: BodyRig, pos: Vector3, doing: int, speed: float) -> void:
	var up: Vector3 = world.up_at(pos)
	var feet: Vector3 = pos - up * FEET
	var swims: bool = doing & Player.FLAG_SWIM != 0
	var air: bool = doing & Player.FLAG_AIR != 0
	var silent: bool = doing & (Player.FLAG_FLYING | Player.FLAG_DEAD) != 0
	# A foot touches the ground each time the legs are furthest apart. Swimming makes one stroke for every turn of the arms.
	var step: int = floori(rig._step / TAU) if swims else floori(rig._step / PI + 0.5)
	var stepped: bool = _steps.has(id) and step != int(_steps[id]) and speed > 0.6
	_steps[id] = step
	if not silent:
		if swims and not bool(_wet.get(id, true)):
			_near("plunge", pos)
		elif bool(_in_air.get(id, false)) and not air and not swims:
			_near("land", feet)
		elif swims and stepped:
			_near("step_water", pos, -5.0)
		elif stepped and not air:
			var soft: float = -12.0 if doing & (Player.FLAG_CROUCH | Player.FLAG_LIE) != 0 else lerpf(-5.0, 0.0, clampf((speed - 3.0) / 6.0, 0.0, 1.0))
			_near("step_" + ground_for(feet), feet, soft)
	_wet[id] = swims
	_in_air[id] = air and not silent


## sand, grass, stone or water: how a step sounds here.
func ground_for(feet: Vector3) -> String:
	if world.is_water(feet + world.up_at(feet) * 0.15):
		return "water"
	match world.ground_near(feet - world.up_at(feet) * 0.35):
		"sand":
			return "sand"
		"grass", "dirt", "":
			return "grass"
	return "stone"


# --- Work ---

func _on_shaken(id: int) -> void:
	var t: Dictionary = session.nature.thing(id)
	if not t.is_empty():
		_near("mine" if t.rock else "chop", t.pos + t.up * (0.6 if t.rock else 1.2))


## Without a direction it only tells a new player what was cut before.
func _on_fell(id: int, way: Vector3) -> void:
	var t: Dictionary = session.nature.thing(id)
	if way != Vector3.ZERO and not t.is_empty():
		_near("rock_breaks" if t.rock else "tree_falls", t.pos + t.up)


func _on_dug(center: Vector3, radius: float) -> void:
	# The ground that is left just below says what was dug.
	var left: String = world.ground_near(center - world.up_at(center) * (radius + 0.7))
	_near("dig" if left in ["sand", "grass", "dirt", ""] else "mine", center)


# --- Wind and sea ---

func _hear_place(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null:
		return
	var at: Vector3 = eye.global_position
	var deep: bool = world.in_lair(at)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 0.5
		shore = Vector3.INF if deep else find_shore(at)
	if wind != null:
		# Stronger on hills, almost gone in caves, silent under water.
		var high: float = clampf(world.altitude(at) / 60.0, 0.0, 1.0)
		var goal: float = QUIET if deep or player.eye_under else _wind_db + lerpf(0.0, 7.0, high) - 26.0 * player.covered
		_glide(wind, goal, delta)
	if sea != null:
		var goal: float = QUIET
		if shore != Vector3.INF:
			sea.global_position = sea.global_position.lerp(shore, clampf(delta * 1.5, 0.0, 1.0)) if sea.playing else shore
			goal = _sea_db + sea_loudness(at.distance_to(shore)) - 18.0 * player.covered
		_glide(sea, goal, delta)


## 0 dB at the water's edge, fading to nothing far inland.
static func sea_loudness(away: float) -> float:
	return lerpf(0.0, QUIET, pow(clampf(away / SEA_FAR, 0.0, 1.0), 1.3))


func _glide(v: Node, goal: float, delta: float) -> void:
	goal = maxf(goal, QUIET)
	if goal > QUIET + 1.0 and not v.playing:
		v.play(randf() * v.stream.get_length())
	v.volume_db = move_toward(v.volume_db, goal, delta * 22.0)
	if v.playing and v.volume_db <= QUIET + 0.5 and goal <= QUIET + 1.0:
		v.stop()


## The closest place where land and sea meet, or INF. Looks in 12 directions along RINGS.
func find_shore(from: Vector3) -> Vector3:
	var up: Vector3 = world.up_at(from)
	var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var here: bool = world.natural_height(from) < 0.0
	for i: int in RINGS.size():
		var best: float = INF
		var found: Vector3 = Vector3.INF
		for k: int in 12:
			var way: Vector3 = side.rotated(up, k * TAU / 12.0)
			if (world.natural_height(from + way * RINGS[i]) < 0.0) == here:
				continue
			# Halve the piece in which the change happens until it is small.
			var a: float = 0.0 if i == 0 else RINGS[i - 1]
			var b: float = RINGS[i]
			while b - a > 1.5:
				var half: float = (a + b) * 0.5
				if (world.natural_height(from + way * half) < 0.0) == here:
					a = half
				else:
					b = half
			if b < best:
				best = b
				found = from + way * b
		if found != Vector3.INF:
			return found - up * world.altitude(found) if world.kind == "round" else Vector3(found.x, 0.0, found.z)
	return Vector3.INF


# --- Animals ---

func _hear_animals(delta: float) -> void:
	var herd: Creatures = session.creatures
	for id: int in _states.keys():
		if not herd.beasts.has(id):
			_states.erase(id)
			_hurts.erase(id)
			_calls.erase(id)
			_steps.erase(-id)
	for b: Creatures.Beast in herd.beasts.values():
		if herd.kinds[b.kind].has("attacks"):
			continue   # bosses: LairSounds
		var was: int = int(_states.get(b.id, b.state))
		_states[b.id] = b.state
		if was != b.state:
			match b.state:
				Creatures.ALERT:
					_say(b, "alert")
				Creatures.WINDUP:
					_say(b, "bite")
				Creatures.DEAD:
					_say(b, "death")
		# Calm animals call to each other now and then.
		_calls[b.id] = float(_calls.get(b.id, randf_range(4.0, 25.0))) - delta
		if _calls[b.id] <= 0.0:
			_calls[b.id] = randf_range(18.0, 45.0)
			if b.state in [Creatures.IDLE, Creatures.ROAM]:
				_say(b, "call")
		var rig: Node3D = views.rigs.get(b.id)
		if rig != null and "_step" in rig:
			var step: int = floori(float(rig.get("_step")) / PI + 0.5)
			if _steps.has(-b.id) and step != int(_steps[-b.id]) and b.state != Creatures.DEAD:
				_near(b.kind + "_step", b.pos)
			_steps[-b.id] = step


## Somebody was hit. Not every time, or a long fight would be one long scream.
func _on_hurt(id: int) -> void:
	var b: Creatures.Beast = session.creatures.beasts.get(id)
	if b == null or b.state == Creatures.DEAD or session.creatures.kinds[b.kind].has("attacks") or Time.get_ticks_msec() < int(_hurts.get(id, 0)):
		return
	_hurts[id] = Time.get_ticks_msec() + 1500
	_say(b, "hurt")


func _say(b: Creatures.Beast, what: String) -> void:
	_near(b.kind + "_" + what, b.pos + world.up_at(b.pos) * 1.2, 0.0, views.rigs.get(b.id))
