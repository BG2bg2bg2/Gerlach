class_name CreatureViews
extends Node3D
## Draws the creatures that Creatures knows about, moving them smoothly between updates.

var creatures: Creatures
var rigs: Dictionary = {}          # id -> a rig, see RIGS
var _followers: Dictionary = {}    # id -> Follower
var bars: Dictionary = {}          # id -> HealthBar
var aimed: int = 0                 # the creature under the crosshair
var effects: BossEffects

## The body and way of moving of each creature: "rig" in creatures.json, or else its own name.
## A rig is a BoneRig with setup(id), animate(delta, speed, state) and flinch().
const RIGS: Dictionary = {"raptor": preload("res://world/raptor_rig.gd"), "suchomimus": preload("res://world/suchomimus_rig.gd"), "tenontosaurus": preload("res://world/tenontosaurus_rig.gd")}


func setup(p_creatures: Creatures) -> void:
	creatures = p_creatures
	effects = BossEffects.new()
	add_child(effects)
	effects.setup(creatures)
	for kind: String in creatures.kinds:
		if rig_of(kind) != null:
			rig_of(kind).prepare()
	creatures.appeared.connect(_add)
	creatures.left.connect(_remove)
	creatures.hit.connect(func(id: int) -> void:
		if rigs.has(id):
			rigs[id].flinch())
	for id: int in creatures.beasts:
		_add(id)


func rig_of(kind: String) -> GDScript:
	return RIGS.get(str(creatures.kinds[kind].get("rig", kind)))


func _exit_tree() -> void:
	BoneRig.clear()


func _add(id: int) -> void:
	var b: Creatures.Beast = creatures.beasts[id]
	var body: GDScript = rig_of(b.kind)
	if body == null:
		push_error("There is no model yet for " + b.kind)
		return
	var rig: BoneRig = body.new()
	rig.world = creatures.session.world
	rig.setup(id)
	rig.model.scale *= b.size  # young ones
	add_child(rig)
	rigs[id] = rig
	_followers[id] = Follower.new()
	_followers[id].jump(rig, _goal(creatures.beasts[id]))
	var bar: HealthBar = HealthBar.new()
	bar.position.y = float(creatures.kinds[b.kind].get("bar_height", 2.25)) * lerpf(1.0, b.size, 0.8)
	rig.add_child(bar)
	bars[id] = bar
	if rig.has_signal("stepped"):
		rig.connect("stepped", func(strength: float) -> void: effects.step(rig.global_position, strength))


func _remove(id: int) -> void:
	if rigs.has(id):
		rigs[id].queue_free()
		rigs.erase(id)
		_followers.erase(id)
		bars.erase(id)


func _goal(b: Creatures.Beast) -> Transform3D:
	var up: Vector3 = creatures.session.world.up_at(b.pos)
	return Transform3D(Basis.looking_at(b.dir - up * b.dir.dot(up), up), b.pos)


func _process(delta: float) -> void:
	if creatures == null or creatures.frozen:
		return
	for id: int in rigs:
		var b: Creatures.Beast = creatures.beasts[id]
		var rig: BoneRig = rigs[id]
		var big: bool = creatures.kinds[b.kind].has("attacks")  # a boss has its bar at the top of the screen
		# Shown once it is hurt or when you aim at it.
		bars[id].visible = not big and b.state != Creatures.DEAD and (b.health < b.max_health - 0.5 or id == aimed)
		bars[id].show_health(b.health / b.max_health)
		var goal: Transform3D = _goal(b)
		if rig.global_position.distance_to(goal.origin) > (14.0 if big else 8.0):
			_followers[id].jump(rig, goal)
			continue
		_followers[id].move(rig, goal, delta)
		rig.animate(delta, _followers[id].speed, b.state)
