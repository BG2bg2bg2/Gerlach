extends SceneTree
## Two players against the boss. Both must see the same fight. Run through tools/net_boss_test.sh   options: role=host|guest port=N

var s: Session
var bad: int = 0
var who: String = ""


func ok(good: bool, what: String) -> void:
	print("%s %s: %s" % ["ok  " if good else "FAIL", who, what])
	bad += int(not good)


func until(ready: Callable, seconds: float = 25.0, at: Vector3 = Vector3.INF) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		if at.is_finite():
			s.send_pose(Transform3D(PlanetWorld.turn_to(Vector3.UP, s.world.up_at(at)), at), 0, 0.0)
		if ready.call():
			return true
		await create_timer(0.03).timeout
	return false


func _initialize() -> void:
	var a: Dictionary = {}
	for x: String in OS.get_cmdline_user_args():
		a[x.get_slice("=", 0)] = x.get_slice("=", 1)
	who = a.role
	var main: Node = Node.new()
	main.name = "Main"
	root.add_child(main)
	s = Session.new()
	s.name = "Session"
	main.add_child(s)
	s.my_name = who
	s.my_token = who
	await process_frame
	s.creatures._spawn_timer = 1000000.0
	if who == "host":
		s.start_host("round", 7, int(a.port))
	else:
		s.start_join("127.0.0.1", int(a.port))
	ok(await until(func() -> bool: return s.synced), "in the world")
	var herd: Creatures = s.creatures
	var life: Life = s.life
	var l: Lair = s.world.lair
	var here: Vector3 = l.on_land((Lair.UP * Lair.SEA + Vector3(-8.0 if who == "host" else 8.0, 0, 20)).normalized())
	here += s.world.up_at(here) * 0.9
	var gate: Vector3 = l.gate + s.world.up_at(l.gate) * 0.9
	var fell: Array = [0]
	herd.boss_fell.connect(func(_id: int) -> void: fell[0] += 1)
	if who == "host":
		ok(await until(func() -> bool: return life.players.size() == 2 and s.poses.size() == 2, 25.0, gate), "the guest is here")
		var guest: int = life.players.keys()[1]
		for id: int in [1, guest]:
			life.players[id].items = {"claw_spear": 1}
			life._send_items(id)
		# The fight is about the network here, so both survive everything.
		life.cfg["heal"] = 0.0
		var keep: Callable = func() -> bool:
			for id: int in life.players:
				life.players[id].stats.health = maxf(life.players[id].stats.health, 60.0)
			return false
		ok(await until(func() -> bool: return herd.the_boss() != null, 20.0, here), "the boss appeared")
		var b: Creatures.Beast = herd.the_boss()
		herd.spawn("raptor", s.world.find_spawn(Vector3(1, 0, 0.3).normalized()))
		ok(await until(func() -> bool: return keep.call() or b.state == Creatures.CHASE, 25.0, here), "it is awake")
		ok(is_equal_approx(b.max_health, 1600.0 * 1.6), "it has more health for two players, %.0f" % b.max_health)
		ok(await until(func() -> bool: return keep.call() or herd.bites >= 2, 60.0, here), "it hits players")
		b.health = b.max_health * 0.5
		ok(await until(func() -> bool: return keep.call() or b.stage == 2, 30.0, here), "the second stage begins")
		b.health = 200.0
		ok(await until(func() -> bool: return keep.call() or b.state == Creatures.DEAD, 60.0, here), "the guest finished it")
		ok(fell[0] == 1 and herd.boss_beaten == 1, "beaten once")
		ok(await until(func() -> bool: return int(life.players[guest].items.get("thumb_claw", 0)) == 1, 20.0, here), "the guest has the claw")
		await until(func() -> bool: return false, 2.0, here)
	else:
		ok(await until(func() -> bool: return life.inventory.has("claw_spear"), 25.0, gate), "got a spear")
		var went: Array = []
		life.moved_to.connect(func(at: Vector3) -> void: went.append(at))
		life.ask("gate", 0)
		ok(await until(func() -> bool: return went == [l.arrival], 5.0, gate), "the gate takes me down")
		var bar: Array[String] = ["claw_spear", "", "", "", "", "", "", ""]
		life.send_bar(bar, 0)
		ok(await until(func() -> bool: return herd.the_boss() != null, 25.0, here), "sees the boss")
		var b: Creatures.Beast = herd.the_boss()
		ok(await until(func() -> bool: return b.state == Creatures.CHASE, 30.0, here), "sees it wake up")
		ok(herd.beasts.size() == 2 and herd.beasts.values().any(func(x: Creatures.Beast) -> bool: return x.kind == "raptor"), "two kinds of animals in one world")
		ok(is_equal_approx(b.max_health, 1600.0 * 1.6), "knows its health, %.0f" % b.max_health)
		var seen: Dictionary = {}
		var beside: Callable = func() -> Vector3:
			var at: Vector3 = l.on_land((b.pos + b.dir.cross(s.world.up_at(b.pos)) * 2.6).normalized())
			return at + s.world.up_at(at) * 0.9
		var limit: int = Time.get_ticks_msec() + 120000
		while b.state != Creatures.DEAD and Time.get_ticks_msec() < limit:
			seen[b.state] = true
			herd.ask_attack(b.id)
			await until(func() -> bool: return false, 0.05, beside.call())
		ok(b.state == Creatures.DEAD and fell[0] == 1, "beat it, saw states %s" % [seen.keys()])
		ok([Creatures.WINDUP, Creatures.CLAW, Creatures.TAIL, Creatures.STOMP].filter(func(x: int) -> bool: return seen.has(x)).size() >= 2, "saw its warnings")
		await until(func() -> bool: return false, 0.5, beside.call())
		life.ask("gather", b.id)
		ok(await until(func() -> bool: return int(life.inventory.get("thumb_claw", 0)) == 1, 10.0, beside.call()), "gathered the claw")
		await until(func() -> bool: return false, 2.0, here)
	print("DONE %s %d" % [who, bad])
	quit(bad)
