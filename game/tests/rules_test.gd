extends SceneTree
## Rule tests without graphics:
## godot --headless --path game --script res://tests/rules_test.gd

var bad := 0
var good := 0

func check(what: String, ok: bool) -> void:
	if ok:
		good += 1
	else:
		bad += 1
		printerr("FAIL ", what)

func _init() -> void:
	Db.load_all()
	var spec: Dictionary = Db.read("res://spec/cases.json")
	for c: Dictionary in spec.crafting:
		var b := Bag.new(c.bag)
		check("craft %s" % c, b.craft(Db.recipes[c.make], c.make) == c.ok)
		check("left %s got %s" % [c.left, b.items], _same(b.items, c.left))
	for c: Dictionary in spec.ground:
		check("ground %s" % c, Ground.kind(c.surface, c.depth, c.get("vein", 0.0)) == c.is)
	for c: Dictionary in spec.vitals:
		var v := Vitals.new()
		for k: String in c.get("start", {}):
			v.set(k, float(c.start[k]))
		for i in int(c.seconds * 60):
			v.tick(1.0 / 60.0, c.air, c.get("fire", false), false)
		for k: String in c.expect:
			check("%s: %s should be %s, is %s" % [c.why, k, c.expect[k], v.get(k)], absf(v.get(k) - c.expect[k]) < 0.05)
	for c: Dictionary in spec.climate:
		check("%s: air %.2f" % [c.why, Climate.air(c.clock, c.height)], absf(Climate.air(c.clock, c.height) - c.air) < 0.05)
		check("%s: night or day" % c.why, Climate.night(c.clock) == c.night)
	for c: Dictionary in spec.sleep:
		var v := Vitals.new()
		for k: String in c.start:
			v.set(k, float(c.start[k]))
		v.sleep(Climate.until_morning(c.clock))
		for k: String in c.expect:
			check("sleep: %s should be %s, is %s" % [k, c.expect[k], v.get(k)], absf(v.get(k) - c.expect[k]) < 0.05)
	for c: Dictionary in spec.dig_gives:
		check("dig %s gives %d" % [c.radius, Ground.gives(c.radius)], Ground.gives(c.radius) == int(c.pieces))
	_bag()
	_eating()
	_data()
	_island()
	_shapes()
	print("RULES: %d passed, %d failed" % [good, bad])
	quit(1 if bad else 0)

func _same(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k: String in a:
		if int(a[k]) != int(b.get(k, -1)):
			return false
	return true

func _bag() -> void:
	var b := Bag.new()
	b.add("wood", 3)
	check("cannot take more than you have", not b.take("wood", 4) and b.count("wood") == 3)
	check("taking the last one empties the slot", b.take("wood", 3) and not b.items.has("wood"))
	b.add("wood", 2)
	var c := Bag.new()
	b.pour_into(c)
	check("a dropped bag moves everything, nothing doubled", b.items.is_empty() and c.count("wood") == 2)

func _eating() -> void:
	var v := Vitals.new()
	v.food = 50.0
	v.health = 50.0
	v.eat(Db.items.cooked_meat)
	check("cooked meat feeds and heals", v.food == 88.0 and v.health == 58.0)
	v.eat(Db.items.raw_meat)
	check("raw meat hurts", v.health == 52.0)
	v.eat(Db.items.cooked_meat)
	check("food stops at 100", v.food == 100.0)
	v.hurt(500.0)
	check("health stops at 0", v.health == 0.0 and v.dead())

func _data() -> void:
	var reach := {}
	for n: Dictionary in Db.nodes.values():
		if not n.get("needs_pick", false):
			reach.merge(n.gives)
	for r: String in Db.recipes:
		check("%s has a description" % r, Db.items[r].about.length() > 20)
		for part: String in Db.recipes[r]:
			check("%s for %s can be found with bare hands" % [part, r], reach.has(part))
	for g: Dictionary in Db.goals:
		check("goal %s is explained" % g.id, g.name.length() > 5 and g.how.length() > 10)
	for c: Dictionary in Db.creatures.values():
		for d: String in c.drops:
			check("%s exists" % d, Db.items.has(d))

func _island() -> void:
	var a := Island.new(7)
	var b := Island.new(7)
	var c := Island.new(8)
	check("same seed, same island", a.heights == b.heights)
	check("other seed, other island", a.heights != c.heights)
	for s in [1, 7, 8, 42, 2026]:
		var i := Island.new(s)
		var p := i.spawn()
		check("seed %d: you wake on a dry beach (%s)" % [s, p], p.y > 0.8 and p.y < 3.0)
		check("seed %d: sea all round" % s, i.height(-380, 0) < -3 and i.height(380, 0) < -3 and i.height(0, 380) < -3 and i.height(0, -380) < -3)
		check("seed %d: a real mountain (%.0f m)" % [s, i.top], i.top > 45.0 and i.top < 110.0)

func _shapes() -> void:
	for id: String in Db.items:
		_solid(id, Models.item(id))
	for id: String in Db.nodes:
		_solid(id, Models.plant(id))

## Closed shapes must not be inside out.
func _solid(id: String, m: ArrayMesh) -> void:
	check("%s has a shape" % id, m != null and m.get_surface_count() > 0)
	if m == null or m.get_surface_count() == 0:
		return
	var f := m.get_faces()
	var vol := 0.0
	for i in range(0, f.size(), 3):
		vol += f[i].dot(f[i + 2].cross(f[i + 1])) / 6.0
	check("%s is not inside out (%f)" % [id, vol], vol > 0.0)
