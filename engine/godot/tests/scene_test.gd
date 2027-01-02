extends SceneTree
## The scene system and the entrance of the boss, without graphics and faster than real time. Rules: spec/scenes.md
## usage: godot --headless --path engine/godot -s tests/scene_test.gd

const DT: float = 0.05

var s: Session
var h: Creatures
var w: PlanetWorld
var f: Scenes
var bad: int = 0
var heard: Array = []                # what this computer was told: "begin", "cut", "end"
var states: Array = []               # what the boss did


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
	s.my_token = "scene-test"
	main.add_child(s)
	await process_frame
	s.start_solo("round", 7)
	h = s.creatures
	w = s.world
	f = s.scenes
	for n: Node in [h, s.life, s.tames, s.drops, f]:
		n.set_process(false)
	f.began.connect(func(_film: String, _actor: int) -> void: heard.append("begin"))
	f.ended.connect(func(cut: bool) -> void: heard.append("cut" if cut else "end"))
	for film: String in Scenes.FILMS:
		var seconds: float = Scenes.FILMS[film].SECONDS
		ok(seconds >= 5.0 and seconds <= 15.0, "%s takes %.1f s" % [film, seconds])
	_switched_off()
	_whole()
	_nobody_is_hurt()
	_skip_alone()
	_votes()
	_cleaning_up()
	await _in_the_game(main)
	print("SCENES %s" % ("ALL GOOD" if bad == 0 else "%d PROBLEMS" % bad))
	quit(bad)


## Pretend players stand in the lair with a boss that is about to wake.
func _ready_boss(players: int = 1) -> Creatures.Beast:
	_empty()
	h.boss_back_s = 0.0
	s.poses.clear()
	s.flags.clear()
	for id: int in range(1, players + 1):
		if not s.life.players.has(id):
			s.life.players[id] = s.life.players[1].duplicate(true)
		s.life.players[id].stats = SurvivalRules.fresh(s.life.cfg)
		s.life.players[id].alive = true
		_stand(id, Vector3(id * 3.0, 0, -32))
	h._call_boss(0.1)
	heard.clear()
	states.clear()
	f.enabled = true
	return h.the_boss()


func _empty() -> void:
	for id: int in h.beasts.keys():
		h._leave.rpc(id)
	if f.actor != 0:
		f.tick(0.0)


func _stand(id: int, spot: Vector3) -> void:
	var at: Vector3 = w.lair.on_land((Lair.UP * Lair.SEA + spot).normalized())
	s.poses[id] = Transform3D(Basis.IDENTITY, at + w.up_at(at) * 0.9)


## The server's clock.
func _run(seconds: float) -> void:
	for i: int in roundi(seconds / DT):
		for b: Creatures.Beast in h.beasts.values():
			h._think(b, DT)
			if b.owner == 0 and (states.is_empty() or states[-1] != b.state):
				states.append(b.state)
		if f.actor != 0:
			f.tick(DT)


func _switched_off() -> void:
	var b: Creatures.Beast = _ready_boss()
	f.enabled = false
	_run(0.2)
	ok(b.state == Creatures.ALERT and f.actor == 0 and heard.is_empty(), "without scenes it wakes at once, as before")


func _whole() -> void:
	var b: Creatures.Beast = _ready_boss()
	var place: Vector3 = b.pos
	_run(0.2)
	ok(f.actor == b.id and heard == ["begin"] and f.mine != 0, "the scene starts when the boss wakes")
	_run(BossEntrance.SECONDS - 0.5)
	ok(f.actor == b.id and states == [Creatures.IDLE] and b.pos.distance_to(place) < 0.5, "the boss waits while it plays")
	_run(0.4)
	ok(f.actor == 0 and heard == ["begin", "end"] and f.mine == 0, "it ends by itself")
	ok(b.state == Creatures.ALERT and b.time > float(h.kinds[b.kind].roar_s) - 0.3, "then comes the usual warning, %.1f s" % b.time)
	_run(3.0)
	ok(states.slice(0, 3) == [Creatures.IDLE, Creatures.ALERT, Creatures.CHASE], "and the fight")
	s.life.players[1].alive = false
	_run(70.0)
	ok(b.state == Creatures.IDLE, "nobody left, so it lies down")
	s.life.players[1].alive = true
	_stand(1, Vector3(3, 0, -32))
	heard.clear()
	_run(0.3)
	ok(b.state == Creatures.ALERT and heard.is_empty(), "the second time it wakes without a scene")
	_ready_boss()
	_run(0.2)
	ok(heard == ["begin"], "a new boss gets its entrance again")


