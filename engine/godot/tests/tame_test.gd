extends SceneTree
## Taming every creature in both ways, and never losing a tame. Without graphics and faster than real time.
## usage: godot --headless --path engine/godot -s tests/tame_test.gd

const DT: float = 0.05

var s: Session
var c: Creatures
var t: Tames
var w: PlanetWorld
var bad: int = 0
var said: Array = []
var home: Vector3
var crack: Array = []                # a walk from home over a long, narrow cave mouth


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _open(save: Dictionary = {}) -> void:
	var main: Node = Node.new()
	main.name = "Main"
	root.add_child(main)
	s = Session.new()
	s.name = "Session"
	s.my_token = "tame-test"
	main.add_child(s)
	await process_frame
	s.start_solo("round", 7, save)
	await create_timer(0.3).timeout
	c = s.creatures
	t = s.tames
	w = s.world
	for n: Node in [c, t, s.life, s.drops]:
		n.set_process(false)
	s.refused.connect(func(r: String) -> void: said.append(r))


func _initialize() -> void:
	await process_frame
	await _open()
	home = w.find_spawn()
	_stand(home)
	for kind: String in c.kinds:
		_easy(kind)
		_hard(kind)
	_defaults()
	_food()
	_pack()
	_routes()
	_helping()
	# Flankers wait for a miss (tests/abilities_test.gd). Here the player never dodges, and it is about finding the way, so without abilities.
	var skill: Dictionary = c.kinds.raptor.ability
	c.kinds.raptor.erase("ability")
	_boss_hits()
	_reach_it()
	c.kinds.raptor["ability"] = skill
	await _again()
	print("TAMING %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)


func _stand(at: Vector3, flags: int = 0) -> void:
	var up: Vector3 = w.up_at(at)
	s.poses[1] = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), at + up * 0.9)
	s.flags[1] = flags


func _fresh(items: Dictionary, tames: bool = true) -> void:
	for id: int in c.beasts.keys():
		c._leave.rpc(id)
	c.herds.all.clear()
	said.clear()
	var p: Dictionary = s.life.players[1]
	p.alive = true
	p.stats = SurvivalRules.fresh(s.life.cfg)
	p.items = items.duplicate()
	s.life._give_kit(1)
	if tames:
		p.tames = []


func _hold(item: String) -> void:
	s.life.players[1].bar = [item, "", "", "", "", "", "", ""]
	s.life.players[1].slot = 0


func _run(seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds / DT):
		c.herds.tick(DT)
		for b: Creatures.Beast in c.beasts.values():
			c._think(b, DT)
		if each.is_valid():
			each.call()


func _place(kind: String) -> Vector3:
	# A boss lives at the center of the Earth, the others on land
	return w.lair.on_land(Vector3.UP) if c.kinds[kind].has("attacks") else home


func _food_of(kind: String) -> String:
	return "berry" if str(t.rules(kind).diet) == "plants" else "raw_meat"


