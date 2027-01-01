class_name CreatureViews
extends Node3D
## Draws the creatures that Creatures knows about, moving them smoothly between updates.

var creatures: Creatures
var rigs: Dictionary = {}          # id -> RaptorRig
var _followers: Dictionary = {}    # id -> Follower
var bars: Dictionary = {}          # id -> HealthBar
var aimed: int = 0                 # the creature under the crosshair


func setup(p_creatures: Creatures) -> void:
	creatures = p_creatures
	RaptorRig.prepare()
	creatures.appeared.connect(_add)
	creatures.left.connect(_remove)
	creatures.hit.connect(func(id: int) -> void:
		if rigs.has(id):
			rigs[id].flinch())
	for id: int in creatures.beasts:
		_add(id)


func _exit_tree() -> void:
	RaptorRig.clear()


func _add(id: int) -> void:
	var rig: RaptorRig = RaptorRig.new()
	rig.world = creatures.session.world
	rig.setup(id)
	add_child(rig)
	rigs[id] = rig
	_followers[id] = Follower.new()
	_followers[id].jump(rig, _goal(creatures.beasts[id]))
	var bar: HealthBar = HealthBar.new()
	bar.position.y = 2.25
	rig.add_child(bar)
	bars[id] = bar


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
		var rig: RaptorRig = rigs[id]
		# Shown once it is hurt or when you aim at it.
		bars[id].visible = b.state != Creatures.DEAD and (b.health < b.max_health - 0.5 or id == aimed)
		bars[id].show_health(b.health / b.max_health)
		var goal: Transform3D = _goal(b)
		if rig.global_position.distance_to(goal.origin) > 8.0:
			_followers[id].jump(rig, goal)
			continue
		_followers[id].move(rig, goal, delta)
		rig.animate(delta, _followers[id].speed, b.state)
