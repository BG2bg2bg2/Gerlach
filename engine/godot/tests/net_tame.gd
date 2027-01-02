extends SceneTree
## A guest tames an animal of the host's world. Both must see the same. Run through tools/net_tame_test.sh   options: role=host|guest port=N

var s: Session
var bad: int = 0
var who: String = ""


func ok(good: bool, what: String) -> void:
	print("%s %s: %s" % ["ok  " if good else "FAIL", who, what])
	bad += int(not good)


func until(ready: Callable, seconds: float = 25.0) -> bool:
	var limit: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		if s.world != null and s.synced:
			var at: Vector3 = s.world.find_spawn()
			var up: Vector3 = s.world.up_at(at)
			s.send_pose(Transform3D(PlanetWorld.turn_to(Vector3.UP, up), at + up * 0.9), 0, 0.0)
		if ready.call():
			return true
		await create_timer(0.05).timeout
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
	var c: Creatures = s.creatures
	if who == "host":
		ok(await until(func() -> bool: return s.life.players.size() == 2 and s.poses.size() == 2), "the guest is here")
		var guest: int = s.life.players.keys()[1]
		s.life.players[guest].items = {"raw_meat": 9, "saddle": 1}
		s.life._send_items(guest)
		var b: Creatures.Beast = c.beasts[c.spawn("raptor", s.world.find_spawn())]
		s.tames.drug(b, 500.0)
		ok(await until(func() -> bool: return b.owner == guest), "the guest tamed it")
		ok(await until(func() -> bool: return b.saddle), "it has a saddle")
		ok(s.tames.mine.is_empty(), "it is not in my list")
		c.hurt_beast(b, 9999.0, 0, b.pos)
		ok(await until(func() -> bool: return s.tames.body_of(guest, 1) != null), "the guest summoned it again")
		ok(await until(func() -> bool: return not s.life.players.has(guest)), "the guest left")
		ok(s.tames.bodies(guest).is_empty() and s.life.away.values().any(func(p: Dictionary) -> bool: return p.get("tames", []).size() == 1 and p.tames[0].out), "the tame left too and is remembered")
	else:
		ok(await until(func() -> bool: return s.life.inventory.has("saddle") and c.beasts.size() == 1), "sees the animal")
		var b: Creatures.Beast = c.beasts.values()[0]
		ok(await until(func() -> bool: return b.state == Creatures.ASLEEP), "sees it sleep")
		for i: int in 5:
			s.life.ask("feed", b.id)
			await until(func() -> bool: return false, 0.6)
		ok(await until(func() -> bool: return s.tames.mine.size() == 1, 5.0), "it is in my list")
		ok(b.owner == multiplayer_id() and b.tag == "guest's Deinonychus", "it carries my name: " + b.tag)
		s.life.ask("saddle", 1)
		ok(await until(func() -> bool: return b.saddle, 5.0), "sees the saddle")
		ok(await until(func() -> bool: return not s.tames.mine[0].out, 10.0), "it fell and is in my inventory")
		s.life.ask("summon", 1)
		ok(await until(func() -> bool: return c.beasts.values().any(func(o: Creatures.Beast) -> bool: return o.id != b.id and o.owner == multiplayer_id() and o.saddle), 10.0), "summoned again, with its saddle")
		await until(func() -> bool: return false, 1.0)
	print("DONE %s %d" % [who, bad])
	quit(bad)


func multiplayer_id() -> int:
	return s.multiplayer.get_unique_id()
