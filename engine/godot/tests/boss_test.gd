extends SceneTree
## The boss against pretend players who fight well, badly or not at all, without graphics and faster than real time.
## usage: godot --headless --path engine/godot -s tests/boss_test.gd [-- fights=N]

const DT: float = 0.05


## Pretend players have no computer that could be told about their wounds.
class Quiet extends BossMind:
	func _hit(_b: Creatures.Beast, id: int, damage: float) -> void:
		var p: Dictionary = herd.session.life.players[id]
		p.stats.health = maxf(0.0, float(p.stats.health) - damage)
		p.alive = p.stats.health > 0.0


var s: Session
var h: Creatures
var w: PlanetWorld
var rules: Dictionary
var bad: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	bad += int(not good)


func _initialize() -> void:
	var fights: int = 12
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("fights="):
			fights = int(a.get_slice("=", 1))
	await process_frame
	var main: Node = Node.new()
	main.name = "Main"
	root.add_child(main)
	s = Session.new()
	s.name = "Session"
	main.add_child(s)
	await process_frame
	s.start_solo("round", 7)
	h = s.creatures
	w = s.world
	h.set_process(false)
	h.boss = Quiet.new(h)
	s.life.set_process(false)
	rules = h.kinds[WorldPack.boss()]
	_places()
	var results: Dictionary = {}
	for how: String in ["stands still", "beginner", "average", "expert"]:
		var won: int = 0
		var times: Array = []
		var left: Array = []
		var used: Dictionary = {}
		for i: int in fights:
			var r: Dictionary = _fight(how, 1, i + 1)
			won += int(r.won)
			times.append(r.seconds)
			left.append(r.health_left)
			for name: String in r.attacks:
				used[name] = int(used.get(name, 0)) + int(r.attacks[name])
		times.sort()
		left.sort()
		results[how] = float(won) / fights
		print("     %-13s won %d of %d, middle fight %.0f s, boss had %.0f%% left, attacks %s" % [how, won, fights, times[times.size() / 2], 100.0 * left[left.size() / 2], used])
	ok(results["stands still"] == 0.0, "standing still loses")
	ok(results["expert"] >= 0.75, "someone who reacts well nearly always wins")
	ok(results["average"] > 0.1 and results["average"] < 0.9, "an average player wins sometimes")
	ok(results["beginner"] < results["expert"], "skill matters")
	var two: int = 0
	for i: int in fights:
		two += int(_fight("average", 2, 100 + i).won)
	ok(two > 0, "two average players together won %d of %d" % [two, fights])
	_leaving()
	print("BOSS %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)


## The boss appears in the water, the gate works both ways, and nobody can dig in the lair.
func _places() -> void:
	var l: Lair = w.lair
	s.poses = {1: Transform3D(Basis.IDENTITY, w.find_spawn())}
	h._call_boss(0.1)
	ok(h.the_boss() == null, "no boss while everybody is at the surface")
	var went: Array = []
	s.life.moved_to.connect(func(at: Vector3) -> void: went.append(at))
	s.life.ask("gate", 0)
	ok(went.is_empty(), "the gate does not work from far away")
	s.poses[1] = Transform3D(Basis.IDENTITY, l.gate + w.up_at(l.gate) * 0.9)
	s.life.ask("gate", 0)
	ok(went == [l.arrival], "the gate leads down")
	s.poses[1] = Transform3D(Basis.IDENTITY, l.arrival + w.up_at(l.arrival) * 0.9)
	s.life.ask("gate", 1)
	ok(went == [l.arrival, l.gate], "and back up")
	h._call_boss(0.1)
	var b: Creatures.Beast = h.the_boss()
	ok(b != null and w.is_water(b.pos + w.up_at(b.pos)), "the boss waits in the water")
	var dig: PackedInt32Array = DigRules.make_op(DigRules.DIG, l.on_land(Vector3.UP), 1.0)
	ok(s.life.dig_job("drill", {}, dig).problem == "heart" and s.life.dig_job("drill", {"stone": 99}, DigRules.make_op(DigRules.FILL, l.on_land(Vector3.UP), 1.0, 3)).problem == "heart", "nobody can dig or build in the lair")
	h._leave.rpc(b.id)


## One fight. A player here runs at 9 m/s, hits with a claw spear every 0.8 s and sees an attack coming after a reaction time.
func _fight(how: String, players: int, fight_seed: int) -> Dictionary:
	rng.seed = fight_seed
	h._rng.seed = fight_seed * 31
	for id: int in h.beasts.keys():
		h._leave.rpc(id)
	h.boss_back_s = 0.0
	var l: Lair = w.lair
	s.poses = {}
	s.flags = {}
	var me: Dictionary = {}
	for id: int in range(1, players + 1):
		var at: Vector3 = l.on_land((l.arrival + Vector3(id * 3.0 - 3.0, 0, 0)).normalized())
		s.poses[id] = Transform3D(Basis.IDENTITY, at + w.up_at(at) * 0.9)
		if not s.life.players.has(id):
			s.life.players[id] = {"key": "p%d" % id, "name": "P", "stats": SurvivalRules.fresh(s.life.cfg), "items": {}, "alive": true, "pos": Vector3.ZERO, "drank": 0, "bar": ["", "", "", "", "", "", "", ""], "slot": 0}
		s.life.players[id].alive = true
		s.life.players[id].stats = SurvivalRules.fresh(s.life.cfg)
		me[id] = {"swing": 0.0, "noticed": 0.0, "misjudges": false, "last": -1, "side": 1.0, "high": 0.0, "fall": 0.0, "stamina": 100.0}
	h._call_boss(0.1)
	var b: Creatures.Beast = h.the_boss()
	var react: float = {"stands still": 9.0, "beginner": 0.60, "average": 0.42, "expert": 0.28}[how]
	var errors: float = {"stands still": 1.0, "beginner": 0.45, "average": 0.24, "expert": 0.07}[how]
	var used: Dictionary = {}
	var t: float = 0.0
	var state: int = b.state
	while t < 900.0:
		t += DT
		h._think(b, DT)
		if b.state != state:
			if b.state in [Creatures.WINDUP, Creatures.CLAW, Creatures.TAIL, Creatures.STOMP, Creatures.BRACE]:
				used[b.doing] = int(used.get(b.doing, 0)) + 1
			state = b.state
		if b.state == Creatures.DEAD:
			break
		var alive: int = 0
		for id: int in me:
			if not s.life.is_alive(id):
				continue
			alive += 1
			# Wounds heal while fed.
			s.life.players[id].stats.health = minf(100.0, s.life.players[id].stats.health + float(s.life.cfg.heal) * DT)
			if how != "stands still":
				_play(id, me[id], b, react, errors)
		if alive == 0:
			break
	return {"won": b.state == Creatures.DEAD, "seconds": t, "health_left": b.health / b.max_health, "attacks": used}


func _play(id: int, p: Dictionary, b: Creatures.Beast, react: float, errors: float) -> void:
	var at: Vector3 = s.poses[id].origin
	var up: Vector3 = w.up_at(at)
	var away: Vector3 = at - b.pos
	away = away - up * away.dot(up)
	var far: float = away.length()
	away = away.normalized()
	if b.state != p.last:
		p.last = b.state
		p.noticed = react * rng.randf_range(0.8, 1.3)
		p.misjudges = rng.randf() < errors
		p.side = 1.0 if away.dot(b.dir.cross(up)) > 0.0 else -1.0
	p.noticed -= DT
	p.swing -= DT
	var go: Vector3 = Vector3.ZERO
	var danger: bool = b.state in [Creatures.WINDUP, Creatures.CLAW, Creatures.TAIL, Creatures.STOMP, Creatures.BRACE, Creatures.CHARGE] and p.noticed <= 0.0 and not p.misjudges
	var near: float = INF
	for part: Array in h.part_places(b):
		near = minf(near, (at + up * 0.5).distance_to(part[0]) - float(part[1]))
	if danger:
		match b.state:
			Creatures.BRACE, Creatures.CHARGE:
				go = b.dir.cross(up) * p.side
			Creatures.STOMP:
				if b.time < 0.25 and p.high <= 0.0:
					p.fall = 7.0
			_:
				go = away
	elif near > 2.4:
		go = -away
	elif near < 1.2:
		go = away
	else:
		go = up.cross(away) * p.side * 0.4
	var running: bool = (danger or near > 6.0) and p.stamina > 1.0
	p.stamina = clampf(p.stamina + (-7.0 if running else 14.0) * DT, 0.0, 100.0)
	var ground: Vector3 = w.ground_under(at + go * (9.0 if running else 5.0) * DT, 2.0, 8.0)
	if p.fall != 0.0 or p.high > 0.0:
		p.high = maxf(0.0, p.high + p.fall * DT)
		p.fall = p.fall - 18.0 * DT if p.high > 0.0 else 0.0
	if ground.is_finite():
		s.poses[id] = Transform3D(Basis.IDENTITY, ground + w.up_at(ground) * (0.9 + p.high))
	if p.swing <= 0.0 and near < 3.6 and not danger:
		p.swing = 0.8 + rng.randf() * (0.15 + errors)
		if rng.randf() > errors * 0.5:
			h.hurt_beast(b, 32.0, id)


## When everybody has left or died, the boss goes back and heals.
func _leaving() -> void:
	_fight("beginner", 1, 5)
	var b: Creatures.Beast = h.the_boss()
	s.life.players[1].alive = false
	for i: int in int(60.0 / DT):
		h._think(b, DT)
	ok(b.health >= b.max_health and b.pos.distance_to(w.lair.nest) < 8.0, "alone again it is healed and back in the water, %.0f m from its place" % b.pos.distance_to(w.lair.nest))
	s.poses = {1: Transform3D(Basis.IDENTITY, w.find_spawn())}
	h._call_boss(0.1)
	ok(h.the_boss() == null, "it disappears when nobody is in the lair")
