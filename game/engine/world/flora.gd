class_name Flora extends Node3D
## Everything you can gather: palms, trees, bushes, boulders and loose stones.
## Where they stand comes from the seed; only what was changed is saved.

const BACK_AFTER := 600.0 ## seconds until a gathered thing grows back

var game: Game
var kinds: Array[String] = []
var spots: Array[Vector3] = []
var hits: Array[int] = []
var bodies: Array[StaticBody3D] = []
var gone := {} ## index -> seconds left (-1 = never, the ground under it was dug away)

func setup(g: Game) -> void:
	game = g
	var rng := RandomNumberGenerator.new()
	rng.seed = g.island.world_seed + 99
	var want := {"palm": 110, "tree": 420, "bush": 300, "boulder": 130, "pebble": 260}
	var grid := {}
	for kind: String in want:
		var n := 0
		for tries in 14000:
			if n >= want[kind]:
				break
			var p := g.island.on(rng.randf_range(-430, 430), rng.randf_range(-430, 430))
			var steep := g.island.steep(p.x, p.z)
			var ok := false
			match kind:
				"palm": ok = p.y > 1.8 and p.y < 5.5 and steep < 0.5
				"tree": ok = p.y > 6.0 and p.y < 44.0 and steep < 0.65
				"bush": ok = p.y > 2.6 and p.y < 40.0 and steep < 0.7
				"boulder": ok = p.y > 1.5 and p.y < 70.0 and (p.y > 20.0 or rng.randf() < 0.35)
				"pebble": ok = p.y > 0.4 and p.y < 30.0 and (p.y < 4.0 or rng.randf() < 0.2)
			var cell := Vector2i(floori(p.x / 3.0), floori(p.z / 3.0))
			if not ok or grid.has(cell) or p.distance_to(g.spawn_at) < 4.0:
				continue
			grid[cell] = true
			_add(kind, p, rng)
			n += 1

func _add(kind: String, p: Vector3, rng: RandomNumberGenerator) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	b.position = p
	b.rotation.y = rng.randf() * TAU
	var size := rng.randf_range(0.8, 1.3)
	var m := MeshInstance3D.new()
	m.mesh = Models.plant(kind)
	m.scale = Vector3.ONE * size
	m.set_meta("size", m.scale)
	var small := kind == "bush" or kind == "pebble"
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if kind == "pebble" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	b.add_child(m)
	var c := CollisionShape3D.new()
	if kind == "boulder":
		var s := SphereShape3D.new()
		s.radius = 1.05 * size
		c.shape = s
		c.position.y = 0.3 * size
	elif small:
		var s := SphereShape3D.new()
		s.radius = 0.55 if kind == "bush" else 0.35
		c.shape = s
		c.position.y = 0.3
		b.collision_layer = 32 # you can touch it but walk through it
	else:
		var s := CylinderShape3D.new()
		s.radius = float(Db.nodes[kind].radius) * size
		s.height = 5.0
		c.shape = s
		c.position.y = 2.2
	b.add_child(c)
	b.set_meta("flora", kinds.size())
	add_child(b)
	kinds.append(kind)
	spots.append(p)
	hits.append(int(Db.nodes[kind].hits))
	bodies.append(b)

## How far plants are drawn: 1 = normal.
func see(k: float) -> void:
	for i in bodies.size():
		var small := kinds[i] == "bush" or kinds[i] == "pebble"
		bodies[i].get_child(0).visibility_range_end = (110.0 if small else 420.0) * k

## One hit with bare hands or a tool. Gives what comes off into the bag.
func gather(i: int, tool: Dictionary, bag: Bag) -> bool:
	if gone.has(i):
		return false
	var info: Dictionary = Db.nodes[kinds[i]]
	if info.get("needs_pick", false) and not tool.get("hard", false):
		game.say("Too hard for that. A Stone Pick breaks it.")
		return false
	for id: String in info.gives:
		game.gain(bag, id, int(info.gives[id]) * int(tool.get("gather", 1)))
	hits[i] -= 1
	var m: Node3D = bodies[i].get_child(0) # shake the picture only: physics shapes must not be squashed
	var size: Vector3 = m.get_meta("size")
	var tw := m.create_tween()
	tw.tween_property(m, "scale", size * Vector3(1.05, 0.95, 1.05), 0.05)
	tw.tween_property(m, "scale", size, 0.1)
	if hits[i] <= 0:
		_hide(i, BACK_AFTER)
	return true

func _hide(i: int, seconds: float) -> void:
	gone[i] = seconds
	bodies[i].visible = false
	bodies[i].process_mode = Node.PROCESS_MODE_DISABLED

func _show(i: int) -> void:
	gone.erase(i)
	hits[i] = int(Db.nodes[kinds[i]].hits)
	bodies[i].visible = true
	bodies[i].process_mode = Node.PROCESS_MODE_INHERIT

## The ground under it was dug away: it falls apart and you keep the pieces.
func loosen(at: Vector3, radius: float, bag: Bag) -> void:
	for i in spots.size():
		if spots[i].distance_to(at) < radius + 0.35 and gone.get(i, 0.0) >= 0.0:
			if not gone.has(i):
				for id: String in Db.nodes[kinds[i]].gives:
					game.gain(bag, id, int(Db.nodes[kinds[i]].gives[id]))
			_hide(i, -1.0)

func tick(dt: float) -> void:
	for i: int in gone.keys():
		if gone[i] >= 0.0:
			gone[i] -= dt
			if gone[i] <= 0.0:
				if game.player.position.distance_to(spots[i]) > 25.0:
					_show(i)
				else:
					gone[i] = 5.0

func save() -> Dictionary:
	var h := {}
	for i in hits.size():
		if not gone.has(i) and hits[i] != int(Db.nodes[kinds[i]].hits):
			h[str(i)] = hits[i]
	var g := {}
	for i: int in gone:
		g[str(i)] = gone[i]
	return {"gone": g, "hits": h}

func restore(d: Dictionary) -> void:
	for k: String in d.get("gone", {}):
		_hide(int(k), float(d.gone[k]))
	for k: String in d.get("hits", {}):
		hits[int(k)] = int(d.hits[k])
