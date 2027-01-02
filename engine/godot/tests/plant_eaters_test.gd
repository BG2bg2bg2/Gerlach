extends SceneTree
## The life of a Tenontosaurus herd with pretend players and real hunters, without graphics and faster than real time.
## usage: godot --headless --path engine/godot -s tests/plant_eaters_test.gd

const DT: float = 0.05
const KIND: String = "tenontosaurus"

var s: Session
var h: Creatures
var w: PlanetWorld
var bad: int = 0
var cost: Dictionary = {}              # state -> microseconds
var count: Dictionary = {}


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _initialize() -> void:
	await process_frame
	var main: Node = Node.new()
	main.name = "Main"
	root.add_child(main)
	s = Session.new()
	s.name = "Session"
	main.add_child(s)
	await process_frame
	s.start_solo("round", 7)
	await create_timer(0.5).timeout
	h = s.creatures
	w = s.world
	h.set_process(false)
	s.life.set_process(false)
	var places: Array = [Vector3(0, 1, 0.1), Vector3(1, 0, 0.2), Vector3(-1, -1, 1)]
	for i: int in places.size():
		_calm(places[i], i)
	for i: int in 2:
		_people(places[i], i)
	_hunters(places)
	_appear()
	print("  thinking, microseconds: standing %d, walking %d, running %d" % [cost.get(0, 0) / maxi(1, count.get(0, 0)), cost.get(1, 0) / maxi(1, count.get(1, 0)), cost.get(6, 0) / maxi(1, count.get(6, 0))])
	print("PLANT EATERS %s" % ("ALL GOOD" if bad == 0 else "PROBLEMS"))
	quit(bad)


func _clear() -> void:
	for id: int in h.beasts.keys():
		h._leave.rpc(id)
	h.herds.all.clear()


func _herd(way: Vector3) -> Array:
	_clear()
	var at: Vector3 = w.find_spawn(way)
	h._start = at + w.up_at(at) * 5000.0
	h._rng.seed = 11
	s.flags[1] = 0
	s.life.players[1].stats.health = 100.0
	s.life.players[1].alive = true
	var number: int = h.herds.call_herd(KIND, at)
	return h.herds.members(number)


func _player(at: Vector3, flags: int = 0) -> void:
	var up: Vector3 = w.up_at(at)
	s.poses[1] = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), w.surface_near(at) + up * 0.9)
	s.flags[1] = flags


func _run(seconds: float, each: Callable = Callable()) -> void:
	for tick: int in int(seconds / DT):
		h.herds.tick(DT)
		for b: Creatures.Beast in h.beasts.values():
			var t: int = Time.get_ticks_usec()
			h._think(b, DT)
			if b.herd != 0:
				cost[b.state] = cost.get(b.state, 0) + Time.get_ticks_usec() - t
				count[b.state] = count.get(b.state, 0) + 1
		if each.is_valid():
			each.call()


func _nearest(them: Array, at: Vector3) -> float:
	return them.map(func(b: Creatures.Beast) -> float: return b.pos.distance_to(at)).min()


## Nobody near: they graze, stay together and do not get stuck in the ground.
func _calm(way: Vector3, n: int) -> void:
	var them: Array = _herd(way)
	var grown: int = them.filter(func(b: Creatures.Beast) -> bool: return b.size >= 1.0).size()
	_player(them[0].pos + them[0].dir * 70.0, Player.FLAG_LIE)
	var c: Dictionary = {"buried": 0, "wet": 0, "still": 0, "all": 0, "far": 0.0, "walked": 0.0}
	var was: Dictionary = {}
	_run(120.0, func() -> void:
		var middle: Vector3 = h.herds._average(them)
		_player(middle + w.up_at(middle).cross(Vector3(0.3, 0.5, 0.8)).normalized() * 70.0, Player.FLAG_LIE)
		for b: Creatures.Beast in them:
			var up: Vector3 = w.up_at(b.pos)
			c.buried += int(w.tool.get_voxel_f_interpolated(b.pos + up * 0.9) < 0.0)
			c.wet += int(w.is_water(b.pos + up * 0.9))
			c.still += int(b.state == Creatures.IDLE)
			c.all += 1
			c.far = maxf(c.far, b.pos.distance_to(middle))
			c.walked += b.pos.distance_to(was.get(b.id, b.pos))
			was[b.id] = b.pos)
	var eats: float = float(c.still) / c.all
	ok(grown >= 2 and them.size() >= 3 and c.buried <= 10 and c.wet == 0 and eats > 0.35 and eats < 0.9 and c.far < 50.0 and c.walked / them.size() > 15.0,
		"place %d: %d grown, %d young; %d%% of the time eating, each walked %.0f m, at most %.0f m from the middle, %d in the ground, %d in the water" % [n, grown, them.size() - grown, eats * 100.0, c.walked / them.size(), c.far, c.buried, c.wet])


