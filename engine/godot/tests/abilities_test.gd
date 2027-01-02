extends SceneTree
## The abilities of tames, each in a real situation, without graphics and faster than real time. Rules: spec/abilities.md
## usage: godot --headless --path engine/godot -s tests/abilities_test.gd

const DT: float = 0.05

var s: Session
var c: Creatures
var t: Tames
var w: PlanetWorld
var a: Abilities
var bad: int = 0
var home: Vector3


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
	s.my_token = "abilities-test"
	main.add_child(s)
	await process_frame
	s.start_solo("round", 7)
	await create_timer(0.3).timeout
	c = s.creatures
	t = s.tames
	w = s.world
	a = t.abilities
	for n: Node in [c, t, s.life, s.drops]:
		n.set_process(false)
	home = _flat_place()
	_everybody_has_one()
	_taunt()
	_taunt_boss()
	_flank()
	_hold()
	_reflect()
	_beside_the_armor()
	_camp()
	_climate()
	_team()
	print("ABILITIES %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)


## A dry and rather flat place, far from the starting beach.
func _flat_place() -> Vector3:
	var best: Vector3 = w.find_spawn()
	var flat: float = INF
	for i: int in 300:
		var up: Vector3 = Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 0.9 + 1.0)).normalized()
		var at: Vector3 = up * PlanetWorld.ROUND_RADIUS
		var side: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
		var h: Array = range(0, 16).map(func(k: int) -> float: return w.natural_height(at + side.rotated(up, k * TAU / 8.0) * (20.0 if k < 8 else 40.0)))
		if h.min() > 4.0 and h.max() - h.min() < flat:
			flat = h.max() - h.min()
			best = w.surface_near(at)
	return best


func _stand(at: Vector3) -> void:
	var up: Vector3 = w.up_at(at)
	s.poses[1] = Transform3D(PlanetWorld.turn_to(Vector3.UP, up), at + up * 0.9)
	s.flags[1] = 0


func _side(at: Vector3, far: float, angle: float = 0.0) -> Vector3:
	var up: Vector3 = w.up_at(at)
	var spot: Vector3 = at + up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized().rotated(up, angle) * far
	return w.ground_under(spot, 8.0, 12.0) if w.in_lair(at) else w.surface_near(spot)


func _fresh(at: Vector3, seed: int = 1) -> void:
	for id: int in c.beasts.keys():
		c._leave.rpc(id)
	c.herds.all.clear()
	c._rng.seed = seed
	c.boss_back_s = 0.0
	var p: Dictionary = s.life.players[1]
	p.alive = true
	p.stats = SurvivalRules.fresh(s.life.cfg)
	p.tames = []
	p.pos = at
	_stand(at)


func _tame(kind: String, at: Vector3) -> Creatures.Beast:
	var b: Creatures.Beast = c.beasts[c.spawn(kind, at)]
	t.give(b, 1, 0.0)
	b.health = t._health(t.line_of(1, b.tame))
	b.max_health = b.health
	return b


func _wild(kind: String, at: Vector3, hunting: bool = true) -> Creatures.Beast:
	var b: Creatures.Beast = c.beasts[c.spawn(kind, at)]
	if hunting:
		b.target = 1
		c._set_state(b, Creatures.CHASE)
	return b


func _run(seconds: float, each: Callable = Callable()) -> void:
	for i: int in int(seconds / DT):
		c.herds.tick(DT)
		for b: Creatures.Beast in c.beasts.values():
			c._think(b, DT)
		if each.is_valid():
			each.call()


func _health() -> float:
	return float(s.life.players[1].stats.health)


func _heal() -> void:
	s.life.players[1].stats.health = 100.0


# --- One test for each ability ---

func _everybody_has_one() -> void:
	var seen: Dictionary = {}
	for kind: String in c.kinds:
		var my: Dictionary = a.of(kind)
		ok(my.has("id") and my.has("name") and my.has("text") and not seen.has(my.get("id", "")), "%s: %s" % [kind, my.get("name", "nothing")])
		seen[my.get("id", "")] = true