## Real darts through the air, then feeding.
func _easy(kind: String) -> void:
	_fresh({"tranq_dart": 60, "berry": 50, "raw_meat": 50})
	var at: Vector3 = _place(kind)
	_stand(at)
	var b: Creatures.Beast = c.beasts[c.spawn(kind, w.ground_under(w.surface_near(at + s.poses[1].basis.z * -7.0) if not w.in_lair(at) else w.lair.on_land((at - s.poses[1].basis.z * 7.0).normalized()), 2.0, 6.0))]
	_hold("tranq_dart")
	var thrown: int = 0
	while b.state != Creatures.ASLEEP and thrown < 50:
		thrown += 1
		c._last_attack.clear()
		var eye: Vector3 = s.poses[1].origin + s.poses[1].basis.y * 0.6
		var goal: Vector3 = c.part_places(b)[0][0]
		s.drops.ask_throw(eye, goal - eye + w.up_at(eye) * 0.35, 1.0)
		for i: int in 60:
			s.drops._process(1.0 / 60.0)
	var wanted: int = ceili(float(t.need(b, "torpor")) / 40.0)
	ok(b.state == Creatures.ASLEEP and thrown <= wanted + 2 and b.health > b.max_health * 0.9, "%s sleeps after %d darts, %.0f%% healthy" % [kind, thrown, 100.0 * b.health / b.max_health])
	_run(5.0)
	ok(b.state == Creatures.ASLEEP, "%s stays asleep" % kind)
	_stand(b.pos + b.dir * 2.0)
	var food: String = _food_of(kind)
	var had: int = s.life.players[1].items[food]
	for i: int in t.need(b, "food"):
		b.fed_at = 0
		s.life.ask("feed", b.id)
	ok(b.owner == 1 and b.state != Creatures.ASLEEP and t.mine.size() == 1 and had - int(s.life.players[1].items.get(food, 0)) == t.need(b, "food"), "%s is tame after %d x %s" % [kind, t.need(b, "food"), food])
	if c.kinds[kind].has("attacks"):
		ok(c.the_boss() == null and c.boss_back_s > 0.0 and c.boss_beaten == 1, "a tamed boss counts as beaten and will return")
		c.boss_back_s = 0.0
	# Its body dies, and it is in the inventory at once
	c.hurt_beast(b, 99999.0, 0, b.pos)
	ok(b.state == Creatures.DEAD and not t.mine[0].out and c.gather(b.id, b.pos).is_empty(), "%s fell and is in the inventory again, its body cannot be gathered" % kind)
	s.life.ask("summon", int(t.mine[0].id))
	var again: Creatures.Beast = t.body_of(1, int(t.mine[0].id))
	ok(again != null and again.health >= again.max_health and again.pos.distance_to(s.poses[1].origin) < 15.0, "%s comes back healthy" % kind)
	s.life.ask("summon", int(t.mine[0].id))
	ok(t.bodies(1).size() == 1, "%s cannot be summoned twice" % kind)


func _hard(kind: String) -> void:
	var food: String = _food_of(kind)
	_fresh({food: 50, "spear": 1})
	var at: Vector3 = _place(kind)
	_stand(at)
	var b: Creatures.Beast = c.beasts[c.spawn(kind, at)]
	_hold("spear")
	s.life.ask("feed", b.id)
	ok(b.trust == 0 and said == ["no_food"], "%s awake eats only from your hand" % kind)
	_hold(food)
	s.life.ask("feed", b.id)
	s.life.ask("feed", b.id)
	ok(b.trust == 1, "%s does not eat twice at once" % kind)
	c.hurt_beast(b, 5.0, 1)
	ok(b.trust == 0, "%s loses its trust when hurt" % kind)
	var need: int = t.need(b, "trust")
	for i: int in need:
		b.fed_at = 0
		s.life.ask("feed", b.id)
	ok(b.owner == 1 and is_equal_approx(b.max_health, float(c.kinds[kind].tame.get("health", c.kinds[kind].health)) * 1.25), "%s trusts you after %d meals and is stronger, %.0f health" % [kind, need, b.max_health])
	c.boss_back_s = 0.0


## Also a creature whose numbers say nothing about taming, for example one that Brett adds later.
func _defaults() -> void:
	_fresh({"berry": 50})
	var old: Dictionary = c.kinds.raptor
	c.kinds["raptor"] = old.duplicate(true)
	c.kinds.raptor.erase("tame")
	_stand(home)
	var b: Creatures.Beast = c.beasts[c.spawn("raptor", home)]
	t.drug(b, 500.0)
	for i: int in t.need(b, "food"):
		b.fed_at = 0
		s.life.ask("feed", b.id)
	ok(b.owner == 1, "a creature without taming numbers can be tamed too")
	c.kinds["raptor"] = old