func _people(way: Vector3, n: int) -> void:
	# Crouching, you can come close
	var them: Array = _herd(way)
	_player(them[0].pos + w.up_at(them[0].pos).cross(them[0].dir) * 60.0)
	_run(2.0)
	var b: Creatures.Beast = them[0]
	var number: int = b.herd
	var near: Callable = func(far: float, flags: int) -> void:
		var closest: Creatures.Beast = them[0]
		var out: Vector3 = (closest.pos - h.herds._average(them)).normalized()
		_player(closest.pos + (out if out.length() > 0.5 else closest.dir) * far, flags)
	near.call(7.0, Player.FLAG_CROUCH)
	_run(1.0)
	var calm: bool = h.herds.all[number].run_s <= 0.0
	# Standing up, they run, all of them
	near.call(7.0, 0)
	var at: Vector3 = s.poses[1].origin
	_run(1.0)
	var run: bool = h.herds.all[number].run_s > 0.0 and them.all(func(o: Creatures.Beast) -> bool: return o.state in [Creatures.FLEE, Creatures.WINDUP, Creatures.FLINCH])
	_run(7.0)
	var away: float = _nearest(them, at)
	var apart: float = them.map(func(o: Creatures.Beast) -> float: return o.pos.distance_to(h.herds._average(them))).max()
	ok(calm and run and away > 18.0 and apart < 45.0, "place %d: crouching at 7 m they stay %s, standing they all run %s, after 8 s the nearest is %.0f m away, the herd is %.0f m wide" % [n, calm, run, away, apart * 2.0])
	# Whoever follows right behind a grown one gets the tail
	var whips: int = h.herds.whips
	s.life.players[1].stats.health = 100.0
	h.hurt_beast(b, 20.0, 1)
	_run(6.0, func() -> void: _player(b.pos - b.dir * 2.6))
	var hit: float = 100.0 - float(s.life.players[1].stats.health)
	ok(h.herds.whips > whips and hit >= 18.0 and hit <= 54.0, "place %d: right behind it for 6 s, the tail swings %d times and costs %.0f health" % [n, h.herds.whips - whips, hit])
	# Keeping away costs nothing
	s.life.players[1].stats.health = 100.0
	h.hurt_beast(b, 20.0, 1)
	_run(6.0, func() -> void: _player(b.pos - b.dir * 7.0))
	ok(float(s.life.players[1].stats.health) >= 99.9, "place %d: 7 m behind it nothing happens to you" % n)
	# Killing one: the others run, the body can be gathered, a young one gives less
	h.hurt_beast(b, 9999.0, 1)
	var old: Dictionary = h.gather(b.id, b.pos)
	var young: Array = them.filter(func(o: Creatures.Beast) -> bool: return o.size < 1.0)
	var less: Dictionary = {}
	if not young.is_empty():
		h.hurt_beast(young[0], 9999.0, 1)
		less = h.gather(young[0].id, young[0].pos)
	ok(old.raw_meat == 14 and (young.is_empty() or (less.raw_meat == 4 and less.hide == 3)) and h.herds.all[number].run_s > 5.0, "place %d: a grown one gives %s, a young one %s" % [n, old, less])


## Deinonychus hunts the young. Sometimes it eats, sometimes the tails win.
func _hunters(places: Array) -> void:
	var ate: int = 0
	var hurt: int = 0
	var gave_up: int = 0
	var chased: int = 0
	var wrong: int = 0
	var tries: int = 16
	for i: int in tries:
		var them: Array = _herd(places[i % places.size()])
		h._rng.seed = 100 + i
		var middle: Vector3 = h.herds._average(them)
		var side: Vector3 = w.up_at(middle).cross(Vector3(0.3, 0.5, 0.8)).normalized().rotated(w.up_at(middle), i * 1.3)
		_player(middle + side * 75.0, Player.FLAG_LIE)
		var hunters: Array = []
		for k: int in 1 + i % 2:
			var spot: Vector3 = w.ground_under(w.surface_near(middle - side.rotated(w.up_at(middle), k * 0.15) * 33.0), 2.0, 4.0)
			if spot.is_finite():
				hunters.append(h.beasts[h.spawn("raptor", spot)])
		var c: Dictionary = {"chased": false}
		_run(50.0, func() -> void:
			var now: Vector3 = h.herds._average(them)
			_player(now + side * 75.0, Player.FLAG_LIE)
			for o: Creatures.Beast in hunters:
				c.chased = c.chased or o.prey != 0)
		chased += int(c.chased)
		var dead: Array = them.filter(func(o: Creatures.Beast) -> bool: return o.state == Creatures.DEAD)
		wrong += dead.filter(func(o: Creatures.Beast) -> bool: return o.size >= 1.0).size()
		ate += int(not dead.is_empty())
		hurt += int(hunters.any(func(o: Creatures.Beast) -> bool: return o.state == Creatures.DEAD or o.max_health - o.health > 20.0 or o.full_s > 0.0 and dead.is_empty()))
		gave_up += int(hunters.all(func(o: Creatures.Beast) -> bool: return o.prey == 0))
	ok(chased > tries * 0.6 and ate >= 2 and ate <= tries * 0.8 and wrong == 0, "%d hunts: %d began, %d ended with a meal, %d were fought off or given up, %d grown ones died, all over in %d" % [tries, chased, ate, hurt, wrong, gave_up])


## They come by themselves, not on the starting beach, and not without end.
func _appear() -> void:
	_clear()
	h._start = w.find_spawn()
	var found: int = 0
	var close: float = INF
	for i: int in 40:
		var at: Vector3 = w.find_spawn(Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 0.9 + 1.0)))
		_clear()
		_player(at)
		h._populate()
		var them: Array = h.beasts.values().filter(func(b: Creatures.Beast) -> bool: return b.herd != 0 and b.kind == KIND)
		found += int(them.size() >= 3)
		for b: Creatures.Beast in them:
			close = minf(close, b.pos.distance_to(h._start))
		for k: int in 5:
			h._populate()
		for kind: String in h.kinds:
			if h.herds.all.values().filter(func(o: HerdMind.Herd) -> bool: return o.kind == kind).size() > 1:
				ok(false, "one player gets only one herd of each kind")
	ok(found >= 24 and close > 25.0, "a herd appears near %d of 40 places, never closer than %.0f m to the start" % [found, close])