func _nobody_is_hurt() -> void:
	var b: Creatures.Beast = _ready_boss(2)
	var near: Vector3 = w.lair.on_land(b.pos + b.dir * 3.0)
	s.poses[1].origin = near + w.up_at(near) * 0.5
	var pet: Creatures.Beast = h.beasts[h.spawn("raptor", near, 1.0, {"peer": 1, "tag": "pet", "health": 80.0})]
	_run(0.2)
	s.life.players[1].stats.health = 50.0
	s.life.players[1].stats.water = 0.0
	pet.health = 60.0
	ok(f.actor == b.id, "a scene with a player under water and a tame in front of its mouth")
	var before: int = h.bites
	for i: int in 20:
		_run(0.25)
		s.life._tick_player(1, 0.25)
	s.life.hurt_player(1, 40.0, "suchomimus")
	s.life.hurt_player(2, 40.0, "suchomimus")
	h.hurt_beast(pet, 40.0, 0, b.pos)
	h.hurt_beast(b, 40.0, 1)
	ok(f.actor == b.id and h.bites == before, "it does not attack")
	ok(is_equal_approx(s.life.players[1].stats.health, 50.0) and s.life.players[2].stats.health >= 99.0, "no player is hurt, not even by thirst or water")
	ok(pet.health >= 60.0 and b.health >= b.max_health, "neither is the tame, nor the boss")
	s.life.players[1].stats = SurvivalRules.fresh(s.life.cfg)
	while f.actor != 0:
		f.tick(DT)
	s.life.hurt_player(1, 40.0, "suchomimus")
	h.hurt_beast(b, 40.0, 1)
	ok(s.life.players[1].stats.health < 61.0 and b.health < b.max_health, "afterwards everything hurts again")


func _skip_alone() -> void:
	var b: Creatures.Beast = _ready_boss()
	_run(1.0)
	f.ask_skip()
	ok(f.actor == 0 and heard == ["begin", "cut"], "alone, one press skips it")
	_run(0.1)
	ok(b.state == Creatures.ALERT, "and the boss goes on with its warning")
	f.ask_skip()
	ok(heard.size() == 2, "pressing again does nothing")


## Pretend players have no computer, so their votes are put in by hand.
func _vote(id: int) -> void:
	if f.viewers.has(id) and not f.votes.has(id):
		f.votes.append(id)
		f._count()


func _votes() -> void:
	for many: Array in [[2, 2], [3, 2], [4, 3], [5, 3]]:
		_ready_boss(many[0])
		_run(0.5)
		var going: bool = f.viewers.size() == many[0]
		for id: int in range(2, many[1] + 1):
			_vote(id)
		_vote(2)
		going = going and f.actor != 0
		f.ask_skip()
		ok(going and f.actor == 0, "%d players: %d votes are not enough, %d skip it" % [many[0], many[1] - 1, many[1]])
	_ready_boss(3)
	_run(0.5)
	f.ask_skip()
	f.ask_skip()
	ok(f.votes == [1] and f.actor != 0, "nobody votes twice")
	f.drop(3)
	ok(f.actor != 0 and f.needed() == 2, "one of three left: still two votes needed")
	f.drop(2)
	ok(f.actor == 0, "only the one who voted is left, so it ends")