func _taunt() -> void:
	# Three hunters at once, in several places around the planet.
	var fell: int = 0
	var dead: int = 0
	var bitten: float = 0.0
	var lost: float = 0.0
	var tries: int = 10
	for n: int in tries:
		_fresh(home, n + 1)
		var b: Creatures.Beast = _tame("tenontosaurus", _side(home, 5.0))
		var wild: Array = [_wild("raptor", _side(home, 16.0, n)), _wild("raptor", _side(home, 18.0, n + 0.5))]
		var lowest: Array = [0.0, 0.0]
		_run(70.0, func() -> void:
			lowest[0] = maxf(lowest[0], 1.0 - b.health / b.max_health)
			lowest[1] += 100.0 - _health()
			_heal())
		bitten += lowest[1]
		fell += int(b.state == Creatures.DEAD)
		dead += wild.filter(func(o: Creatures.Beast) -> bool: return o.state == Creatures.DEAD or not c.beasts.has(o.id)).size()
		lost += lowest[0]
	ok(bitten == 0.0, "two hunters leave the player alone while the taunter is near, %.0f damage in %d fights" % [bitten, tries])
	ok(dead >= tries * 1.6 and fell <= 1, "its tail wears them down: %d of %d hunters died, it fell %d times and lost at most %.0f%% of its health on average" % [dead, tries * 2, fell, 100.0 * lost / tries])
	# Without it, they go for the player.
	_fresh(home)
	_tame("ouranosaurus", _side(home, 30.0, 2.0))
	var o: Creatures.Beast = _wild("raptor", _side(home, 12.0))
	_run(6.0)
	ok(_health() < 100.0 and o.prey == 0, "without a taunter they attack the player")
	# Peaceful ones stay peaceful.
	_fresh(home)
	_tame("tenontosaurus", _side(home, 5.0))
	var calm: Creatures.Beast = _wild("tenontosaurus", _side(home, 25.0), false)
	calm.herd = 99
	_run(5.0)
	ok(calm.prey == 0 and a.hunters(t.bodies(1)[0]).is_empty(), "animals that hunt nobody are not drawn in")


func _arena(far: float = 14.0) -> Creatures.Beast:
	var at: Vector3 = w.lair.on_land(Vector3.UP)
	_fresh(at)
	return c.beasts[c.spawn("suchomimus", w.lair.on_land((Vector3.UP * w.lair.arrival.length() + Vector3(far, 0, 0)).normalized()))]


func _taunt_boss() -> void:
	var boss: Creatures.Beast = _arena()
	boss.health -= 1.0  # awake
	var b: Creatures.Beast = _tame("tenontosaurus", w.lair.on_land(Vector3(0.0, 1.0, 0.06).normalized()))
	var on_it: Array = [0, 0]
	var hurt_by: Array = [0.0]
	_run(45.0, func() -> void:
		if b.state != Creatures.DEAD and boss.state not in [Creatures.IDLE, Creatures.ROAM]:
			on_it[0] += 1
			on_it[1] += int(boss.prey == b.id)
		hurt_by[0] += 100.0 - _health()
		_heal())
	ok(on_it[1] > on_it[0] * 0.9, "the boss goes for the taunter %d%% of the time" % (100 * on_it[1] / maxi(1, on_it[0])))
	ok(boss.health > boss.max_health * 0.5 and boss.health < boss.max_health, "alone it does not win: after 45 s the boss has %.0f%% left, the taunter %.0f%%, the player took %.0f damage" % [100.0 * boss.health / boss.max_health, 100.0 * b.health / b.max_health, hurt_by[0]])


