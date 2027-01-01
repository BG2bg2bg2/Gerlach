class_name LairSounds
extends Node
## What you hear of a boss and of the center of the Earth. Every computer works this out from what the boss does; nothing is sent.
## A boss called "suchomimus" uses "suchomimus_roar" and so on from sounds.json, or the shared "swipe" when it has none of its own.

# Every warning has its own sound, so a fight can also be read with the ears.
const WARNINGS: Dictionary = {
	Creatures.ALERT: "roar", Creatures.WINDUP: "hiss", Creatures.CLAW: "growl", Creatures.TAIL: "rumble",
	Creatures.STOMP: "rise", Creatures.BRACE: "scrape", Creatures.CHARGE: "charge",
}
const STRIKES: Dictionary = {Creatures.WINDUP: "snap", Creatures.CLAW: "swipe", Creatures.TAIL: "sweep", Creatures.STOMP: "stomp"}
const QUIET: float = -60.0

var sounds: Sounds
var creatures: Creatures
var views: CreatureViews
var world: PlanetWorld
var _states: Dictionary = {}        # id -> last state
var _again: Dictionary = {}         # id -> seconds until the next breath or scrape
var _falls: Dictionary = {}         # id -> seconds until the body hits the ground
var _grunt_in: float = 0.0
var _loops: Array = []              # [voice, its loudness, only in the hollow]


func setup(p_sounds: Sounds, p_views: CreatureViews) -> void:
	sounds = p_sounds
	views = p_views
	creatures = views.creatures
	world = creatures.session.world
	creatures.hit.connect(_on_hit)
	creatures.appeared.connect(_listen)
	for id: int in creatures.beasts:
		_listen(id)
	var l: Lair = world.lair
	if l == null:
		return
	_add_loop("lair_heart", Lair.UP * (Lair.SEA + LairViews.HEART_UP), true)
	_add_loop("lair_water", Lair.UP * Lair.SEA, true)
	_add_loop("gate_hum", l.arrival + world.up_at(l.arrival) * 1.7, true)
	if l.has_way_in():
		_add_loop("gate_hum", l.gate + world.up_at(l.gate) * 1.7, false)


func _add_loop(what: String, at: Vector3, deep: bool) -> void:
	if sounds.has(what):
		var v: AudioStreamPlayer3D = sounds.endless(what, at)
		_loops.append([v, v.volume_db, deep])
		v.volume_db = QUIET


func _listen(id: int) -> void:
	# The view of a new creature is made by the same signal, so wait until it is there.
	await get_tree().process_frame
	if views.rigs.has(id) and views.rigs[id].has_signal("stepped"):
		views.rigs[id].connect("stepped", _on_step.bind(id))


func _name(b: Creatures.Beast, what: String) -> String:
	return b.kind + "_" + what if sounds.has(b.kind + "_" + what) else what


func _mouth(b: Creatures.Beast) -> Vector3:
	var rig: Node3D = views.rigs.get(b.id)
	return rig.mouth() if rig != null and rig.has_method("mouth") else b.pos + world.up_at(b.pos)


func _say(b: Creatures.Beast, what: String) -> void:
	sounds.play(_name(b, what), _mouth(b), views.rigs.get(b.id))


func _on_step(strength: float, id: int) -> void:
	if not creatures.beasts.has(id):
		return
	var b: Creatures.Beast = creatures.beasts[id]
	var wet: bool = world.is_water(b.pos + world.up_at(b.pos) * 0.5)
	sounds.play(_name(b, "splash" if wet else "step"), b.pos, null, linear_to_db(lerpf(0.55, 1.0, strength)))


func _on_hit(id: int) -> void:
	if not creatures.beasts.has(id):
		return
	var b: Creatures.Beast = creatures.beasts[id]
	var at: Vector3 = creatures.middle(b)
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye != null and creatures.kinds[b.kind].has("parts"):
		var best: float = INF
		for part: Array in creatures.part_places(b):
			var away: float = eye.global_position.distance_to(part[0]) - float(part[1])
			if away < best:
				best = away
				at = part[0]
	sounds.play("hit", at)
	# It complains now and then, but never over one of its warnings.
	if _grunt_in <= 0.0 and b.state in [Creatures.CHASE, Creatures.REST, Creatures.WORN_OUT] and sounds.has(b.kind + "_hurt"):
		_grunt_in = randf_range(1.6, 3.2)
		_say(b, "hurt")


func _process(delta: float) -> void:
	if sounds == null:
		return
	_grunt_in -= delta
	_hear_place(delta)
	if creatures.frozen:
		return
	for id: int in _states.keys():
		if not creatures.beasts.has(id):
			_states.erase(id)
			_again.erase(id)
			_falls.erase(id)
	for b: Creatures.Beast in creatures.beasts.values():
		if creatures.kinds[b.kind].has("attacks"):
			_hear_boss(b, delta)


func _hear_boss(b: Creatures.Beast, delta: float) -> void:
	var was: int = int(_states.get(b.id, b.state))
	_states[b.id] = b.state
	if was != b.state:
		_again[b.id] = 0.25 if b.state == Creatures.WORN_OUT else 0.9
		if STRIKES.has(was) and b.state == Creatures.REST:
			sounds.play(_name(b, STRIKES[was]), b.pos if was == Creatures.STOMP else (b.pos - b.dir * 3.5 + world.up_at(b.pos) * 2.0 if was == Creatures.TAIL else _mouth(b)))
		if b.state == Creatures.DEAD:
			_say(b, "death")
			_falls[b.id] = 0.65
		elif b.state == Creatures.BRACE:
			sounds.play(_name(b, "scrape"), b.pos)
		elif WARNINGS.has(b.state):
			_say(b, WARNINGS[b.state])
	_again[b.id] = float(_again.get(b.id, 0.0)) - delta
	if _again[b.id] <= 0.0 and b.state == Creatures.WORN_OUT:
		_again[b.id] = 1.45
		_say(b, "breath")
	elif _again[b.id] <= 0.0 and b.state == Creatures.BRACE:
		_again[b.id] = 0.9
		sounds.play(_name(b, "scrape"), b.pos)
	if _falls.has(b.id):
		_falls[b.id] -= delta
		if _falls[b.id] <= 0.0:
			_falls.erase(b.id)
			sounds.play(_name(b, "fall"), b.pos)


## The places themselves: they come up and fade softly, and cost nothing while nobody is near.
func _hear_place(delta: float) -> void:
	var eye: Camera3D = get_viewport().get_camera_3d()
	if eye == null:
		return
	var deep: bool = world.in_lair(eye.global_position)
	for l: Array in _loops:
		var v: AudioStreamPlayer3D = l[0]
		var near: bool = deep == bool(l[2]) and eye.global_position.distance_to(v.global_position) < v.max_distance
		if near and not v.playing:
			v.play(randf() * v.stream.get_length())
		v.volume_db = move_toward(v.volume_db, float(l[1]) if near else QUIET, delta * 40.0)
		if not near and v.playing and v.volume_db <= QUIET + 0.1:
			v.stop()