func _cleaning_up() -> void:
	var b: Creatures.Beast = _ready_boss(2)
	_run(0.5)
	s.life.players[1].alive = false
	_run(0.1)
	ok(heard == ["begin", "cut"] and f.viewers == [2] and f.actor == b.id, "a player who dies stops watching, the others go on")
	s.poses.erase(2)
	_run(0.1)
	ok(f.actor == 0, "the last one disconnects: it stops")
	_ready_boss(2)
	_run(0.5)
	s.poses[1].origin = w.find_spawn()
	_run(0.1)
	ok(heard == ["begin", "cut"] and f.viewers == [2], "a player who leaves the lair stops watching")
	b = _ready_boss()
	_run(0.5)
	h._leave.rpc(b.id)
	f.tick(DT)
	ok(f.actor == 0 and heard == ["begin", "cut"], "the boss disappears: it stops")
	b = _ready_boss()
	_run(0.5)
	h.hurt_beast(b, 1.0, 1, Vector3.INF, 100000.0)
	ok(f.actor == b.id and b.torpor == 0.0, "darts do nothing while it plays")
	s.tames.drug(b, 100000.0)
	_run(0.1)
	ok(b.state == Creatures.ASLEEP and f.actor == 0 and heard == ["begin", "cut"] and not f.safe(b.pos), "the boss falls asleep: it stops, and nobody stays safe")
	b = _ready_boss()
	_run(0.5)
	s.tames.give(b, 1, 0.0)
	_run(0.1)
	ok(b.owner == 1 and f.actor == 0 and heard == ["begin", "cut"] and not f.safe(b.pos), "the boss gets an owner: it stops, and nobody stays safe")
	s.life.players[1].tames = []
	_ready_boss()
	_run(0.5)
	f.leave()
	ok(f.actor == 0 and f.mine == 0, "alone, leaving for the menu stops it")
	_ready_boss(2)
	s.poses.erase(2)
	_run(0.5)
	_stand(2, Vector3(3, 0, 0))
	_run(0.5)
	ok(f.viewers == [1] and f.safe(s.poses[2].origin), "someone who arrives in the middle does not see it, but is safe too")
	for id: int in range(2, 6):
		s.life.players.erase(id)
	_empty()


# --- The whole game, as one player meets it ---

func _until(ready: Callable, seconds: float) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		if ready.call():
			return true
		await process_frame
	return false


func _key(key: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.physical_keycode = key
		e.keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
		await process_frame


## The player has everything back.
func _free(g: Node) -> bool:
	return not g.movie.playing and not g.movie.visible and not g.player.watching and g.hud.visible and g.player.camera.current and g.session.scenes.mine == 0 and g.creature_views.acting.is_empty() and is_equal_approx(g.env.tonemap_exposure, 1.0)


func _in_the_game(old: Node) -> void:
	old.free()
	await process_frame
	var g: Node = load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	s = g.session
	s.start_solo("round", 7)
	ok(await _until(func() -> bool: return g.player != null, 60.0), "the real game runs")
	var c: Creatures = s.creatures
	var p: Player = g.player
	ok(s.scenes.enabled, "players get scenes")
	var spot: Vector3 = s.world.lair.on_land((Lair.UP * Lair.SEA + Vector3(3, 0, 10)).normalized())
	for how: String in ["whole", "skip", "menu", "death", "gone", "host"]:
		if p.dead:
			s.life.ask("wake")
		for id: int in c.beasts.keys():
			c._leave.rpc(id)
		p.place(spot + s.world.up_at(spot))
		if how == "skip":
			g._show_bag(true)
		await _until(func() -> bool: return c.the_boss() != null and s.world.in_lair(s.poses[1].origin), 20.0)
		await process_frame
		c.the_boss().clock_awake = 1000.0
		var began: bool = await _until(func() -> bool: return g.movie.playing, 10.0)
		await create_timer(0.7).timeout
		began = began and g.movie.camera.current and p.watching and not g.hud.visible and not g.hud.bag.visible
		var rig: SuchomimusRig = g.creature_views.rigs[c.the_boss().id]
		match how:
			"whole":
				ok(began and rig.dip > 0.5, "the camera leaves the player, the boss is under water")
				var slot: int = p.hands.slot
				await _key(KEY_5)
				await _key(KEY_F)
				p.auto = {"dir": Vector2(0, -1)}
				ok(p.hands.slot == slot and not p.flying and p._read_keys().dir == Vector2.ZERO, "keys do nothing meanwhile")
				p.auto = {}
				ok(await _until(func() -> bool: return _free(g), 12.0), "and it comes back by itself")
				ok(rig.dip == 0.0, "the boss stands on the ground again")
			"skip":
				await _key(KEY_SPACE)
				ok(began and await _until(func() -> bool: return _free(g), 1.5), "Space skips it, and an open bag was closed")
			"menu":
				await _key(KEY_ESCAPE)
				ok(began and _free(g) and s.scenes.actor == 0, "Esc leaves it at once")
				g._set_paused(false)
			"death":
				s.life._die(1, "suchomimus")
				await process_frame
				ok(began and _free(g) and g.hud.death_box.visible, "dying leaves it at once")
			"gone":
				c._leave.rpc(c.the_boss().id)
				await process_frame
				ok(began and _free(g), "it stops when the boss disappears")
			"host":
				s.host_left.emit()
				ok(began and _free(g), "it stops when the host leaves")