func _flank() -> void:
	# A player who fights up close and steps back from most attacks.
	var boss: Creatures.Beast = _arena()
	boss.health -= 1.0
	var pack: Array = []
	for i: int in 3:
		pack.append(_tame("raptor", w.lair.on_land(Vector3(0.0, 1.0, 0.04 + i * 0.03).normalized())))
	a.flank_bites = 0
	var turn: Array = [0.0, 0, 0, 6.0]
	_run(90.0, func() -> void:
		# Close enough to be attacked, and a step back whenever it winds up.
		var dodging: bool = boss.state in [Creatures.WINDUP, Creatures.CLAW, Creatures.TAIL, Creatures.STOMP, Creatures.BRACE]
		turn[3] = move_toward(turn[3], 10.5 if dodging else 5.8, 7.0 * DT)
		turn[0] += 4.0 * DT / turn[3]
		var at: Vector3 = _side(boss.pos, turn[3], turn[0])
		if at.is_finite():
			_stand(at)
		_heal()
		if boss.state in [Creatures.WINDUP, Creatures.CLAW, Creatures.STOMP, Creatures.BRACE]:
			for b: Creatures.Beast in pack:
				if b.state != Creatures.DEAD and b.pos.distance_to(boss.pos) < 20.0:
					turn[1] += 1
					turn[2] += int((b.pos - boss.pos).normalized().dot(boss.dir) < 0.3))
	var alive: int = pack.filter(func(b: Creatures.Beast) -> bool: return b.state != Creatures.DEAD).size()
	ok(boss.misses > 3 and a.flank_bites > 3, "the boss missed %d times and got %d bites for it" % [boss.misses, a.flank_bites])
	ok(turn[2] > turn[1] * 0.7, "while it attacks, they are behind or beside it %d%% of the time" % (100 * turn[2] / maxi(1, turn[1])))
	ok(alive >= 1 and boss.health > boss.max_health * 0.3, "after 90 s %d of 3 are still standing and the boss has %.0f%% left" % [alive, 100.0 * boss.health / boss.max_health])
	# No miss, no bite.
	boss = _arena()
	boss.state = Creatures.WINDUP
	boss.time = 99.0
	var one: Creatures.Beast = _tame("raptor", w.lair.on_land(Vector3(0.05, 1.0, 0.0).normalized()))
	one.foe = boss.id
	a.flank_bites = 0
	for i: int in 200:
		t._serve(one, c.kinds.raptor, DT)
		boss.prey = 1
	ok(a.flank_bites == 0 and a.gap(one, boss) > 2.0, "without a miss it waits, %.1f m from its body" % a.gap(one, boss))


func _hold() -> void:
	_fresh(home)
	var b: Creatures.Beast = _tame("suchomimus", _side(home, 7.0))
	var wild: Creatures.Beast = _wild("raptor", _side(home, 20.0))
	wild.max_health = 5000.0
	wild.health = 5000.0
	a.pins = 0
	var seen: Array = [0.0, 0.0, Vector3.ZERO]
	_run(30.0, func() -> void:
		_heal()
		if wild.held_s > 0.0:
			seen[0] += DT
			if seen[2] != Vector3.ZERO:
				seen[1] = maxf(seen[1], seen[2].distance_to(wild.pos))
			seen[2] = wild.pos
		else:
			seen[2] = Vector3.ZERO)
	ok(a.pins >= 2 and a.pins <= 3, "it pins an enemy %d times in 30 s" % a.pins)
	ok(seen[0] > 7.0 and seen[1] < 0.05, "pinned for %.1f s in all, and it did not move (%.2f m)" % [seen[0], seen[1]])
	# A boss is only slowed
	var boss: Creatures.Beast = _arena(60.0)
	b = _tame("suchomimus", w.lair.on_land(Vector3.UP))
	c._set_state(boss, Creatures.CHASE)
	boss.health -= 1.0
	var from: Vector3 = boss.pos
	for i: int in 40:
		c._think(boss, DT)
	var free: float = from.distance_to(boss.pos)
	boss.pos = from
	c._set_state(boss, Creatures.CHASE)
	a.grab(b, boss)
	for i: int in 40:
		c._think(boss, DT)
	var slowed: float = from.distance_to(boss.pos)
	ok(boss.state != Creatures.FLINCH and slowed > free * 0.3 and slowed < free * 0.85, "a boss is slowed, not pinned: %.1f m instead of %.1f m in 2 s" % [slowed, free])