func _food() -> void:
	_fresh({"berry": 50})
	_stand(home)
	var b: Creatures.Beast = c.beasts[c.spawn("raptor", home)]
	t.drug(b, 500.0)
	s.life.ask("feed", b.id)
	ok(b.fed == 0 and said == ["no_food"], "a meat-eater refuses berries")
	s.life.players[1].items["raw_meat"] = 5
	_stand(home + w.up_at(home).cross(Vector3.RIGHT).normalized() * 12.0)
	s.life.ask("feed", b.id)
	ok(b.fed == 0, "feeding does not work from far away")
	_stand(home)
	s.life.ask("feed", b.id)
	_run(float(t.rules("raptor").sleep_s) + 2.0)
	ok(b.fed == 1 and b.state != Creatures.ASLEEP and b.owner == 0, "left alone it wakes up, and remembers the meal")
	# Young ones need half
	var y: Creatures.Beast = c.beasts[c.spawn("tenontosaurus", home, 0.5)]
	ok(t.need(y, "torpor") == 80 and t.need(y, "food") == 4, "a young one needs half")


## Ten of them: saddles, following, and the death of their owner.
func _pack() -> void:
	_fresh({"saddle": 9, "raw_meat": 50})
	_stand(home)
	for i: int in 10:
		var b: Creatures.Beast = c.beasts[c.spawn("raptor", home)]
		t.give(b, 1, 0.0)
	s.life.ask("call_back_all")
	ok(c.beasts.is_empty() and t.mine.size() == 10, "all ten are in the inventory")
	s.life.ask("summon_all")
	var all: Array = t.bodies(1)
	var nearest: float = INF
	for a: Creatures.Beast in all:
		for b: Creatures.Beast in all:
			if a != b:
				nearest = minf(nearest, a.pos.distance_to(b.pos))
	ok(all.size() == 10 and nearest > 1.0, "all ten step out, at least %.1f m apart" % nearest)
	for line: Dictionary in t.mine.duplicate():
		s.life.ask("saddle", int(line.id))
	ok(t.mine.filter(func(l: Dictionary) -> bool: return l.saddle).size() == 9 and said == ["no_saddle"] and not s.life.players[1].items.has("saddle"), "nine saddles for nine raptors, the tenth has none")
	# They walk along
	var up: Vector3 = w.up_at(home)
	var way: Vector3 = up.cross(Vector3.RIGHT).normalized()
	var best: Vector3 = way
	var most: float = -INF
	for i: int in 16:
		var d: Vector3 = way.rotated(up, i * TAU / 16.0)
		var low: float = [20.0, 50.0, 90.0].map(func(f: float) -> float: return w.natural_height(home + d * f)).min()
		if low > most:
			most = low
			best = d
	crack = [home, best, 17.0]
	var far: Array = [0.0]
	_run(15.0, func() -> void:
		far[0] += 5.0 * DT
		_stand(w.surface_near(home + best * far[0])))
	_run(3.0)
	var away: float = all.map(func(b: Creatures.Beast) -> float: return b.pos.distance_to(s.poses[1].origin)).max()
	ok(away < 20.0 and all.all(func(b: Creatures.Beast) -> bool: return b.state == Creatures.IDLE or b.pos.distance_to(s.poses[1].origin) < 20.0), "after a walk of 75 m the last one is %.0f m away" % away)
	# To the other side of the planet
	_stand(w.find_spawn(Vector3(0.1, -1, 0.3)))
	_run(2.0)
	away = all.map(func(b: Creatures.Beast) -> float: return b.pos.distance_to(s.poses[1].origin)).max()
	ok(away < 60.0, "on the other side of the planet they are there too, %.0f m" % away)
	var hp: float = all[0].health
	c.hurt_beast(all[0], 50.0, 1)
	ok(all[0].health == hp, "players cannot hurt tames")
	s.life._die(1, "fall")
	ok(t.bodies(1).is_empty() and t.mine.size() == 10 and t.mine.all(func(l: Dictionary) -> bool: return not l.out), "when you die, all ten are in the inventory")
	s.life.ask("wake")
	s.life.ask("summon_all")
	ok(t.bodies(1).size() == 10 and t.bodies(1).filter(func(b: Creatures.Beast) -> bool: return b.saddle).size() == 9, "and come out again with their saddles")


