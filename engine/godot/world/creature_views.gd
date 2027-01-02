class_name CreatureViews
extends Node3D
## Draws the creatures that Creatures knows about, moving them smoothly between updates.

var creatures: Creatures
var rigs: Dictionary = {}          # id -> a rig, see RIGS
var _followers: Dictionary = {}    # id -> Follower
var bars: Dictionary = {}          # id -> HealthBar
var sleep_bars: Dictionary = {}    # id -> HealthBar, purple, for drugged wild ones
var aimed: int = 0                 # the creature under the crosshair
var effects: BossEffects
var acting: Dictionary = {}        # id -> the state shown instead of the real one, during a scene

## The body and way of moving of each creature: "rig" in creatures.json, or else its own name.
## A rig is a BoneRig with setup(id), animate(delta, speed, state) and flinch().
const RIGS: Dictionary = {"raptor": preload("res://world/raptor_rig.gd"), "suchomimus": preload("res://world/suchomimus_rig.gd"), "tenontosaurus": preload("res://world/tenontosaurus_rig.gd"), "borealopelta": preload("res://world/borealopelta_rig.gd"), "sauroposeidon": preload("res://world/sauroposeidon_rig.gd"), "ouranosaurus": preload("res://world/ouranosaurus_rig.gd")}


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
	creatures.session.tames.owned.connect(_dress)
	creatures.hit.connect(func(id: int) -> void:
		if rigs.has(id):
			rigs[id].flinch())
	for id: int in creatures.beasts:
		_add(id)


func rig_of(kind: String) -> GDScript:
	return RIGS.get(str(creatures.kinds[kind].get("rig", kind)))


func _exit_tree() -> void:
	BoneRig.clear()
	Saddle.clear()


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
	var sleep_bar: HealthBar = HealthBar.new(true)
	sleep_bar.position = bar.position
	rig.add_child(sleep_bar)
	sleep_bars[id] = sleep_bar
	if rig.has_signal("stepped"):
		# Your own giant should not shake the picture all day.
		rig.connect("stepped", func(strength: float) -> void: effects.step(rig.global_position, strength * (0.25 if b.owner != 0 else 1.0)))
	_dress(id)


## Tames carry the name of their owner, and a saddle if they have one.
func _dress(id: int) -> void:
	var b: Creatures.Beast = creatures.beasts.get(id)
	if b == null or b.owner == 0 or not rigs.has(id):
		return
	var rig: BoneRig = rigs[id]
	if not rig.has_node("Tag"):
		var tag: Label3D = Label3D.new()
		tag.name = "Tag"
		tag.text = b.tag
		tag.position.y = bars[id].position.y + 0.3
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size = 0.0028
		tag.visibility_range_begin = 4.0  # up close it would fill the screen
		tag.outline_size = 10
		tag.modulate = Color("b8f0c0")
		tag.visibility_range_end = 25.0
		rig.add_child(tag)
	if b.saddle:
		Saddle.put_on(rig, creatures.kinds[b.kind].get("saddle", {}))


func _remove(id: int) -> void:
	if rigs.has(id):
		rigs[id].queue_free()
		rigs.erase(id)
		_followers.erase(id)
		bars.erase(id)
		sleep_bars.erase(id)


func _goal(b: Creatures.Beast) -> Transform3D:
	var up: Vector3 = creatures.session.world.up_at(b.pos)
	return Transform3D(Basis.looking_at(b.dir - up * b.dir.dot(up), up), b.pos)


func _process(delta: float) -> void:
	if creatures == null or creatures.frozen:
		return
	for id: int in rigs:
		var b: Creatures.Beast = creatures.beasts[id]
		var rig: BoneRig = rigs[id]
		var big: bool = b.owner == 0 and creatures.kinds[b.kind].has("attacks")  # a boss has its bar at the top of the screen
		var drugged: bool = b.torpor > 0.0 and b.owner == 0 and b.state != Creatures.DEAD
		if drugged and not multiplayer.is_server():
			creatures.session.tames.wear_off(b, delta)
		sleep_bars[id].visible = drugged and not big
		if drugged:
			sleep_bars[id].show_health(b.torpor / creatures.session.tames.need(b, "torpor"))
		# Shown once it is hurt or drugged, or when you aim at it.
		bars[id].visible = not big and b.state != Creatures.DEAD and (b.health < b.max_health - 0.5 or id == aimed or drugged)
		bars[id].show_health(b.health / b.max_health)
		var goal: Transform3D = _goal(b)
		if rig.global_position.distance_to(goal.origin) > (14.0 if creatures.kinds[b.kind].has("attacks") else 8.0):
			_followers[id].jump(rig, goal)
			continue
		_followers[id].move(rig, goal, delta)
		if b.owner != 0 and "warming" in rig:
			# The climate sail glows a little while it warms or cools its surroundings.
			var skill: Dictionary = creatures.kinds[b.kind].get("ability", {})
			var air: float = creatures.session.world.temperature(b.pos)
			rig.set("warming", move_toward(float(rig.get("warming")), float(air < float(skill.get("low", -INF))) - float(air > float(skill.get("high", INF))), delta * 0.5))
		# Asleep it lies on its side.
		rig.animate(delta, _followers[id].speed, Creatures.DEAD if b.state == Creatures.ASLEEP else int(acting.get(id, b.state)))