func _reflect() -> void:
	_fresh(home)
	var b: Creatures.Beast = _tame("borealopelta", _side(home, 4.0))
	var wild: Creatures.Beast = _wild("raptor", b.pos + b.dir * 2.0)
	var was: float = b.health
	var had: float = wild.health
	c.hurt_beast(b, 40.0, 0, wild.pos, 0.0, wild)
	ok(is_equal_approx(b.health, was - 40.0) and is_equal_approx(wild.health, had - 20.0), "40 damage taken, 20 thrown back")
	c.hurt_beast(b, 40.0, 1)
	ok(is_equal_approx(b.health, was - 40.0), "players cannot hurt it, so nothing comes back at them")
	var other: Creatures.Beast = _tame("borealopelta", _side(home, 9.0))
	c.hurt_beast(b, 40.0, 0, other.pos, 0.0, other)
	ok(is_equal_approx(other.health, other.max_health), "two of them do not throw damage back and forth")
	had = wild.health
	b.health = 10.0
	c.hurt_beast(b, 100.0, 0, wild.pos, 0.0, wild)
	ok(b.state == Creatures.DEAD and is_equal_approx(wild.health, had - 5.0) and t.mine.size() == 2, "the last hit counts only what it really took, and the tame is not lost")
	# A whole boss attack
	var boss: Creatures.Beast = _arena()
	b = _tame("borealopelta", boss.pos + boss.dir * 5.0)
	c._set_state(boss, Creatures.CHASE)
	had = boss.health
	c.boss._strike(boss, c.kinds.suchomimus.attacks.bite, [])
	var took: float = b.max_health - b.health
	ok(took > 0.0 and is_equal_approx(had - boss.health, took * 0.5), "the boss bites it for %.0f and gets %.0f back" % [took, had - boss.health])


func _beside_the_armor() -> void:
	_fresh(home)
	var wild: Creatures.Beast = _wild("raptor", _side(home, 15.0))
	var taunter: Creatures.Beast = _tame("tenontosaurus", _side(wild.pos, 3.0))
	var armor: Creatures.Beast = _tame("borealopelta", _side(wild.pos, 4.5, PI))
	ok(a.lure(wild) == armor, "right beside the armor it attacks the armor")
	armor.pos = _side(wild.pos, 12.0, PI)
	ok(a.lure(wild) == taunter, "further away it attacks the taunter")
	taunter.pos = _side(wild.pos, 50.0)
	ok(a.lure(wild) == null, "and nobody from far away")