## Walking and running through all kinds of land, with fixed seeds: nobody may be left behind.
## The owner goes in a straight line over everything, also over cave mouths, so this is harder than real play.
## The last route crosses a cave mouth too long to walk around in time, so there some have to be brought along.
func _routes() -> void:
	var worst: float = 0.0
	var brought: int = 0
	var seen: int = 0
	var travelled: float = 0.0
	for i: int in 17:
		var line: Array = _route(100 + i, i % 2 == 1) if i < 16 else crack
		c._rng.seed = 100 + i
		_fresh({})
		_stand(line[0])
		var pack: Array = ["raptor", "raptor", "raptor", "raptor", "raptor", "raptor"] + (["tenontosaurus", "suchomimus"] if i % 4 > 1 else ["raptor", "raptor"])
		for kind: String in pack:
			t.give(c.beasts[c.spawn(kind, line[0])], 1, 0.0)
		s.life.ask("call_back_all")
		s.life.ask("summon_all")
		var all: Array = t.bodies(1)
		var speed: float = 9.0 if i % 4 in [1, 2] else 5.0
		var far: Array = [0.0]
		var jumps: Array = [0, 0]
		var was: Dictionary = {}
		var step: Callable = func(moving: bool) -> void:
			for b: Creatures.Beast in all:
				if was.has(b.id) and was[b.id].distance_to(b.pos) > 4.5:
					jumps[0] += 1
					jumps[1] += int(_in_view(b.pos))
				was[b.id] = b.pos
			if moving:
				far[0] += speed * DT
				_stand(w.surface_near(line[0] + line[1] * far[0]))
				_look(line[1])
		_run(15.0, step.bind(true))
		_run(3.0, step.bind(false))
		var away: Array = all.map(func(b: Creatures.Beast) -> float: return b.pos.distance_to(s.poses[1].origin))
		ok(all.size() == pack.size() and away.max() < 20.0, "route %d, %s, %.0f m at %.0f m/s: the last one is %.1f m away, %d brought along" % [i + 1, "%.0f m up and down" % line[2], far[0], speed, away.max(), jumps[0]])
		if i == 16:
			ok(jumps[0] > 0, "those that cannot get across are brought along")
		worst = maxf(worst, away.max())
		brought += jumps[0]
		seen += jumps[1]
		travelled += far[0] * all.size() / 1000.0
	c._rng.randomize()
	ok(seen == 0, "routes: worst distance %.1f m, brought along %d times in %.1f km of walking, %d times in view of the owner" % [worst, brought, travelled, seen])


## A dry line of 140 m somewhere on the planet: [start, direction, how hilly]. Of several, the hilliest or the flattest.
func _route(number: int, hilly: bool) -> Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = number
	var found: Array = []
	while found.size() < 12:
		var up: Vector3 = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var way: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized().rotated(up, rng.randf() * TAU)
		var heights: Array = range(0, 150, 10).map(func(f: int) -> float: return w.natural_height(up * PlanetWorld.ROUND_RADIUS + way * f))
		if heights.min() > 2.5:
			found.append([w.surface_near(up * PlanetWorld.ROUND_RADIUS), way, heights.max() - heights.min()])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return found[0 if hilly else -1]


func _look(way: Vector3) -> void:
	var pose: Transform3D = s.poses[1]
	s.poses[1].basis = Basis.looking_at(way - pose.basis.y * way.dot(pose.basis.y), pose.basis.y)


## Would the owner see something appear here? In first person, and with the camera as far back as it goes.
func _in_view(at: Vector3) -> bool:
	var pose: Transform3D = s.poses[1]
	for back: float in [0.0, Player.FURTHEST]:
		var eye: Vector3 = pose.origin + pose.basis.y * 0.7 + pose.basis.z * back
		var to: Vector3 = at + pose.basis.y - eye
		if (-pose.basis.z).angle_to(to) < deg_to_rad(60.0) and w.clear_line(eye, at + pose.basis.y):
			return true
	return false


## They defend their owner, but leave animals alone that are being put to sleep.
func _helping() -> void:
	_fresh({})
	_stand(home)
	for i: int in 3:
		t.give(c.beasts[c.spawn("raptor", home)], 1, 0.0)
	var wild: Creatures.Beast = c.beasts[c.spawn("raptor", w.surface_near(home + s.poses[1].basis.z * 9.0))]
	t.drug(wild, 30.0)
	wild.target = 1
	c._set_state(wild, Creatures.CHASE)
	wild.torpor = 90.0
	_run(6.0, func() -> void: s.life.players[1].stats.health = 100.0)
	ok(wild.health >= wild.max_health - 0.1, "they leave an animal alone that has been drugged")
	wild.torpor = 0.0
	_run(25.0, func() -> void: s.life.players[1].stats.health = 100.0)
	ok(wild.state == Creatures.DEAD, "three tames beat a wild one that hunts you")
	ok(t.mine.size() == 3, "nobody is lost")


func _boss_hits() -> void:
	_fresh({})
	c._rng.seed = 1  # the same fight every time
	_stand(w.lair.on_land(Vector3.UP))
	for i: int in 3:
		t.give(c.beasts[c.spawn("raptor", w.lair.on_land(Vector3.UP))], 1, 0.0)
	var b: Creatures.Beast = c.beasts[c.spawn("suchomimus", w.lair.on_land((Vector3.UP * w.lair.arrival.length() + Vector3(12, 0, 0)).normalized()))]
	_run(60.0, func() -> void: s.life.players[1].stats.health = 100.0)
	ok(b.health < b.max_health, "tames fight the boss with you, it has %.0f%% left after a minute" % (100.0 * b.health / b.max_health))


## Through a real save file and a new session, as after a restart.
func _again() -> void:
	_fresh({"raw_meat": 3})
	_stand(home)
	for kind: String in ["raptor", "suchomimus", "tenontosaurus"]:
		t.give(c.beasts[c.spawn(kind, home)], 1, 0.25 if kind == "raptor" else 0.0)
	s.life.players[1].tames[0].saddle = true
	s.life.ask("call_back", 3)
	var id: String = WorldSave.create("Tame test", 7)
	s.save_id = id
	s.world_name = "Tame test"
	s.save_now()
	s.get_parent().free()
	await process_frame
	await _open(WorldSave.read(id))
	ok(t.mine.size() == 3 and t.mine[0].saddle and is_equal_approx(t.mine[0].bonus, 0.25), "after a restart all three are in the list, with saddle and bonus")
	_stand(home)
	for i: int in 60:
		t._process(DT)
	var kinds: Array = t.bodies(1).map(func(b: Creatures.Beast) -> String: return b.kind)
	kinds.sort()
	ok(kinds == ["raptor", "suchomimus"], "those that were out step out again: %s" % [kinds])
	WorldSave.delete(id)


## Wherever the boss goes, the tames find a way to it.
func _reach_it() -> void:
	var worst: float = 0.0
	var still: int = 0
	var fell: int = 0
	var kept: bool = true
	for n: int in range(1, 17):
		_fresh({})
		c._rng.seed = n
		_stand(w.lair.on_land(Vector3.UP))
		for i: int in 3:
			t.give(c.beasts[c.spawn("raptor", w.lair.on_land(Vector3.UP))], 1, 0.0)
		var b: Creatures.Beast = c.beasts[c.spawn("suchomimus", w.lair.on_land((Vector3.UP * w.lair.arrival.length() + Vector3(12, 0, 0)).normalized()))]
		_run(60.0, func() -> void: s.life.players[1].stats.health = 100.0)
		worst = maxf(worst, b.health / b.max_health)
		still += int(b.health > b.max_health * 0.95)
		fell += t.mine.filter(func(l: Dictionary) -> bool: return not l.out).size()
		kept = kept and t.mine.size() == 3
	ok(still == 0, "in 16 fights the tames always reach the boss, at most %.0f%% of its health is left" % (100.0 * worst))
	ok(fell >= 16 and kept, "the boss fights back: %d of 48 tames fell, all are still in the list" % fell)