func _camp() -> void:
	_fresh(home)
	var b: Creatures.Beast = _tame("sauroposeidon", _side(home, 8.0))
	var other: Creatures.Beast = _tame("raptor", _side(home, 5.0, 2.0))
	s.life.players[1].stats.health = 50.0
	for i: int in 40:
		s.life._tick_player(1, 0.25)
	var near: float = _health()
	s.life.players[1].stats.health = 50.0
	b.pos = _side(home, 40.0)
	for i: int in 40:
		s.life._tick_player(1, 0.25)
	ok(near > _health() + 15.0, "ten seconds of rest beside it heal %.0f, elsewhere %.0f" % [near - 50.0, _health() - 50.0])
	b.pos = _side(home, 8.0)
	s.life._die(1, "fall")
	ok(t.bodies(1) == [b] and not t.line_of(1, other.tame).out, "when you die the camp stays, the others go to the inventory")
	_run(20.0)
	ok(b.pos.distance_to(_side(home, 8.0)) < 2.0, "it waits for you")
	var woke: Array = []
	s.life.woke.connect(func(at: Vector3) -> void: woke.append(at))
	s.life.ask("wake")
	ok(woke.size() == 1 and woke[0].distance_to(b.pos) < 13.0 and woke[0].distance_to(w.surface_near(woke[0])) < 3.0, "you wake %.0f m from it, on the ground" % woke[0].distance_to(b.pos))
	ok(not t.line_of(1, other.tame).is_empty(), "the other tame is still in the list")
	# The long neck carries no saddle, so none may be used up for it.
	s.life.players[1].items["saddle"] = 1
	t.request(1, "saddle", b.tame)
	ok(int(s.life.players[1].items.get("saddle", 0)) == 1 and not t.line_of(1, b.tame).saddle, "an animal that carries no saddle does not use one up")
	t.call_back(1, b.tame)
	s.life._die(1, "fall")
	s.life.ask("wake")
	ok(woke.size() == 2 and woke[1].distance_to(w.find_spawn()) < 1.0, "without a camp you wake on the beach")
	_arena()
	_tame("sauroposeidon", w.lair.on_land(Vector3(0.1, 1.0, 0.0).normalized()))
	s.life._die(1, "suchomimus")
	s.life.ask("wake")
	ok(woke.size() == 3 and woke[2].distance_to(w.find_spawn()) < 1.0 and t.bodies(1).is_empty(), "there is no camp beside the boss")


func _climate() -> void:
	# The coldest dry place near the pole
	var cold: Vector3 = home
	for i: int in 1500:
		var at: Vector3 = w.surface_near(Vector3(sin(i * 1.7), cos(i * 2.3), sin(i * 0.9 + 1.0)).normalized() * PlanetWorld.ROUND_RADIUS)
		if w.altitude(at) > 3.0 and w.temperature(at) < w.temperature(cold):
			cold = at
	_fresh(cold)
	for i: int in 1200:
		s.life._tick_player(1, 0.25)
	var alone: Dictionary = s.life.players[1].stats.duplicate()
	_fresh(cold)
	_tame("ouranosaurus", _side(cold, 5.0))
	for i: int in 1200:
		s.life._tick_player(1, 0.25)
	var together: Dictionary = s.life.players[1].stats.duplicate()
	ok(w.temperature(cold) < float(s.life.cfg.freezing), "the test place has %.0f degrees" % w.temperature(cold))
	ok(float(alone.health) < 90.0 and float(together.health) > 99.0, "after 5 minutes: alone %.0f health and %.0f degrees, beside the sail %.0f and %.0f" % [alone.health, alone.warmth, together.health, together.warmth])
	s.life.players[1].stats.warmth = 50.0
	for i: int in 80:
		s.life._tick_player(1, 0.25)
	ok(float(s.life.players[1].stats.warmth) <= 30.5, "somebody too hot cools down to %.0f degrees in 20 s" % s.life.players[1].stats.warmth)


## All six against the boss, with a player who only stands there: they help a lot, but the fight is not over at once.
func _team() -> void:
	var boss: Creatures.Beast = _arena(20.0)
	boss.health -= 1.0
	var i: int = 0
	for kind: String in c.kinds:
		i += 1
		_tame(kind, w.lair.on_land(Vector3(0.05 * i - 0.2, 1.0, 0.12).normalized()))
	var time: Array = [0.0, 0.0]
	_run(240.0, func() -> void:
		time[1] += 100.0 - _health()
		_heal()
		if boss.state != Creatures.DEAD:
			time[0] += DT)
	var left: int = t.mine.filter(func(l: Dictionary) -> bool: return l.out).size()
	ok(t.mine.size() == 6, "all six are still yours")
	ok(boss.health > 0.0 or time[0] > 150.0, "six tames do not win the boss fight for a player who only watches")
	print("  TEAM: the boss lasts %.0f s (%.0f%% left), %d of 6 still stand, the player took %.0f damage" % [time[0], 100.0 * maxf(0.0, boss.health) / boss.max_health, left, time[1]])
